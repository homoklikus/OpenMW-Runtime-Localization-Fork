extends RefCounted
## Skrypty MWScript wykonywane co klatkę tłumaczone na kod GDScript (optymalizacja dużych miast): drzewo składni z
## konwertera → jedna funkcja run(c), bez interpretowania węzłów. Znaczenie to samo, co MWScripts._exec/_eval: funkcje
## gry, zmienne innych obiektów i nietypowe wyrażenia nadal wykonuje interpreter (I._call, I._eval) na tych samych
## węzłach (tablica K); kolejność obliczeń, obcinanie zmiennych short/long i przerwanie po błędzie (c.stop) bez zmian.

const _BIN := ["+", "-", "*", "==", "!=", "<", "<=", ">", ">="]
const _CMP := ["==", "!=", "<", "<=", ">", ">="]

var _i                          # MWScripts
var _rec := {}
var _scr := ""
var _k := []                    # węzły dla interpretera
var _out := PackedStringArray()
var _uses_l := false
var _tmp := 0

## Obiekt z funkcją run(c) albo null (kod się nie skompilował – zostaje interpreter).
static func build(scripts, scr: String, rec: Dictionary) -> Object:
	var b = new()
	b._i = scripts
	b._rec = rec
	b._scr = scr
	return b._build()

func _build() -> Object:
	_block(rec_body(_rec), 1)
	var src := "extends RefCounted\nvar I\nvar K\nfunc run(c) -> void:\n"
	if _uses_l:
		src += "\tvar L: Dictionary = I._locals(c.key)\n"
	src += "\n".join(_out) + "\n"
	var g := GDScript.new()
	g.source_code = src
	if g.reload() != OK:
		return null
	var o = g.new()
	o.I = _i
	o.K = _k
	return o

static func rec_body(rec: Dictionary) -> Array:
	var b = rec.get("body", [])
	return b if b is Array else []

func _node(e) -> int:
	_k.append(e)
	return _k.size() - 1

func _line(d: int, s: String) -> void:
	_out.append("\t".repeat(d) + s)

func _block(body: Array, d: int) -> void:
	if body.is_empty():
		_line(d, "pass")
		return
	var check := d > 1                  # na początku skryptu c.stop = false; dalej wywołana funkcja mogła go przerwać
	for st in body:
		if check:
			_line(d, "if c.stop: return")
		check = true
		match String(st[0]):
			"set":
				_store(st[1], _num(st[2]), d)
			"if":
				var first := true
				for br in st[1]:
					_line(d, ("if " if first else "elif ") + _cond(br[0]) + ":")
					first = false
					_block(br[1], d + 1)
				if first:
					_block(st[2], d)
				elif not (st[2] as Array).is_empty():
					_line(d, "else:")
					_block(st[2], d + 1)
			"while":
				_tmp += 1
				var n := "n%d" % _tmp
				_line(d, "var %s := 0" % n)
				_line(d, "while not c.stop and %s:" % _cond(st[1]))
				_block(st[2], d + 1)
				_line(d + 1, "%s += 1" % n)
				_line(d + 1, "if %s >= I.MAX_LOOP:" % n)
				_line(d + 2, "I._loop_limit(c)")
				_line(d + 2, "break")
			"return":
				_line(d, "c.stop = true")
				_line(d, "return")
				return
			"call":
				_line(d, _call_stmt(st))
			_:
				_line(d, "pass")

func _store(t: Array, v: String, d: int) -> void:
	if t[0] == "id":
		var k := String(t[1]).to_lower()
		var ty := String((_rec.get("locals", {}) as Dictionary).get(k, ""))
		if not ty.is_empty():
			_uses_l = true
			_line(d, "L[%s] = %s" % [_q(k), v if ty == "float" else "float(int(%s))" % v])
			return
	_line(d, "I._assign(K[%d], %s, c)" % [_node(t), v])

