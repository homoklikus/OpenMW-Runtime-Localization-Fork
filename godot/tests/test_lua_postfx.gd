extends SceneTree
## Etap 11B, blok D: openmw.postprocessing i techniki .omwfx (MWPostprocessing + MWPostFX na kompozytorze).
##  * load: technika z VFS (shaders/<nazwa>.omwfx), pola name/description/author/version, błąd wczytania
##    (brak pliku, błąd GLSL), wbudowane techniki OpenMW (adjustments, bloomlinear);
##  * [Post Processing] enabled = false (domyślnie, jak OpenMW): technika w łańcuchu, ale nie wykonywana;
##  * włączona: odwrócenie kolorów na obrazie (piksele ≈ 1 − przed), uniform niestatyczny (setFloat, setVector3,
##    setFloatArray z kontrolą rozmiaru), uniform statyczny bez zmian, disable, kolejność łańcucha (enable(pos)),
##    isEnabled z akcją w kolejce, dwa przebiegi z render targetem, flagi (disable_interiors).
## Środek ekranu pomijany (celownik i elementy GUI rysowane po kompozytorze, jak interfejs po post-processingu OpenMW).
## Wymaga RenderingDevice (Vulkan): godot --path godot --rendering-driver vulkan -s res://tests/test_lua_postfx.gd --
##   --data=… --project=… --saves=… --pos=2300,2400,900 --lua-data=<godot>/tests/data/lua_postfx
##   --lua-scripts=<…>/mwgpfx.omwscripts

var failures: Array[String] = []
var checks := 0
var main
var lh
var logbuf := PackedStringArray()

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame
		logbuf.append_array(lh.take_log())

func L(code: String):
	return lh.runtime.run_local_snippet("player", "local pp=require('openmw.postprocessing'); local util=require('openmw.util'); " + code)

func _lua_errors() -> Array:
	return Array(logbuf).filter(func(l): return String(l).contains("Lua error") or String(l).contains("[E]"))

var _drawn := 0
func _on_post_draw() -> void:
	_drawn += 1

## Zrzut po narysowanej klatce. Okno, którego kompozytor nie rysuje (zasłonięte/zawieszone – Wayland nie wysyła
## wywołań ramki, DisplayServer.window_can_draw() = false), nie da klatki: test kończy się wtedy błędem zamiast
## czekać bez końca.
func _shot() -> Image:
	if not RenderingServer.frame_post_draw.is_connected(_on_post_draw):
		RenderingServer.frame_post_draw.connect(_on_post_draw)
	var start := _drawn
	var t0 := Time.get_ticks_msec()
	while _drawn == start:
		if Time.get_ticks_msec() - t0 > 15000:
			print("MWGODOT_POSTFX_NO_FRAME can_draw=%s" % DisplayServer.window_can_draw())
			check(false, "okno nie rysuje klatek (DisplayServer.window_can_draw = %s) – brak zrzutu" % DisplayServer.window_can_draw())
			_finish()
			return Image.create(4, 4, false, Image.FORMAT_RGBA8)
		await process_frame
	return root.get_viewport().get_texture().get_image()

const POINTS := [Vector2(0.2, 0.08), Vector2(0.5, 0.08), Vector2(0.85, 0.1), Vector2(0.4, 0.97), Vector2(0.55, 0.97)]   # niebo i teren (bez ruchomych NPC)

