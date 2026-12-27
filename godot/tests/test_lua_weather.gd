extends SceneTree
## Etap 11B, blok D: core.weather – magazyn pogód (Weather, TimeOfDayInterpolator), zmiany ustawień pogody działające
## w obliczeniach portu (kolory, mgła, wiatr, efekty, dźwięki), changeWeather, funkcje stanu dla aktywnej komórki,
## walidacja jak weatherbindings.cpp; także uniformy postprocessingu z pogody (weatherID, windSpeed, sunVis…).
## godot --path godot -s res://tests/test_lua_weather.gd -- --data=… --project=… --saves=… --pos=2300,2400,900
##     --lua-data=<godot>/tests/data/lua --lua-scripts=<…>/mwgtest.omwscripts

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

func G(code: String):
	return lh.runtime.run_global_snippet(code)

const H := "local core=require('openmw.core'); local W=core.weather; local w=require('openmw.world'); local util=require('openmw.util'); local p=w.players[1]; "

func _near(a: float, b: float, eps := 0.002) -> bool:
	return absf(a - b) <= eps

func _run() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	lh = main.lua_host
	if lh == null or not lh.enabled:
		check(false, "środowisko Lua")
		_finish()
		return
	await _frames(30)
	var wm = main.envr.wm
	wm.force(0)
	main.envr.weather = "clear"
	await _frames(3)

	# --- magazyn
	var st = G(H + "local n=0; for i, x in ipairs(W.records) do n=n+1 end; return #W.records .. '|' .. tostring(W.records) .. '|' .. n .. '|' .. W.records[1].name .. '|' .. W.records['THUNDERSTORM'].scriptId .. '|' .. W.records[6].recordId .. '|' .. tostring(W.records[11]) .. '|' .. tostring(W.records['nope']) .. '|' .. tostring(W.records[2]) .. '|' .. tostring(W.records[3] == W.records['foggy'])")
	check(st == "10|{10 Weather records}|10|Clear|5|thunderstorm|nil|nil|Weather[\"Cloudy\"]|true", "records: #, tostring, ipairs, [i], [id] (%s)" % [st])
	var ts = G(H + "local r=W.records[5]; local t=r.thunderSoundID; return r.cloudTexture .. '|' .. tostring(r.rainEffect) .. '|' .. tostring(r.rainLoopSoundID) .. '|' .. tostring(r.ambientLoopSoundID) .. '|' .. tostring(W.records[1].rainLoopSoundID) .. '|' .. #t .. '|' .. tostring(W.records[7].particleEffect) .. '|' .. tostring(W.records[1].particleEffect)")
	check(String(ts).begins_with("textures/") and String(ts).contains("|meshes/raindrop.nif|rain|nil|nil|4|meshes/ashcloud.nif|nil"),
		"pola Rain: tekstura chmur, rainEffect, pętle dźwięków, grzmoty, particleEffect (%s)" % [ts])

	# --- getCurrent / getNext / getTransition w aktywnej komórce; komórka nieaktywna → nil
	var cur = G(H + "local c=W.getCurrent(p.cell); return tostring(c) .. '|' .. tostring(W.getNext(p.cell)) .. '|' .. tostring(W.getTransition(p.cell)) .. '|' .. tostring(c == W.records[1]) .. '|' .. tostring(W.getCurrent(w.getExteriorCell(60, 60)))")
	check(cur == "Weather[\"Clear\"]|nil|0|true|nil", "getCurrent/getNext/getTransition, nieaktywna komórka → nil (%s)" % [cur])
	var bad = G(H + "local ok, e = pcall(W.getCurrent); return tostring(ok)")
	check(bad == "false", "getCurrent bez komórki – błąd (%s)" % [bad])

	# --- zmiany ustawień działają w obliczeniach pogody (bez przejścia: wynik = pogoda bieżąca)
	G(H + "local c=W.records[1]; c.skyColor.day = util.color.rgba(0.25, 0.5, 0.75, 1); c.fogColor.day = util.color.rgba(0.1, 0.2, 0.3, 1); c.landFogDepth.day = 0.42; c.cloudSpeed = 3.5; c.glareView = 0.33")
	var r: Dictionary = wm.calc(0, 12.0)
	var sky: Color = r.sky
	check(_near(sky.r, 0.25) and _near(sky.g, 0.5) and _near(sky.b, 0.75), "skyColor.day → kolor nieba w południe (%s)" % [sky])
	check(_near(float(r.fog_depth), 0.42) and _near(float(r.cloud_speed), 3.5) and _near(float(r.glare), 0.33), "landFogDepth.day, cloudSpeed, glareView w calculateResult (%s)" % [r])
	var back = G(H + "local c=W.records[1]; return string.format('%.2f,%.2f,%.2f|%.2f|%.2f', c.skyColor.day.r, c.skyColor.day.g, c.skyColor.day.b, c.landFogDepth.day, c.cloudSpeed)")
	check(back == "0.25,0.50,0.75|0.42|3.50", "odczyt interpolatorów i pól po zapisie (%s)" % [back])
	main.envr.game_hour = 12.0
	await _frames(5)
	var env_sky: Vector3 = main.envr.sky_mat.get_shader_parameter("sky_color")
	check(env_sky.distance_to(Vector3(0.25, 0.5, 0.75)) < 0.01, "kolor nieba w materiale nieba po zmianie z Lua (%s)" % [env_sky])

	# --- wiatr: windSpeed pogody → calculateWindSpeed (cel min(8 × Wind_Speed, 70), w przedziale (½, 2) celu)
	G(H + "W.records[1].windSpeed = 2.0")
	# calculateWindSpeed: losowy krok o (los − ½) × cel przyjmowany tylko w przedziale (½, 2) celu – z niskiego
	# wiatru poprzedniej wartości przedział jest osiągany po kilkudziesięciu klatkach (losowo); czekanie do 600 klatek
	var ws = null
	for _i in 60:
		await _frames(10)
		ws = G(H + "return W.getCurrentWindSpeed(p.cell)")
		if ws is float and ws > 8.0 and ws < 32.0:
			break
	check(ws is float and ws > 8.0 and ws < 32.0 and _near(float(ws), wm.wind_speed, 0.0001), "getCurrentWindSpeed = mWindSpeed (cel 16, %s)" % [ws])

	# --- efekt cząsteczkowy, burza, dźwięki – w wyniku pogody i w opadach
	G(H + "local c=W.records[1]; c.particleEffect = 'meshes/snow.nif'; c.isStorm = true; c.stormDirection = util.vector3(1, 0, 0); c.ambientLoopSoundID = 'LockedChest'; c.rainLoopSoundID = 'no_such_sound_xyz'")
	await _frames(5)
	var res: Dictionary = wm.result
	check(String(res.particle_effect_path) == "meshes/snow.nif" and bool(res.is_storm), "particleEffect/isStorm w wyniku pogody (%s)" % [res.get("particle_effect_path")])
	check(main.envr.precip != null and main.envr.precip.effect_path == "meshes/snow.nif" and main.envr.precip.is_storm, "opady: efekt i burza z ustawień pogody")
	check(String(res.ambient_loop) == "LockedChest" and String(res.rain_loop) == "", "ambientLoopSoundID istniejący, nieznany identyfikator → brak (%s|%s)" % [res.ambient_loop, res.rain_loop])
	var sd = G(H + "local c=W.records[1]; local d=c.stormDirection; return string.format('%.1f,%.1f,%.1f', d.x, d.y, d.z) .. '|' .. tostring(c.isStorm) .. '|' .. tostring(c.ambientLoopSoundID) .. '|' .. tostring(c.rainLoopSoundID)")
	check(sd == "1.0,0.0,0.0|true|lockedchest|nil", "stormDirection, isStorm, identyfikatory dźwięków (serializeText) (%s)" % [sd])
	var sdir = G(H + "local d=W.getCurrentStormDirection(p.cell); return string.format('%.2f,%.2f,%.2f', d.x, d.y, d.z)")
	check(sdir == "1.00,0.00,0.00", "getCurrentStormDirection: Weather.stormDirection (0.52) (%s)" % [sdir])
	G(H + "W.records[1].particleEffect = nil; W.records[1].isStorm = false; W.records[1].stormDirection = util.vector3(0, 1, 0)")
	await _frames(3)
	check(main.envr.precip.effect_path == "", "particleEffect = nil – efekt usunięty")

	# --- burza: postać zwrócona twarzą do wiatru zasłania się (updateIdleStormState – „idlestorm”, Priority_Storm)
	if main.get("player_body") != null and main.player_body != null:
		main.player_body.set_shown(true)                 # trzecia osoba – animacje postaci gracza (CharacterController)
		await _frames(5)
	var pap: AnimationPlayer = main.player_body.active_player() if main.get("player_body") != null and main.player_body != null else null
	check(pap != null and pap.has_animation("idle"), "animacje postaci gracza")
	if pap != null and pap.has_animation("idle"):
		# dane syntetyczne nie mają grupy IdleStorm – kopia Idle (te same klucze tekstowe start/stop)
		var lib: AnimationLibrary = pap.get_animation_library(pap.find_animation_library(pap.get_animation("idle")))
		var storm_anim: Animation = pap.get_animation("idle").duplicate()
		for m in pap.get_animation("idle").get_meta_list():
			storm_anim.set_meta(m, pap.get_animation("idle").get_meta(m))
		lib.add_animation("idlestorm", storm_anim)
		var la = preload("res://scripts/mw/mw_anim_layers.gd").of(pap)
		G(H + "W.getCurrent(p.cell).isStorm = true")
		main.player.rotation.y = PI                       # −Z Godota → +Z: twarzą na południe (−Y MW), wiatr z północy
		await _frames(10)
		check(main.envr.in_storm and la.is_playing("idlestorm"), "burza i postać twarzą do wiatru → idlestorm (%s)" % [la.states.keys()])
		var prio = la.states.get("idlestorm", {}).get("priority", [])
		check(prio is Array and prio.size() == 4 and int(prio[1]) == la.PRIORITY_STORM, "idlestorm: Priority_Storm na tułowiu (%s)" % [prio])
		main.player.rotation.y = 0.0                      # plecami do wiatru – pętla wyłączona, animacja kończy się
		# czas animacji, nie liczba klatek (na szybkim sprzęcie 200 klatek to ułamek sekundy): do 5 s
		var t_end := Time.get_ticks_msec() + 5000
		while la.is_playing("idlestorm") and Time.get_ticks_msec() < t_end:
			await _frames(1)
		check(not la.is_playing("idlestorm"), "postać odwrócona od wiatru – idlestorm kończy się")
		G(H + "W.getCurrent(p.cell).isStorm = false")
		main.player.rotation.y = PI
		await _frames(10)
		check(not main.envr.in_storm and not la.is_playing("idlestorm"), "bez burzy – bez idlestorm")
		lib.remove_animation("idlestorm")

	# --- walidacja
	var errs = G(H + "local c=W.records[1]; local function e(f) local ok, m = pcall(f); return ok and 'ok' or tostring(m) end; return e(function() c.cloudsMaximumPercent = 0 end) .. '|' .. e(function() c.windSpeed = 0/0 end) .. '|' .. e(function() c.rainEntranceSpeed = -1 end) .. '|' .. e(function() c.stormDirection = util.vector3(math.huge, 0, 0) end) .. '|' .. e(function() c.name = 'x' end)")
	check(String(errs).begins_with("Value must be greater than 0|Value must be a finite number|Value must be greater than 0|Vector must contain finite numbers|"), "walidacja jak weatherbindings.cpp (%s)" % [errs])

	# --- changeWeather: pogoda regionu gracza – przejście; nieznany region – błąd ESMStore::find
	var region := String(main.envr.region)
	var cw = G(H + "local ok, e = pcall(W.changeWeather, 'no_such_region_xyz', W.records[5]); W.changeWeather('" + region + "', W.records[5]); return tostring(e)")
	await _frames(5)
	check(cw == "Region 'Empty{}' not found", "changeWeather: nieznany region (%s)" % [cw])
	check(region != "" and main.envr.weather == "rain" and (wm.next_w == 4 or wm.current == 4), "changeWeather('%s', Rain) → przejście do deszczu (%s, next=%d)" % [region, main.envr.weather, wm.next_w])
	var nx = G(H + "return tostring(W.getNext(p.cell)) .. '|' .. string.format('%.2f', W.getTransition(p.cell))")
	check(String(nx).begins_with("Weather[\"Rain\"]|"), "getNext w trakcie przejścia (%s)" % [nx])

	# --- słońce
	main.envr.game_hour = 12.0
	await _frames(2)
	var sun = G(H + "local d=W.getCurrentSunLightDirection(p.cell); return string.format('%.3f,%.3f,%.3f,%.1f', d.x, d.y, d.z, d.w) .. '|' .. string.format('%.3f|%.3f', W.getCurrentSunPercentage(p.cell), W.getCurrentSunVisibility(p.cell))")
	var sp: Vector3 = -wm.sun_direction_mw(main.envr.game_hour)
	# w = −0 (−sunPos dla wektora o w = 0, jak osg::Vec4f::operator-)
	check(String(sun).begins_with("%.3f,%.3f,%.3f," % [sp.x, sp.y, sp.z]), "getCurrentSunLightDirection = −położenie światła (%s, %s)" % [sun, sp])
	check(String(sun).contains("|%.3f|" % wm.sun_percentage(main.envr.game_hour)), "getCurrentSunPercentage (%s)" % [sun])

	# --- uniformy postprocessingu z pogody (configureFog / setSunColour)
	var pp = preload("res://scripts/mw/mw_postprocessing.gd")
	if lh.ext != null and lh.ext.get("postprocessing") == null:
		lh.ext.postprocessing = pp.new(main)
	var post = lh.ext.postprocessing if lh.ext != null else null
	check(post != null and post.has_method("frame_values"), "postprocessing – frame_values")
	if post != null and post.has_method("frame_values"):
		var f: Dictionary = post.frame_values(0.016)
		check(int(f.weatherID) == wm.current and int(f.nextWeatherID) == wm.next_w and _near(float(f.windSpeed), wm.wind_speed, 0.0001), "uniformy weatherID/nextWeatherID/windSpeed (%s)" % [f])
		check(f.has("skyColor") and f.has("ambientColor") and f.has("sunVec") and f.has("isWaterEnabled"), "uniformy skyColor/ambientColor/sunVec/isWaterEnabled")
	await _frames(2)
	var errors := Array(logbuf).filter(func(l): return String(l).contains("Lua error"))
	check(errors.is_empty(), "bez błędów Lua (%s)" % [errors.slice(0, 3)])
	_finish()

func _finish() -> void:
	print("RESULT ", JSON.stringify({"test": "lua_weather", "checks": checks, "failures": failures}))
	# wyjście jak main.request_quit: dźwięki zatrzymane i zwolnione przed końcem (inaczej losowy wyciek AudioStreamPlayback)
	if main != null and main._stop_all_audio():
		await create_timer(0.1, true, false, true).timeout
		await process_frame
	quit(0 if failures.is_empty() else 1)
