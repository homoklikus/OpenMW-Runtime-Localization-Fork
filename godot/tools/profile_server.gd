extends SceneTree
## Profiler funkcji GDScript bez edytora: minimalny serwer zdalnego debugera Godota. Gra uruchomiona z
## `--remote-debug tcp://127.0.0.1:PORT` łączy się, po `--delay` s serwer włącza profiler „servers” (czasy funkcji
## skryptów), po `--seconds` s go wyłącza i wypisuje sumy (profile_total): wywołania, czas własny i całkowity.
## Przerwania debugera (błąd skryptu) są od razu wznawiane. Tylko do pomiarów – niczego nie zapisuje w projekcie.
##   godot --headless -s res://tools/profile_server.gd -- --port=6010 --delay=20 --seconds=10 [--top=60] [--out=plik.json]

var port := 6010
var delay := 20.0
var seconds := 10.0
var top := 60
var out_path := ""

var _server := TCPServer.new()
var _peer: StreamPeerTCP = null
var _buf := PackedByteArray()
var _t := 0.0
var _state := "wait"            # wait → connected → profiling → stopping → done
var _sigs := {}
var _frames := 0
var _frame_first := -1
var _frame_last := -1
var _script_time := 0.0
var _tid := 0                   # id głównego wątku gry (z jej wiadomości)

func _arg(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.split("=", true, 1)[1]
	return def

func _init() -> void:
	port = int(_arg("port", "6010"))
	delay = float(_arg("delay", "20"))
	seconds = float(_arg("seconds", "10"))
	top = int(_arg("top", "60"))
	out_path = _arg("out", "")
	var err := _server.listen(port, "127.0.0.1")
	print("PROFILE_SERVER listen %d: %s" % [port, error_string(err)])
	if err != OK:
		quit(2)

func _send(cmd: String, data: Array) -> void:
	var b := var_to_bytes([cmd, _tid, data])      # wiadomość do gry: [polecenie, id wątku, dane]
	var hdr := PackedByteArray()
	hdr.resize(4)
	hdr.encode_u32(0, b.size())
	_peer.put_data(hdr + b)

func _process(dt: float) -> bool:
	if _peer == null:
		if _server.is_connection_available():
			_peer = _server.take_connection()
			_state = "connected"
			_t = 0.0
			print("PROFILE_SERVER connected")
		return false
	_peer.poll()
	if _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		print("PROFILE_SERVER disconnected (%s)" % _state)
		return true
	var n := _peer.get_available_bytes()
	if n > 0:
		var r := _peer.get_data(n)
		_buf.append_array(r[1])
	while _buf.size() >= 4:
		var sz := _buf.decode_u32(0)
		if _buf.size() < 4 + sz:
			break
		var msg = bytes_to_var(_buf.slice(4, 4 + sz))
		_buf = _buf.slice(4 + sz)
		if msg is Array and msg.size() >= 3:
			if _tid == 0 and msg[1] is int:
				_tid = int(msg[1])
			_handle(String(msg[0]), msg[2])
	_t += dt
	if _state == "connected" and _t >= delay:
		_send("profiler:servers", [true, [int(_arg("functions", "300")), false]])
		_state = "profiling"
		_t = 0.0
		print("PROFILE_SERVER profiling %.1f s" % seconds)
	elif _state == "profiling" and _t >= seconds:
		_send("profiler:servers", [false, []])
		_state = "stopping"
		_t = 0.0
	elif _state == "stopping" and _t > 15.0:
		print("PROFILE_SERVER no profile_total")
		return true
	return _state == "done"

var _seen := {}

func _handle(cmd: String, data) -> void:
	if not _seen.has(cmd):
		_seen[cmd] = true
		print("PROFILE_SERVER msg ", cmd)
	match cmd:
		"debug_enter":
			_send("continue", [])                 # błąd skryptu – gra nie czeka na debuger
		"servers:function_signature":
			_sigs[int(data[1])] = String(data[0])
		"servers:profile_frame":
			_frames += 1
			if _frame_first < 0:
				_frame_first = int(data[0])
			_frame_last = int(data[0])
		"servers:profile_total":
			_report(data)
			_state = "done"

func _report(a: Array) -> void:
	# ServersProfilerFrame::serialize: 6 pól, liczba serwerów (pary nazwa/funkcje), potem 5 × funkcje
	var i := 6
	var ns := int(a[i])
	i += 1
	for s in ns:
		i += 1
		var cnt := int(a[i])
		i += 1 + cnt
	var nf := int(a[i]) / 5
	i += 1
	var rows := []
	for k in nf:
		rows.append({"fn": String(_sigs.get(int(a[i]), "?%d" % a[i])), "calls": int(a[i + 1]),
			"self_ms": float(a[i + 2]) * 1000.0, "total_ms": float(a[i + 3]) * 1000.0})
		i += 5
	var frames := maxi(1, _frame_last - _frame_first + 1)
	rows.sort_custom(func(x, y): return x.self_ms > y.self_ms)
	var self_sum := 0.0
	for r in rows:
		self_sum += r.self_ms
	print("PROFILE frames=%d  script self total %.1f ms  (%.3f ms/frame)" % [frames, self_sum, self_sum / frames])
	print("%9s %9s %10s %10s  %s" % ["self/fr", "tot/fr", "calls/fr", "us/call", "function"])
	for k in mini(top, rows.size()):
		var r: Dictionary = rows[k]
		print("%9.3f %9.3f %10.1f %10.2f  %s" % [r.self_ms / frames, r.total_ms / frames, float(r.calls) / frames,
			r.self_ms * 1000.0 / maxf(1.0, r.calls), r.fn])
	if not out_path.is_empty():
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"frames": frames, "rows": rows}))