func _px(img: Image, p: Vector2) -> Color:
	return img.get_pixel(int(p.x * (img.get_width() - 1)), int(p.y * (img.get_height() - 1)))

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled or RenderingServer.get_rendering_device() == null:
		check(false, "środowisko Lua i RenderingDevice")
		_finish()
		return
	await _frames(40)
	while main.loading != null and main.loading.visible:       # szybka karta: 40 klatek mija, zanim zniknie ekran wczytywania
		await _frames(5)
	await _frames(10)
	# --- load i pola
	var d = L("local s=pp.load('mwg_invert'); return s.name .. '|' .. s.description .. '|' .. s.author .. '|' .. s.version .. '|' .. tostring(s) .. '|' .. tostring(s:isEnabled())")
	check(str(d) == "mwg_invert|Invert test|MWGodot|1.0|Shader(mwg_invert, shaders/mwg_invert.omwfx)|false", "load: pola techniki (%s)" % [d])
	var e1 = L("return pp.load('nope_missing')")
	check(e1 is Dictionary and String(e1.get("__error", "")).contains("Failed loading shader 'nope_missing'"), "load: brak pliku – błąd")
	var e2 = L("return pp.load('mwg_bad')")
	check(e2 is Dictionary and String(e2.get("__error", "")).contains("Failed loading shader 'mwg_bad'"), "load: błąd GLSL – błąd wczytania")
	var bl = L("local a=pp.load('adjustments'); local b=pp.load('bloomlinear'); return a.description .. '|' .. b.name")
	check(bl is String and not String(bl).contains("#{") and String(bl).ends_with("|bloomlinear"), "wbudowane techniki OpenMW, opis zlokalizowany (%s)" % [bl])
	# --- post-processing wyłączony (domyślnie)
	main.settings["post_processing"] = false
	L("pp.load('mwg_invert'):enable()")
	await _frames(3)
	# enableTechnique nie sprawdza ustawienia (porównanie tools/lua_compare localapi) – łańcuch jest, obraz bez zmian
	check(L("return #pp.getChain()") == 1 and str(L("return tostring(pp.load('mwg_invert'):isEnabled())")) == "true", "post-processing wyłączony: technika w łańcuchu")
	check(main.lua_host.ext.postprocessing.fx == null or main.lua_host.ext.postprocessing.fx.chain.is_empty(), "wyłączony: łańcuch nie jest wykonywany")
	L("pp.load('mwg_invert'):disable()")
	await _frames(3)
	check(L("return #pp.getChain()") == 0, "łańcuch pusty po disable")
	# --- włączony
	main.settings["post_processing"] = true
	await _frames(5)
	# scena nieruchoma na czas porównań pikseli (animacje, fizyka i TIME shaderów): okno zasłonięte lub wygaszony
	# ekran rysuje ok. 1 klatkę/s i między zrzutami mijałyby sekundy ruchu sceny
	Engine.time_scale = 0.0
	await _frames(3)
	var before := await _shot()
	for i in 20:                                    # pod obciążeniem komórki i siatki potrafią się jeszcze dokładać: czekamy na stały obraz
		await _frames(5)
		var again := await _shot()
		var same := POINTS.all(func(p): return _px(before, p).is_equal_approx(_px(again, p)))
		before = again
		if same:
			break
	var q = L("local s=pp.load('mwg_invert'); s:enable(); return tostring(s:isEnabled())")
	check(str(q) == "true", "isEnabled z akcją w kolejce")
	await _frames(5)
	var inv := await _shot()
	check(main.lua_host.ext.postprocessing.fx.frames_rendered > 0, "łańcuch wykonany w kompozytorze")
	check(str(L("local c=pp.getChain(); return #c .. '|' .. c[1].name")) == "1|mwg_invert", "getChain")
	# uniformy: setFloat (uMix = 0 → obraz bez zmian), setVector3, tablica
	L("local s=pp.load('mwg_invert'); s:setFloat('uMix', 0.0)")
	await _frames(5)
	var mix0 := await _shot()
	# uMix = 1 (odwrócenie) i uMix = 0 (scena) w kolejnych klatkach: piksele inv ≈ 1 − mix0
	# punkty, których scena zmienia się między zrzutami (animowane obiekty – „before” i „mix0” różne), nie są
	# miarodajne; wymagane co najmniej 4 punkty stałe i wszystkie stałe odwrócone
	var bad := 0
	var stable := 0
	var detail := []
	for p in POINTS:
		var a := _px(mix0, p)
		var a0 := _px(before, p)
		var b := _px(inv, p)
		var still := maxf(maxf(absf(a.r - a0.r), absf(a.g - a0.g)), absf(a.b - a0.b)) < 0.02
		var err := maxf(maxf(absf(b.r - (1.0 - a.r)), absf(b.g - (1.0 - a.g))), absf(b.b - (1.0 - a.b)))
		detail.append("%.2f,%.2f,%.2f→%.2f,%.2f,%.2f%s" % [a.r, a.g, a.b, b.r, b.g, b.b, "" if still else " (ruch)"])
		if still:
			stable += 1
			if err > 0.08:
				bad += 1
	check(bad == 0 and stable >= 4, "odwrócenie kolorów na obrazie; setFloat uMix = 0 przywraca scenę (%s)" % [detail])
	L("local s=pp.load('mwg_invert'); s:setVector3('uTint', util.vector3(1, 0, 0))")
	await _frames(5)
	var tint := await _shot()
	var c0 := _px(tint, Vector2(0.3, 0.8))
	check(c0.g < 0.02 and c0.b < 0.02, "setVector3: odcień (%s)" % [c0])
	var ea = L("local s=pp.load('mwg_invert'); s:setFloatArray('uWeights', {1, 2})")
	check(ea is Dictionary and String(ea.get("__error", "")).contains("Mismatching uniform array size, got 2 expected 3"), "setFloatArray: zły rozmiar – błąd")
	var eu = L("local s=pp.load('mwg_invert'); s:setFloatArray('uMix', {1})")
	check(eu is Dictionary and String(eu.get("__error", "")).contains("Failed setting uniform array 'uMix'"), "setFloatArray na skalarze – błąd")
	L("local s=pp.load('mwg_invert'); s:setFloatArray('uWeights', {0, 0, 0})")
	await _frames(5)
	var zero := await _shot()
	var cz := _px(zero, Vector2(0.3, 0.8))
	check(cz.r < 0.02 and cz.g < 0.02 and cz.b < 0.02, "setFloatArray: wagi 0 → czarny (%s)" % [cz])
	var t = main.lua_host.ext.postprocessing.techniques[main.lua_host.ext.postprocessing.by_name["mwg_invert"]]
	check(is_equal_approx(float(t.uniforms["uMix"].value), 0.0) and (t.uniforms["uWeights"].value as Array).size() == 3, "wartości uniformów w technice")
	L("local s=pp.load('mwg_static'); s:setFloat('uFixed', 5.0)")
	await _frames(3)
	var ts = main.lua_host.ext.postprocessing.techniques[main.lua_host.ext.postprocessing.by_name["mwg_static"]]
	check(is_equal_approx(float(ts.uniforms["uFixed"].value), 0.0), "uniform statyczny – bez zmian")
	# kolejność łańcucha i disable
	L("pp.load('mwg_twopass'):enable(0)")
	await _frames(5)
	check(str(L("local c=pp.getChain(); return #c .. '|' .. c[1].name .. '|' .. c[2].name")) == "2|mwg_twopass|mwg_invert", "enable(0): początek łańcucha")
	L("pp.load('mwg_invert'):disable()")
	await _frames(5)
	var t_ch := Time.get_ticks_msec() + 3000
	while int(L("return #pp.getChain()")) != 1 and Time.get_ticks_msec() < t_ch:
		await _frames(1)
	await _shot()                                     # klatka już narysowana z nowym łańcuchem
	var two := await _shot()
	var bottom := _px(two, Vector2(0.5, 0.85))
	var top_px := _px(two, Vector2(0.5, 0.15))
	var top_before := _px(before, Vector2(0.5, 0.15))
	check(absf(bottom.r - 0.25) < 0.05 and absf(bottom.g - 0.5) < 0.05 and absf(bottom.b - 0.75) < 0.05,
		"dwa przebiegi: kolor z render targetu w dolnej połowie (%s)" % [bottom])
	check(absf(top_px.r - top_before.r) < 0.05 and absf(top_px.g - top_before.g) < 0.05, "dwa przebiegi: górna połowa – scena (%s / %s)" % [top_px, top_before])
	check(L("return pp.load('mwg_invert'):isEnabled()") == false, "disable")
	# flagi: disable_interiors – technika w łańcuchu, ale nieaktywna we wnętrzu
	var tw = main.lua_host.ext.postprocessing.techniques[main.lua_host.ext.postprocessing.by_name["mwg_static"]]
	check((tw.flags & 1) != 0, "flaga disable_interiors")
	# --- przebiegi rastrowe: własny shader wierzchołków, mieszanie, render target z formatem, sampler 1D/3D,
	# głębia i położenie w świecie, normalne (pass_normals), światła (pass_lights), wbudowane techniki OpenMW
	L("pp.load('mwg_twopass'):disable(); pp.load('mwg_vblend'):enable()")
	await _frames(5)
	var vb := await _shot()
	var vb_bl := _px(vb, Vector2(0.2, 0.85))
	var vb_tr := _px(vb, Vector2(0.8, 0.15))
	var base_tr := _px(before, Vector2(0.8, 0.15))
	check(vb_bl.r > 0.98 and absf(vb_tr.r - base_tr.r) < 0.06 and absf(vb_tr.g - base_tr.g) < 0.06,
		"vertex + blend(add, one, one): lewa dolna ćwiartka + czerwony, reszta – scena (%s / %s)" % [vb_bl, vb_tr])
	L("pp.load('mwg_vblend'):disable(); pp.load('mwg_samplers'):enable()")
	await _frames(5)
	var sm := await _shot()
	var ramp := [_px(sm, Vector2(0.06, 0.5)), _px(sm, Vector2(0.19, 0.5)), _px(sm, Vector2(0.31, 0.5)), _px(sm, Vector2(0.44, 0.5))]
	var want := [Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1), Color(1, 1, 1)]
	var rok := true
	for i in 4:
		rok = rok and absf(ramp[i].r - want[i].r) < 0.03 and absf(ramp[i].g - want[i].g) < 0.03 and absf(ramp[i].b - want[i].b) < 0.03
	check(rok, "sampler_1d: rampa z VFS (%s)" % [ramp])
	var lut_b := _px(sm, Vector2(0.75, 0.85))
	var lut_t := _px(sm, Vector2(0.75, 0.15))
	check(lut_b.is_equal_approx(Color(1, 0, 1)) and lut_t.is_equal_approx(Color(1, 1, 0)), "sampler_3d: wolumen DDS (%s / %s)" % [lut_b, lut_t])
	L("pp.load('mwg_samplers'):disable(); pp.load('mwg_depth'):enable()")
	await _frames(5)
	var dp := await _shot()

	var sky := _px(dp, Vector2(0.5, 0.05))
	var ground := _px(dp, Vector2(0.5, 0.97))
	var ppf = main.lua_host.ext.postprocessing.fx
	check(sky.r > 0.99 and ground.r < 0.2 and ground.r > 0.0, "omw_GetLinearDepth: niebo ≈ far, teren blisko (%s / %s)" % [sky, ground])
	check(ground.g > 0.02 and ground.g < 0.5, "omw_GetWorldPosFromUV: teren poniżej oka w jednostkach MW (%.3f)" % ground.g)
	check(absf(ground.b * 40.0 - float(ppf.lights_count)) < 0.6, "pass_lights: liczba świateł przebiegu (%.1f / %d)" % [ground.b * 40.0, ppf.lights_count])
	L("pp.load('mwg_depth'):disable(); pp.load('debug'):enable()")
	# osobny wątek rysowania pod obciążeniem potrafi oddać pierwsze klatki sprzed przebiegu normalnych – czekamy najwyżej 60
	var dbg: Image
	var nrm := Color()
	for i in 12:
		await _frames(5)
		dbg = await _shot()
		nrm = _px(dbg, Vector2(0.25, 0.97))       # lewa połowa – normalne widoku terenu
		if nrm.g > 0.75:
			break
	var dep := _px(dbg, Vector2(0.75, 0.05))       # prawa – głębia (niebo)
	check(nrm.g > 0.75 and absf(nrm.r - 0.5) < 0.25 and dep.r > 0.99, "debug.omwfx: normalne widoku (pass_normals) i głębia (%s / %s)" % [nrm, dep])
	L("pp.load('debug'):disable(); pp.load('bloomlinear'):enable(); pp.load('adjustments'):enable()")
	await _frames(5)
	var fr0: int = ppf.frames_rendered
	await _frames(3)
	check(ppf.frames_rendered > fr0 and ppf.chain.size() == 2, "wbudowane bloomlinear + adjustments: wykonywane w łańcuchu")
	L("pp.load('bloomlinear'):disable(); pp.load('adjustments'):disable()")
	await _frames(3)
	L("pp.load('mwg_twopass'):disable()")
	await _frames(5)
	var after := await _shot()
	# odniesienie z tej samej chwili: efekt kompozytora wyłączony (scena zmienia się z czasem gry – niebo, słońce)
	var pfx = main.lua_host.ext.postprocessing.fx
	pfx.enabled = false
	await _frames(2)
	var ref := await _shot()
	pfx.enabled = true
	var da := 0.0
	for p in POINTS:
		var a := _px(ref, p)
		var b := _px(after, p)
		da = maxf(da, maxf(absf(a.r - b.r), absf(a.g - b.g)))
	check(da < 0.03, "pusty łańcuch – obraz jak bez efektu (%.3f)" % da)
	# debug.triggerShaderReload / setShaderHotReloadEnabled (PostProcessor::updateLiveReload): technika, której plik
	# zmienił się od kompilacji, kompilowana od nowa (kopia pliku w katalogu tymczasowym – dane testu bez zmian)
	var ppm = main.lua_host.ext.postprocessing
	var rid: int = ppm.by_name["mwg_invert"]
	var orig_path := String(ppm.paths[rid])
	var tmp := OS.get_cache_dir().path_join("mwg_reload_test.omwfx")
	var fw := FileAccess.open(tmp, FileAccess.WRITE)
	fw.store_string(FileAccess.get_file_as_string(orig_path))
	fw.close()
	var old_t = ppm.techniques[rid]
	ppm.paths[rid] = tmp
	ppm.mtimes[rid] = 0
	await _frames(3)
	check(ppm.techniques[rid] == old_t, "bez triggerShaderReload – technika bez zmian")
	L("require('openmw.debug').triggerShaderReload()")
	await _frames(5)
	check(ppm.techniques[rid] != old_t and ppm.techniques[rid].valid and not ppm.trigger_reload, "triggerShaderReload: zmieniony plik techniki skompilowany od nowa")
	L("require('openmw.debug').setShaderHotReloadEnabled(true)")
	await _frames(3)
	check(ppm.live_reload, "setShaderHotReloadEnabled(true)")
	L("require('openmw.debug').setShaderHotReloadEnabled(false)")
	await _frames(3)
	ppm.paths[rid] = orig_path
	ppm.mtimes[rid] = FileAccess.get_modified_time(orig_path)
	DirAccess.remove_absolute(tmp)
	check(not ppm.live_reload and str(L("local ok, e = pcall(require('openmw.debug').setShaderHotReloadEnabled, 1); return tostring(ok)")) == "false", "setShaderHotReloadEnabled(false), zły argument – błąd")
	check(not _lua_errors().any(func(l): return not String(l).contains("Failed enabling shader 'mwg_invert'")), "bez innych błędów Lua: %s" % [_lua_errors().slice(0, 4)])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_postfx", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
	await process_frame      # quit() przed startem pętli głównej (_run z call_deferred w _init) przepada – SceneTree::initialize
	quit(1 if failures.size() > 0 else 0)
