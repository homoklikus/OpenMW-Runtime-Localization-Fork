extends CanvasLayer
## Okno „Debug” (F10) jak OpenMW 0.52 (mwgui/debugwindow.cpp, openmw_debug_window.layout): karty „Log Viewer” (bieżący log gry,
## [General] log buffer size) i „Lua Profiler” (LuaManager::formatResourceUsageStats). Trzecia karta OpenMW – profil Bulleta – nie ma
## odpowiednika w Jolt; zamiast niej „Performance”: czasy klatki i podsystemów portu, stan AI, skryptów, nawigacji i Lua.
##
## Okno nie jest trybem GUI: gra działa dalej, a myszą można go używać, gdy kursor jest widoczny (okno gry, konsola). Odświeżane co
## 0,25 s, tylko gdy widoczne; zaznaczony tekst wstrzymuje odświeżanie karty (można go skopiować).

const UI := preload("res://scripts/mw/mw_ui.gd")
const WR := preload("res://scripts/mw/mw_window_rect.gd")
const L10n := preload("res://scripts/mw/mw_l10n.gd")
const PERIOD := 0.25
const LOG_SIZE := 65536            # [General] log buffer size
const TAB_LOG := 0
const TAB_LUA := 1
const TAB_PERF := 2

## Zapis logu od startu gry (DebugWindow::startLogRecording); wołany z dowolnego wątku.
class LogBuffer extends Logger:
	var mutex := Mutex.new()
	var lines: Array = []              # [kolor, tekst]
	var size := 0
	var serial := 0                    # liczba wszystkich zapisanych wierszy
	func _push(color: String, text: String) -> void:
		mutex.lock()
		lines.append([color, text])
		size += text.length()
		serial += 1
		while size > LOG_SIZE and lines.size() > 1:
			size -= String(lines.pop_front()[1]).length()
		mutex.unlock()
	func _log_message(message: String, error: bool) -> void:
		_push("#FF0000" if error else "#FFFFFF", message)
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _bt: Array[ScriptBacktrace]) -> void:
		var text := rationale if not rationale.is_empty() else code
		_push("#FFFF00" if type == ERROR_TYPE_WARNING else "#FF0000", "%s (%s:%d)\n" % [text, file.get_file(), line])
	## Wiersze zapisane po numerze `from`.
	func since(from: int) -> Array:
		mutex.lock()
		var out := lines.slice(maxi(0, lines.size() - (serial - from)))
		mutex.unlock()
		return out

static var log_buffer: LogBuffer = null

static func start_log_recording() -> void:
	if log_buffer == null:
		log_buffer = LogBuffer.new()
		OS.add_logger(log_buffer)

static func stop_log_recording() -> void:
	if log_buffer != null:
		OS.remove_logger(log_buffer)
		log_buffer = null

var main
var win: Control = null
var tabs: TabContainer = null
var views: Array = []              # RichTextLabel kart
var _timer := 0.0
var _seen := 0                     # LogBuffer.serial ostatnio pokazanego wiersza

func _ready() -> void:
	layer = 97                     # warstwa Debug – nad konsolą
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	start_log_recording()

func is_open() -> bool:
	return visible

## WindowManager::toggleDebugWindow.
func toggle() -> void:
	if win == null or not is_instance_valid(win):
		_build()
	visible = not visible
	_timer = 0.0
	_measure(visible and tabs.current_tab == TAB_PERF)

func _build() -> void:
	var s: float = UI.ui_scale()
	win = PanelContainer.new()
	win.name = "Debug"
	win.add_theme_stylebox_override("panel", UI.window_box_mw(s))
	win.theme = UI.theme(s)
	win.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(win)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(2 * s))
	win.add_child(box)
	var title := Label.new()
	title.text = L10n.ctx_text("OMWEngine", "DebugWindow", "Debug")
	var head := UI.add_head(box, title, s)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "Courier New", "monospace"])
	views = []
	for t in [L10n.ctx_text("OMWEngine", "LogViewer", "Log Viewer"), L10n.ctx_text("OMWEngine", "LuaProfiler", "Lua Profiler"), "Performance"]:
		var v := RichTextLabel.new()
		v.name = t
		v.selection_enabled = true
		v.scroll_following = views.is_empty()
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if views.is_empty() else TextServer.AUTOWRAP_OFF
		v.add_theme_color_override("default_color", Color.WHITE)
		v.add_theme_font_override("normal_font", mono)
		v.add_theme_font_size_override("normal_font_size", roundi(13 * s))
		tabs.add_child(v)
		views.append(v)
	tabs.tab_changed.connect(func(i: int):
		_timer = 0.0
		_measure(visible and i == TAB_PERF))
	WR.place(main, "debug", win)
	WR.attach(main, "debug", win, head, s)

func _process(dt: float) -> void:
	if not visible:
		return
	_timer -= dt
	if _timer > 0.0:
		return
	_timer = PERIOD
	match tabs.current_tab:
		TAB_LOG: _update_log()
		TAB_LUA: _show(TAB_LUA, lua_text())
		TAB_PERF: _show(TAB_PERF, performance_text())