## Wywołanie bez wyniku: częste funkcje prosto, reszta przez interpreter.
func _call_stmt(st: Array) -> String:
	var a: Array = st[3] if st.size() > 3 and st[3] is Array else []
	if st[1] == null and not _i._perf_fn_on:
		match String(st[2]):
			"dontsaveobject":
				return "pass"
			"rotate":
				if a.size() == 2 and _simple(a[1]) and String(a[0][0]) in ["id", "str"]:
					return "I._c_rotate(K[%d], %s, %s, c)" % [_node(st), _q(String(a[0][1]).to_lower()), _num(a[1])]
			"playgroup":
				if a.size() in [1, 2] and String(a[0][0]) in ["id", "str"] and (a.size() == 1 or _simple(a[1])):
					return "I._c_play(K[%d], %s, %s, c)" % [_node(st), _q(String(a[0][1]).to_lower()), _num(a[1]) if a.size() == 2 else "0.0"]
	return "I._callk(K[%d], c)" % _node(st)

## Argument, który _num interpretera liczy tak samo jak kod (nieznana nazwa dałaby tam wartość domyślną).
func _simple(e) -> bool:
	return e is Array and (String(e[0]) in ["num", "neg", "bin"] or String(e[0]) == "id" and _kind(String(e[1])) != 0)

static func _q(s: String) -> String:
	return "\"" + s.c_escape() + "\""

## Wyrażenie logiczne (_truthy).
func _cond(e: Array) -> String:
	if String(e[0]) == "bin" and String(e[1]) in _CMP:
		return "%s %s %s" % [_num(e[2]), e[1], _num(e[3])]
	if String(e[0]) in ["str", "id", "call", "ref", "member"] and not _is_num(e):
		return "I._truthy(I._eval(K[%d], c))" % _node(e)
	return _num(e) + " != 0.0"

func _is_num(e: Array) -> bool:
	return String(e[0]) == "id" and _kind(String(e[1])) != 0 or String(e[0]) == "member" \
		or String(e[0]) == "call" and e[1] == null and (int(_i._QUICK.get(e[2], 0)) in [1, 2, 3] or _num(e).begins_with("I._c_"))

func _kind(name: String) -> int:
	var k := name.to_lower()
	if not String((_rec.get("locals", {}) as Dictionary).get(k, "")).is_empty():
		return 1
	return 2 if not _i._global_rec(k).is_empty() else 0

## Wyrażenie liczbowe (float).
func _num(e: Array) -> String:
	match String(e[0]):
		"num":
			var s := var_to_str(float(e[1]))
			if s.to_float() != float(e[1]) or not s.is_valid_float():
				return "float(K[%d][1])" % _node(e)             # zapis dziesiętny gubi ostatni bit
			return "(%s)" % s if float(e[1]) < 0.0 else s
		"id":
			match _kind(String(e[1])):
				1:
					_uses_l = true
					return "float(L.get(%s, 0.0))" % _q(String(e[1]).to_lower())
				2:
					return "I.get_global(%s)" % _q(String(e[1]).to_lower())
		"call":
			if e[1] == null and not _i._perf_fn_on:
				match int(_i._QUICK.get(e[2], 0)):
					1: return "(1.0 if I._menu_mode() else 0.0)"
					2: return "(0.0 if I.game.main.interior.is_empty() else 1.0)"
					3: return "I.delta"
					4: return "I._c_weather()"
					5:
						var da: Array = e[3]
						if da.size() == 1 and String(da[0][0]) in ["id", "str"] and String(da[0][1]).to_lower() == "player":
							return "I._c_dist(K[%d], c)" % _node(e)
				var a: Array = e[3] if e.size() > 3 and e[3] is Array else []
				match String(e[2]):
					"cellchanged":
						return "I._c_cell()"
					"random":
						if a.size() == 1 and _simple(a[0]):
							return "I._c_random(%s)" % _num(a[0])
					"getjournalindex":
						if a.size() == 1 and String(a[0][0]) in ["id", "str"]:
							return "I._c_journal(%s)" % _q(String(a[0][1]).to_lower())
		"neg":
			return "(-%s)" % _num(e[1])
		"bin":
			var a := _num(e[2])
			var b := _num(e[3])
			if String(e[1]) in _CMP:
				return "(1.0 if %s %s %s else 0.0)" % [a, e[1], b]
			if String(e[1]) in _BIN:
				return "(%s %s %s)" % [a, e[1], b]
			if String(e[1]) == "/":
				return "I._div(%s, %s)" % [a, b]
			return "0.0"
	return "float(I._eval(K[%d], c))" % _node(e)