func _update_log() -> void:
	var v: RichTextLabel = views[TAB_LOG]
	if log_buffer == null or log_buffer.serial == _seen or not v.get_selected_text().is_empty():
		return
	var add := log_buffer.since(_seen)
	_seen = log_buffer.serial
	for e in add:
		v.push_color(Color.html(String(e[0])))
		v.add_text(String(e[1]))
		v.pop()
	while v.get_total_character_count() > LOG_SIZE and v.get_paragraph_count() > 1:
		v.remove_paragraph(0)

func _show(i: int, text: String) -> void:
	var v: RichTextLabel = views[i]
	if not v.get_selected_text().is_empty() or v.text == text:
		return
	var pos := v.get_v_scroll_bar().value
	v.text = text
	v.get_v_scroll_bar().set_deferred("value", pos)

## Karta „Lua Profiler”.
func lua_text() -> String:
	var lh = main.get("lua_host") if main != null else null
	if lh == null or not lh.enabled or lh.runtime == null:
		return "Lua is disabled"
	var sel = main.console.selected if main.get("console") != null and main.console != null else null
	var sid := ""
	var nm := ""
	if sel != null and is_instance_valid(sel):
		sid = String(lh._alias(String(sel.get_meta("mw_sid", ""))))
		nm = "%s (%s)" % [sel.get_meta("mw_base", ""), sid]
	return lh.runtime.resource_usage(sid, nm)

# --- karta „Performance” ------------------------------------------------------------------------------------------

var _measuring := false

## Pomiar podsystemów działa tylko, gdy karta jest widoczna.
func _measure(on: bool) -> void:
	if on == _measuring or main == null or not main.has_method("perf_live"):
		return
	_measuring = on
	main.perf_live(on)

static func _row(name: String, value, unit := "") -> String:
	return "  %-34s %10s %s\n" % [name, ("%.2f" % value) if value is float else str(value), unit]

func performance_text() -> String:
	var o := "Frame\n"
	var vp := get_viewport().get_viewport_rid()
	o += _row("FPS", Performance.get_monitor(Performance.TIME_FPS))
	o += _row("CPU, main thread", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, "ms")
	o += _row("CPU, physics step", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, "ms")
	o += _row("CPU, rendering", RenderingServer.viewport_get_measured_render_time_cpu(vp), "ms")
	o += _row("GPU", RenderingServer.viewport_get_measured_render_time_gpu(vp), "ms")
	o += _row("Draw calls", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	o += _row("Primitives", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	o += _row("Video memory", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, "MB")
	o += _row("Memory", Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, "MB")
	o += _row("Nodes", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	if main == null:
		return o
	var parts: Dictionary = main.perf_parts() if main.has_method("perf_parts") else {}
	if not parts.is_empty():
		o += "\nSubsystems (average per frame / longest)\n"
		var ks := parts.keys()
		ks.sort_custom(func(a, b): return float(parts[a][0]) > float(parts[b][0]))
		for k in ks:
			if float(parts[k][0]) >= 0.005 or float(parts[k][1]) >= 0.05:
				o += "  %-34s %10.2f / %.2f ms\n" % [k, parts[k][0], parts[k][1]]
	o += "\nWorld\n"
	o += _row("Cell", main.position_string() if main.has_method("position_string") else "")
	o += _row("Loaded cells", main.loaded.size())
	if main.get("ai") != null:
		var nodes: Array = main.ai.actor_nodes()
		var near := 0
		for n in nodes:
			near += int(n.process_mode != Node.PROCESS_MODE_DISABLED)
		o += _row("Actors (processed / loaded)", "%d / %d" % [near, nodes.size()])
		o += _row("Actors in combat", main.ai.fighting_now().size())
	if main.get("scripts") != null:
		o += _row("MWScript local scripts", main.scripts._runner.size())
		o += _row("MWScript global scripts", (main.scripts._sc().running as Array).size())
	if main.get("navmesh") != null:
		var nm = main.navmesh
		o += "\nNavigation\n"
		o += _row("Cells with a navigation mesh", nm.regions.size())
		o += _row("Cells waiting for a mesh", nm.pending.size())
		for k in nm._maps:
			var st: Dictionary = (nm._maps[k] as MWNavMap).stats()
			for x in st:
				o += _row(("%s: %s" % [k, x]) if nm._maps.size() > 1 else String(x), st[x])
	var lh = main.get("lua_host")
	if lh != null and lh.enabled and lh.runtime != null:
		o += "\nLua\n"
		var ls: Dictionary = lh.runtime.stats()
		o += _row("Memory", int(ls.get("memory_bytes", 0)) / 1048576.0, "MB")
		o += _row("Active local containers", ls.get("active_local", 0))
		o += _row("Instructions per frame", int(ls.get("avg_instructions_per_frame", 0)))
	return o

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("toggle_debug"):
		toggle()
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	stop_log_recording()
