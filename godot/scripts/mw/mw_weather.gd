extends RefCounted
## Pogoda jak OpenMW WeatherManager (apps/openmw/mwworld/weather.cpp): wartości z Morrowind.ini (Fallback
## „Weather_*”) – z instalacji gracza (world/fallbacks.json), a brakujące z domyślnych OpenMW
## (res://data/openmw_fallback_defaults.json). Kolory nieba, mgły, światła otoczenia i słońca oraz głębokość mgły
## w 4 porach (wschód, dzień, zachód, noc) z przejściami TimeOfDayInterpolator; zmiana pogody co
## Weather_Hours_Between_Weather_Changes godzin (losowanie wg szans regionu) i płynne przejście
## (Transition_Delta na sekundę rzeczywistą; mieszanie chmur wg Clouds_Maximum_Percent); kierunek słońca jak
## w Morrowindzie (-400·orbita, 75, -100), tarcza słońca o zachodzie (Sun_Disc_Sunset_Color) i gaśnięcie.

const BASE_NAMES := ["clear", "cloudy", "foggy", "overcast", "rain", "thunder", "ash", "blight", "snow", "blizzard"]
## Pogody w kolejności magazynu (WeatherStore, OpenMW 0.52): nazwa portu; skrypty LOAD mogą dodać własne.
var NAMES: Array = BASE_NAMES.duplicate()
const BASE_INI := ["Clear", "Cloudy", "Foggy", "Overcast", "Rain", "Thunderstorm", "Ashstorm", "Blight", "Snow", "Blizzard"]
var INI: Array = BASE_INI.duplicate()   # identyfikatory rekordów

var fb := {}                             # klucz fallback → tekst
## MWWorld::Weather – ustawienia każdej pogody skopiowane z Fallback jak konstruktor Weather (WeatherManager::addWeather);
## od tej chwili źródło prawdy dla obliczeń pogody – core.weather (Lua) zmienia je w trakcie gry (bez zapisu w save).
var wx: Array = []
var storm_wind_speed := 0.7               # GMST fStromWindSpeed (isStorm = Wind_Speed > próg) – ustawia środowisko
## [Models] weatherashcloud / weatherblightcloud / weathersnow / weatherblizzard (settings-default.cfg)
const PARTICLE_EFFECTS := {6: "meshes/ashcloud.nif", 7: "meshes/blightcloud.nif", 8: "meshes/snow.nif", 9: "meshes/blizzard.nif"}
const ASH_EFFECTS := ["meshes/ashcloud.nif", "meshes/blightcloud.nif"]
const BLIZZARD_EFFECT := "meshes/blizzard.nif"
## WeatherManager::WeatherManager: addWeather(nazwa, dlFactor, dlOffset)
const DL_FOG := [[1.0, 0.0], [0.9, 0.0], [0.2, 30.0], [0.7, 0.0], [0.5, 10.0], [0.5, 20.0], [0.2, 50.0], [0.2, 60.0],
	[0.5, 40.0], [0.16, 70.0]]
## Wiatr (WeatherManager::mWindSpeed / mCurrentWindSpeed / mNextWindSpeed) – calculateWindSpeed co klatkę
var wind_speed := 0.0
var cur_wind_speed := 0.0
var next_wind_speed := 0.0
var wind_rng := RandomNumberGenerator.new()
var current := 0                         # indeks w NAMES
var next_w := -1
var queued := -1
var transition := 0.0                    # 1 → 0 w trakcie przejścia (mTransitionFactor)
var update_time := 20.0                  # godziny do następnej zmiany pogody
var region := ""
var change_index := 0
var result := {}

func load(data_root: String) -> void:
	fb = {}
	masser = null
	secunda = null
	for p in ["res://data/openmw_fallback_defaults.json", MWWorldDB.world_path(data_root, "fallbacks.json")]:
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null:
			continue
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary and j.get("values") is Dictionary:
			for k in j["values"]:
				fb[String(k)] = String(j["values"][k])
	update_time = num("Weather_Hours_Between_Weather_Changes", 20.0)
	build_weathers()

## Weather::Weather dla każdej z 10 pogód (wartości Fallback w chwili wczytania).
func build_weathers() -> void:
	var c := content()
	if not c.is_empty():
		NAMES = (c.names as Array).duplicate()
		INI = (c.ini as Array).duplicate()
		wx = (c.wx as Array).duplicate(true)
		return
	NAMES = BASE_NAMES.duplicate()
	INI = BASE_INI.duplicate()
	wx.clear()
	for i in NAMES.size():
		var n: String = INI[i]
		var p := "Weather_%s_" % n
		var d := {"name": n, "script_id": i}
		d.cloud_texture = text(p + "Cloud_Texture")
		d.sky = _four(i, "Sky")
		d.fog = _four(i, "Fog")
		d.ambient = _four(i, "Ambient")
		d.sun = _four(i, "Sun")
		# Fallback::Map::getFloat/getInt: brak klucza → 0 (jak OpenMW; Morrowind.ini ma wszystkie klucze)
		var dd := num(p + "Land_Fog_Day_Depth", 0.0)
		d.fog_depth = [dd, dd, dd, num(p + "Land_Fog_Night_Depth", 0.0)]
		d.sun_disc_sunset = colour(p + "Sun_Disc_Sunset_Color")
		d.wind_speed = num(p + "Wind_Speed", 0.0)
		d.cloud_speed = num(p + "Cloud_Speed", 0.0)
		d.glare_view = num(p + "Glare_View", 0.0)
		d.is_storm = float(d.wind_speed) > storm_wind_speed
		d.rain_speed = num("Weather_Precip_Gravity", 0.0)
		d.rain_entrance_speed = num(p + "Rain_Entrance_Speed", 0.0)
		d.rain_max_raindrops = int(num(p + "Max_Raindrops", 0.0))
		d.rain_diameter = num(p + "Rain_Diameter", 0.0)
		d.rain_threshold = num(p + "Rain_Threshold", 0.0)
		d.rain_min_height = num(p + "Rain_Height_Min", 0.0)
		d.rain_max_height = num(p + "Rain_Height_Max", 0.0)
		d.particle_effect = String(PARTICLE_EFFECTS.get(i, ""))
		# esmfallbacks.lua generateDefaultWeathers (0.52): kręgi na wodzie, zasłanianie opadów, pochodnie, obrót efektu
		var precip := text(p + "Using_Precip") == "1"
		d.ripples = num("Weather_Rain_Ripples", 1.0) > 0.5 if precip else (num("Weather_Snow_Ripples", 0.0) > 0.5 if n == "Snow" else false)
		d.occluded = precip or n == "Snow"
		d.torches = (not precip and String(d.particle_effect).is_empty()) or n == "Ashstorm"
		d.storm_rotation = Vector3(-1, 0, 0) if n == "Blizzard" else Vector3(0, 1, 0)
		d.rain_effect = "meshes/raindrop.nif" if text(p + "Using_Precip") == "1" else ""
		d.storm_direction = Vector3(0, 1, 0)
		d.clouds_max = num(p + "Clouds_Maximum_Percent", 0.0)
		d.transition_delta = num(p + "Transition_Delta", 0.0)
		d.thunder_frequency = num(p + "Thunder_Frequency", 0.0)
		d.thunder_threshold = num(p + "Thunder_Threshold", 0.0)
		d.flash_decrement = num(p + "Flash_Decrement", 0.0)
		d.dl_factor = float(DL_FOG[i][0])
		d.dl_offset = float(DL_FOG[i][1])
		d.thunder_sounds = [text(p + "Thunder_Sound_ID_0"), text(p + "Thunder_Sound_ID_1"), text(p + "Thunder_Sound_ID_2"),
			text(p + "Thunder_Sound_ID_3")]
		# Weather::Weather: pętla deszczu tylko przy Using_Precip (pusta → „rain”, „None” → brak); pętla otoczenia
		var rl := ""
		if not String(d.rain_effect).is_empty():
			rl = text(p + "Rain_Loop_Sound_ID")
			if rl.is_empty():
				rl = "rain"
			elif rl == "None":
				rl = ""
		d.rain_loop = rl
		var al := text(p + "Ambient_Loop_Sound_ID")
		d.ambient_loop = "" if al == "None" else al
		wx.append(d)

## Weather::blank (0.52): nowy rekord pogody utworzony przez skrypt.
func blank_weather() -> Dictionary:
	var c0 := Color(0, 0, 0, 0)
	return {"name": "", "script_id": 0, "cloud_texture": "", "sky": [c0, c0, c0, c0], "fog": [c0, c0, c0, c0], "ambient": [c0, c0, c0, c0],
		"sun": [c0, c0, c0, c0], "fog_depth": [0.0, 0.0, 0.0, 0.0], "sun_disc_sunset": c0, "wind_speed": 0.0, "cloud_speed": 0.0,
		"glare_view": 0.0, "is_storm": false, "rain_speed": 0.0, "rain_entrance_speed": 1.0, "rain_max_raindrops": 0, "rain_diameter": 0.0,
		"rain_threshold": 0.0, "rain_min_height": 0.0, "rain_max_height": 0.0, "particle_effect": "", "rain_effect": "",
		"storm_direction": Vector3(0, 1, 0), "storm_rotation": Vector3(0, 1, 0), "clouds_max": 1.0, "transition_delta": 0.0,
		"thunder_frequency": 0.0, "thunder_threshold": 0.0, "flash_decrement": 0.0, "dl_factor": 0.0, "dl_offset": 0.0,
		"thunder_sounds": ["", "", "", ""], "rain_loop": "", "ambient_loop": "", "ripples": false, "occluded": false, "torches": true}

## Pogody utworzone przez skrypty LOAD w tej grze (nazwy, identyfikatory, dane) – build_weathers bierze je zamiast Fallback.
## Trzymane w Engine (meta), nie w zmiennej statycznej: Godot 4.8 potrafi ponownie uruchomić inicjalizatory statyczne
## skryptu, gdy w trakcie gry kompiluje się skrypt od niego zależny – zmiany skryptów LOAD by zniknęły.
const CONTENT_META := &"mw_weather_content"
static func content() -> Dictionary:
	return Engine.get_meta(CONTENT_META, {})
static func set_content(c: Dictionary) -> void:
	Engine.set_meta(CONTENT_META, c)

func content_end() -> void:
	if NAMES.is_empty():
		build_weathers()                  # żaden skrypt LOAD nie utworzył pogód
	else:
		set_content({"names": NAMES.duplicate(), "ini": INI.duplicate(), "wx": wx.duplicate(true)})

## Skrypty LOAD (0.52): magazyn pogód jest pusty, dopóki nie wypełni go esmfallbacks.lua albo mod.
func content_begin() -> void:
	set_content({})
	NAMES = []
	INI = []
	wx.clear()

func content_put(id: String, d: Dictionary) -> void:
	var i := index_of_record(id)
	if i >= 0:
		wx[i] = d
		return
	var b := BASE_INI.map(func(x): return String(x).to_lower()).find(id.to_lower())
	INI.append(id)
	NAMES.append(BASE_NAMES[b] if b >= 0 else id.to_lower())
	wx.append(d)

func content_erase(id: String) -> void:
	var i := index_of_record(id)
	if i >= 0:
		INI.remove_at(i)
		NAMES.remove_at(i)
		wx.remove_at(i)

## Ustawienie pogody w (indeks 0..9) – wx[w] (zbudowane przy pierwszym użyciu, gdy load() nie było wołane).
func wset(w: int) -> Dictionary:
	if wx.size() != NAMES.size():
		build_weathers()
	return wx[clampi(w, 0, wx.size() - 1)]

## Indeks pogody po identyfikatorze rekordu (StringRefId nazwy z Morrowind.ini – bez rozróżniania wielkości liter).
func index_of_record(id: String) -> int:
	for i in INI.size():
		if String(INI[i]).to_lower() == id.to_lower():
			return i
	return -1

## Identyfikator rekordu pogody („” – brak).
func record_id(i: int) -> String:
	return String(INI[i]) if i >= 0 and i < INI.size() else ""

## WeatherManager::calculateWindSpeed: cel min(8 × Wind_Speed, 70); losowa zmiana ±½ celu (½ przy deszczu),
## przyjęta tylko w przedziale (½ celu, 2 × celu).
func calculate_wind(w: int, current_speed: float) -> float:
	var d := wset(w)
	var target := minf(8.0 * float(d.wind_speed), 70.0)
	if current_speed == 0.0:
		current_speed = target
	var mult := 1.0 if String(d.rain_effect).is_empty() else 0.5
	var upd := (wind_rng.randf() - 0.5) * mult * target + current_speed
	if upd > 0.5 * target and upd < 2.0 * target:
		current_speed = upd
	return current_speed

## WeatherManager::update we wnętrzu: wiatr wyzerowany.
func reset_wind() -> void:
	wind_speed = 0.0
	cur_wind_speed = 0.0
	next_wind_speed = 0.0

func num(k: String, def := 0.0) -> float:
	var v := String(fb.get(k, ""))
	return float(v) if v.is_valid_float() else def

## Fallback::Map::getColour: „r,g,b” (0–255) → kolor; brak klucza albo zły zapis – szarość 0,5 (middle gray).
func colour(k: String) -> Color:
	var p := String(fb.get(k, "")).split(",")
	if p.size() != 3 or not (p[0].strip_edges().is_valid_float() and p[1].strip_edges().is_valid_float() and p[2].strip_edges().is_valid_float()):
		return Color(0.5, 0.5, 0.5, 1.0)
	return Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, 1.0)

func text(k: String) -> String:
	return String(fb.get(k, ""))

## Nazwa pogody portu z nazwy portu albo nazwy z Morrowind.ini / OpenMW („Thunderstorm” → „thunder”).
static func canon(name: String) -> String:
	var n := name.to_lower()
	var c := content()
	var names: Array = c.get("names", BASE_NAMES)
	var ini: Array = c.get("ini", BASE_INI)
	if n in names:
		return n
	for i in ini.size():
		if String(ini[i]).to_lower() == n:
			return names[i]
	return n

func idx(name: String) -> int:
	return maxi(0, NAMES.find(name.to_lower()))

# --- pory dnia --------------------------------------------------------------------------------------

func times() -> Dictionary:
	var sunrise := num("Weather_Sunrise_Time", 6.0)
	var sunset := num("Weather_Sunset_Time", 18.0)
	return {"sunrise": sunrise, "sunset": sunset, "night_start": sunset + num("Weather_Sunset_Duration", 2.0),
		"night_end": sunrise, "day_start": sunrise + num("Weather_Sunrise_Duration", 2.0), "day_end": sunset,
		"sunrise_duration": num("Weather_Sunrise_Duration", 2.0)}

## Pre-/Post-Sunrise/Sunset_Time dla „Sky”, „Ambient”, „Fog”, „Sun” (brak klucza = 0).
func _setting(prefix: String) -> Array:
	return [num("Weather_%s_Pre-Sunrise_Time" % prefix), num("Weather_%s_Post-Sunrise_Time" % prefix),
		num("Weather_%s_Pre-Sunset_Time" % prefix), num("Weather_%s_Post-Sunset_Time" % prefix)]

## TimeOfDayInterpolator::getValue: vals = [wschód, dzień, zachód, noc] (Color albo float).
func tod(vals: Array, hour: float, prefix: String):
	var t := times()
	var s := _setting(prefix)
	var pre_rise: float = s[0]
	var post_rise: float = s[1]
	var pre_set: float = s[2]
	var post_set: float = s[3]
	if hour < t.night_end - pre_rise or hour > t.night_start + post_set:
		return vals[3]
	if hour >= t.night_end - pre_rise and hour <= t.day_start + post_rise:
		var d: float = t.day_start + post_rise - t.night_end + pre_rise
		var mid: float = t.night_end - pre_rise + d / 2.0
		if hour <= mid:
			return lerp(vals[0], vals[3], (mid - hour) / d * 2.0 if d > 0 else 0.0)
		return lerp(vals[0], vals[1], (hour - mid) / d * 2.0 if d > 0 else 1.0)
	if hour > t.day_start + post_rise and hour < t.day_end - pre_set:
		return vals[1]
	var d2: float = t.night_start + post_set - t.day_end + pre_set
	var mid2: float = t.day_end - pre_set + d2 / 2.0
	if hour <= mid2:
		return lerp(vals[2], vals[1], (mid2 - hour) / d2 * 2.0 if d2 > 0 else 0.0)
	return lerp(vals[2], vals[3], (hour - mid2) / d2 * 2.0 if d2 > 0 else 1.0)

func _four(w: int, what: String) -> Array:
	var n: String = INI[w]
	return [colour("Weather_%s_%s_Sunrise_Color" % [n, what]), colour("Weather_%s_%s_Day_Color" % [n, what]),
		colour("Weather_%s_%s_Sunset_Color" % [n, what]), colour("Weather_%s_%s_Night_Color" % [n, what])]

## calculateResult dla jednej pogody (wartości z wx – MWWorld::Weather).
func calc(w: int, hour: float) -> Dictionary:
	var d := wset(w)
	var t := times()
	var r := {}
	r.sky = tod(d.sky, hour, "Sky")
	r.fog = tod(d.fog, hour, "Fog")
	r.ambient = tod(d.ambient, hour, "Ambient")
	r.sun = tod(d.sun, hour, "Sun")
	r.fog_depth = tod(d.fog_depth, hour, "Fog")
	r.cloud_texture = String(d.cloud_texture)
	r.cloud_speed = float(d.cloud_speed)
	r.base_wind_speed = float(d.wind_speed)
	r.glare = float(d.glare_view)
	r.dl_fog_factor = float(d.dl_factor)
	r.dl_fog_offset = float(d.dl_offset)
	# gwiazdy (mNightFade): ustawienia „Stars”
	var sp := num("Weather_Stars_Post-Sunset_Start", 1.0)
	var spr := num("Weather_Stars_Pre-Sunrise_Finish", 2.0)
	var sfd := num("Weather_Stars_Fading_Duration", 2.0)
	r.night_fade = _stars(hour, t, [spr, sfd - spr, sp, sfd - sp])
	# tarcza słońca: kolor o zachodzie i przezroczystość (zachód/wschód)
	var pre := num("Weather_Sun_Pre-Sunset_Time", 0.0)
	var disc := Color.WHITE
	if hour >= t.day_end - pre:
		var f := minf(1.0, (hour - (t.day_end - pre)) / pre) if pre > 0 else 1.0
		disc = Color.WHITE.lerp(d.sun_disc_sunset, f)
		var amb: Color = r.ambient
		disc = Color(minf(1.0, disc.r + disc.r * amb.r), minf(1.0, disc.g + disc.g * amb.g), minf(1.0, disc.b + disc.b * amb.b))
	var a := 1.0
	if hour >= t.day_end:
		var fade := minf(1.0, (hour - t.day_end) / (t.night_start - t.day_end))
		a = 1.0 - fade * fade
	elif hour >= t.night_end and hour <= t.night_end + t.sunrise_duration / 2.0:
		a = hour - t.night_end
	disc.a = clampf(a, 0.0, 1.0)
	r.sun_disc = disc
	return r

func _stars(hour: float, t: Dictionary, s: Array) -> float:
	# TimeOfDayInterpolator<float>(0, 0, 0, 1) z ustawieniami „Stars”
	var pre_rise: float = s[0]
	var post_rise: float = s[1]
	var pre_set: float = s[2]
	var post_set: float = s[3]
	if hour < t.night_end - pre_rise or hour > t.night_start + post_set:
		return 1.0
	if hour >= t.night_end - pre_rise and hour <= t.day_start + post_rise:
		var d: float = t.day_start + post_rise - t.night_end + pre_rise
		var mid: float = t.night_end - pre_rise + d / 2.0
		return lerpf(0.0, 1.0, (mid - hour) / d * 2.0) if hour <= mid and d > 0 else 0.0
	if hour > t.day_start + post_rise and hour < t.day_end - pre_set:
		return 0.0
	var d2: float = t.night_start + post_set - t.day_end + pre_set
	var mid2: float = t.day_end - pre_set + d2 / 2.0
	return 0.0 if hour <= mid2 or d2 <= 0 else lerpf(0.0, 1.0, (hour - mid2) / d2 * 2.0)

## Opady i dźwięki pogody (calculateResult: mRainEffect, mParticleEffect, parametry deszczu, burza, pętle dźwięków).
func _precip(w: int) -> Dictionary:
	var d := wset(w)
	return {"rain": not String(d.rain_effect).is_empty(), "rain_effect": String(d.rain_effect), "ripples": bool(d.ripples),
		"occluded": bool(d.occluded), "storm_rotation": d.storm_rotation, "storm_direction": d.storm_direction, "torches": bool(d.torches),
		"particle_effect_path": String(d.particle_effect), "is_storm": bool(d.is_storm),
		"rain_max_raindrops": int(d.rain_max_raindrops), "rain_diameter": float(d.rain_diameter),
		"rain_height_min": float(d.rain_min_height), "rain_height_max": float(d.rain_max_height),
		"rain_entrance_speed": float(d.rain_entrance_speed), "rain_speed": float(d.rain_speed),
		"ambient_loop": String(d.ambient_loop), "rain_loop": String(d.rain_loop)}

# --- burza: błyskawice i grzmoty (Weather::calculateThunder) ---------------------------------------------
var flash := PackedFloat32Array()        # mFlashBrightness każdej pogody
var rng := RandomNumberGenerator.new()
var thunder_sounds: Array[String] = []   # grzmoty do odtworzenia (playSound bez pozycji), odbiera środowisko

## Jasność błysku pogody w przejściu o udziale ratio (Weather::calculateThunder): poniżej Thunder_Threshold
## albo bez Thunder_Frequency – zero; inaczej spadek o Flash_Decrement / s i uderzenie z szansą
## Thunder_Frequency × 10 / 60 × dt × (ratio − próg) / (1 − próg).
func calculate_thunder(w: int, ratio: float, dt: float, paused: bool) -> float:
	if flash.size() != NAMES.size():
		flash.resize(NAMES.size())
	if not paused:
		var d := wset(w)
		var freq := float(d.thunder_frequency)
		var th := float(d.thunder_threshold)
		if ratio >= th and freq > 0.0:
			var dec := float(d.flash_decrement) * dt
			flash[w] = 0.0 if dec > flash[w] else flash[w] - dec
			var chance := (freq * 10.0 / 60.0) * dt * (ratio - th) / (1.0 - th)
			if rng.randf() <= chance:
				_lightning(w)
		else:
			flash[w] = 0.0
	return flash[w]

## Uderzenie (lightningAndThunder): odległość 0–3 (rollDice(4)) – błysk 1 − 0,25 × odległość (sumuje się)
## i grzmot Thunder_Sound_ID_<odległość>.
func _lightning(w: int) -> void:
	var dist := rng.randi_range(0, 3)
	flash[w] += 1.0 - dist * 0.25
	var snd := String(wset(w).thunder_sounds[dist])
	if not snd.is_empty():
		thunder_sounds.append(snd)

## Błysk w klatce (WeatherManager::calculateWeatherResult): suma pogody obecnej (udział mTransitionFactor)
## i docelowej (1 − mTransitionFactor); dodawany do koloru mgły, otoczenia i słońca.
func thunder(dt: float, paused := false) -> float:
	if next_w >= 0:
		return calculate_thunder(current, transition, dt, paused) + calculate_thunder(next_w, 1.0 - transition, dt, paused)
	return calculate_thunder(current, 1.0, dt, paused)

## Wynik z uwzględnieniem przejścia (calculateTransitionResult). wind=true: krok calculateWindSpeed (raz na klatkę
## niezatrzymanej gry – WeatherManager::update zapamiętuje wynik w mWindSpeed / mCurrentWindSpeed / mNextWindSpeed).
func compute(hour: float, wind := false) -> Dictionary:
	if next_w < 0:
		result = calc(current, hour)
		result.next_cloud_texture = ""
		result.cloud_blend = 0.0
		result.merge(_precip(current), true)
		result.precip_alpha = 1.0
		result.ambient_volume = 1.0
		var ws := calculate_wind(current, wind_speed)
		result.wind_speed = ws
		result.current_wind_speed = ws
		result.next_wind_speed = 0.0
	else:
		var f := 1.0 - transition
		var a := calc(current, hour)
		var b := calc(next_w, hour)
		result = a.duplicate()
		for k in ["sky", "fog", "ambient", "sun", "sun_disc"]:
			result[k] = (a[k] as Color).lerp(b[k], f)
		for k in ["fog_depth", "dl_fog_factor", "dl_fog_offset", "base_wind_speed", "cloud_speed", "glare", "night_fade"]:
			result[k] = lerpf(a[k], b[k], f)
		var cw := calculate_wind(current, cur_wind_speed)
		var nw := calculate_wind(next_w, next_wind_speed)
		result.current_wind_speed = cw
		result.next_wind_speed = nw
		result.wind_speed = lerpf(cw, nw, f)
		result.next_cloud_texture = b.cloud_texture
		result.cloud_blend = clampf(f / maxf(float(wset(next_w).clouds_max), 0.001), 0.0, 1.0)
		# opady: do progu Rain_Threshold pogody docelowej – obecnej (gaśnie), potem docelowej (narasta)
		var th := float(wset(next_w).rain_threshold)
		if th <= 0.0:
			th = 0.5
		if f < th:
			result.merge(_precip(current), true)
			result.precip_alpha = 1.0 - f / th
		else:
			result.merge(_precip(next_w), true)
			result.precip_alpha = (f - th) / (1.0 - th)
		result.ambient_volume = result.precip_alpha
	if wind:
		wind_speed = float(result.wind_speed)
		cur_wind_speed = float(result.current_wind_speed)
		next_wind_speed = float(result.next_wind_speed)
	return result

## Orbita słońca (WeatherManager::update): 1 → −1 od wschodu do zmierzchu (mNightStart), −1 → 1 nocą.
func sun_orbit(hour: float) -> float:
	var t := times()
	var h := hour
	var ns: float = t.night_start
	if h < t.sunrise:
		h += 24.0
	if ns < t.sunrise:
		ns += 24.0
	if h < ns:
		return 1.0 - 2.0 * (h - t.sunrise) / (ns - t.sunrise)
	return 2.0 * (h - ns) / (24.0 - (ns - t.sunrise)) - 1.0

## Kierunek DO słońca w układzie MW (x wschód, y północ, z góra): pozycja światła = −(−400·orbita, 75, −100).
func sun_direction_mw(hour: float) -> Vector3:
	return Vector3(400.0 * sun_orbit(hour), -75.0, 100.0).normalized()

## Kierunek DO tarczy słońca (MW): RenderingManager::setSunDirection – położenie = −kierunek światła, ale
## z = 400 − |x| (tarcza, poświata i błysk wyżej niż światło; światło zostaje −kierunek, bo [Shaders] match
## sunlight to sun = false). W południe tarcza ~75° nad horyzontem, światło ~47°.
func sun_disc_direction_mw(hour: float) -> Vector3:
	var x := 400.0 * sun_orbit(hour)
	return Vector3(x, -75.0, 400.0 - absf(x)).normalized()

## Gęstość mgły pod wodą (Water_Underwater*Fog, przejścia jak mgła) – FogManager: początek = d × (1 − f).
func underwater_fog(hour: float) -> float:
	return tod([num("Water_UnderwaterSunriseFog", 3.0), num("Water_UnderwaterDayFog", 2.5),
		num("Water_UnderwaterSunsetFog", 3.0), num("Water_UnderwaterNightFog", 4.0)], hour, "Fog")

## WeatherManager::getSunPercentage: 0 nocą, narastanie w czasie wschodu, 1 w dzień, spadek w czasie zachodu.
func sun_percentage(hour: float) -> float:
	var t := times()
	if hour <= float(t.night_end) or hour >= float(t.night_start):
		return 0.0
	if hour <= float(t.day_start):
		return (hour - float(t.night_end)) / maxf(float(t.sunrise_duration), 0.001)
	if hour > float(t.day_end):
		return 1.0 - (hour - float(t.day_end)) / maxf(num("Weather_Sunset_Duration", 2.0), 0.001)
	return 1.0

## WeatherManager::getSunVisibility: Glare_View pogody (w przejściu do pogody z mniejszym zachmurzeniem – mieszane).
func glare_view() -> float:
	var g := float(wset(current).glare_view)
	if next_w >= 0:
		var cmax := float(wset(next_w).clouds_max)
		if transition < cmax and cmax > 0.0:
			var t2 := transition / cmax
			return (1.0 - t2) * g + t2 * float(wset(next_w).glare_view)
	return g

## Widoczność słońca dla odblasków (setSunColour: Glare_View × glareFade – szczyt w połowie dnia, 0 nocą).
func sun_visibility(glare: float, hour: float) -> float:
	var t := times()
	var peak: float = t.sunrise + (t.night_start - t.sunrise) / 2.0
	var f := 1.0
	if hour < t.sunrise or hour > t.night_start:
		f = 0.0
	elif hour < peak:
		f = 1.0 - (peak - hour) / (peak - t.sunrise)
	else:
		f = 1.0 - (hour - peak) / (t.night_start - peak)
	return glare * f

func is_night(hour: float) -> bool:
	var t := times()
	return hour >= t.night_start or hour <= t.sunrise

# --- zmiany pogody ----------------------------------------------------------------------------------

func in_transition() -> bool:
	return next_w >= 0

## addWeatherTransition: od razu, gdy nie ma przejścia; inaczej w kolejce.
func add_transition(w: int) -> void:
	if not in_transition() and w != current:
		next_w = w
		transition = 1.0
	elif in_transition() and w != next_w:
		queued = w

## Natychmiast (początek gry, wczytanie, tryb zrzutu).
func force(w: int) -> void:
	current = w
	next_w = -1
	queued = -1
	transition = 0.0

## updateWeatherTransitions: realne sekundy × Transition_Delta pogody docelowej.
func update_transition(real_seconds: float) -> void:
	if not in_transition():
		if queued >= 0:
			add_transition(queued)
			queued = -1
		return
	var delta := float(wset(next_w).transition_delta)
	transition -= real_seconds * delta
	if transition <= 0.0:
		current = next_w
		next_w = -1
		transition = 0.0
		if queued >= 0:
			var q := queued
			queued = -1
			add_transition(q)

## Losowanie pogody regionu (RegionWeather::chooseNewWeather) – rzut 0..99 wg skumulowanych szans.
static func choose(chances: Dictionary, roll: int) -> String:
	var sum := 0
	var names: Array = content().get("names", BASE_NAMES)
	for k in names:
		sum += int(chances.get(k, 0))
		if roll < sum:
			return k
	return String(names[0]) if not names.is_empty() else "clear"

## Upływ czasu gry (godziny): co Hours_Between_Weather_Changes nowa pogoda regionu.
func advance_hours(hours: float) -> bool:
	update_time -= hours
	if update_time <= 0.0:
		update_time += maxf(num("Weather_Hours_Between_Weather_Changes", 20.0), 1.0)
		change_index += 1
		return true
	return false

# --- księżyce (MoonModel, weather.cpp) ---------------------------------------------------------------

## Fazy jak MWRender::MoonState::Phase (kolejność wyliczenia) i nazwy tekstur Moon::setPhase.
const MOON_PHASE_TEX := ["full", "three_wan", "half_wan", "one_wan", "new", "one_wax", "half_wax", "three_wax"]
## Moon::getPhaseInt: 0 nów … 4 pełnia.
const MOON_PHASE_INT := [4, 3, 2, 1, 0, 1, 2, 3]

class MoonModel:
	var fade_in_start := 0.0
	var fade_in_finish := 0.0
	var fade_out_start := 0.0
	var fade_out_finish := 0.0
	var axis_offset := 0.0
	var speed := 0.0
	var daily_increment := 0.0
	var fade_start_angle := 0.0
	var fade_end_angle := 0.0
	var early_fade_angle := 0.0
	var size := 0.0
	var sunrise_hour := 6.0
	var sunset_hour := 18.0
	var degrees_per_hour := 0.0

	func _init(w, name: String) -> void:
		var p := "Moons_%s_" % name
		fade_in_start = w.num(p + "Fade_In_Start")
		fade_in_finish = w.num(p + "Fade_In_Finish")
		fade_out_start = w.num(p + "Fade_Out_Start")
		fade_out_finish = w.num(p + "Fade_Out_Finish")
		axis_offset = w.num(p + "Axis_Offset")
		speed = f32(w.num(p + "Speed"))
		daily_increment = f32(fmod(f32(w.num(p + "Daily_Increment")), 24.0))
		fade_start_angle = w.num(p + "Fade_Start_Angle")
		fade_end_angle = f32(w.num(p + "Fade_End_Angle"))
		early_fade_angle = f32(w.num(p + "Moon_Shadow_Early_Fade_Angle"))
		size = w.num(p + "Size")
		sunrise_hour = f32(w.num("Weather_Sunrise_Time", 6.0))
		sunset_hour = f32(w.num("Weather_Sunset_Time", 18.0))
		setup()

	## Prędkość zależy od długości dnia (0.52): Speed × 180° / dzień; najmniej 180° w 23 godziny (poza ujemną).
	func setup() -> void:
		degrees_per_hour = f32(_sdiv(f32(speed * 180.0), f32(sunset_hour - sunrise_hour)))
		if degrees_per_hour >= 0.0:
			degrees_per_hour = maxf(degrees_per_hour, f32(180.0 / 23.0))
		_build_cycle()

	## Arytmetyka pojedynczej precyzji jak w OpenMW (float): granica 180° (zachód) wypada tak samo.
	static func f32(x: float) -> float:
		return PackedFloat32Array([x])[0]

	const ONE_MINUTE := 0.0167
	const EPS := 1e-4
	const CYCLE := 24                 # 8 faz po 3 dni
	const START_INCREMENTS := 17      # początek: 16 Last Seed 427

	var _cycle: Array = []            # [godzina wschodu, godzina zmiany na wschód następnego dnia] dla dni cyklu

	static func _sdiv(a: float, b: float) -> float:
		if b != 0.0:
			return a / b
		return 0.0 if a == 0.0 else 3.4028235e38 * signf(a)

	func rotation(hours: float) -> float:
		return f32(degrees_per_hour * f32(hours))

	func _until_visible() -> float:
		return f32(_sdiv(f32(fade_end_angle - early_fade_angle), rotation(1.0)))

	func _until_invisible() -> float:
		return f32(_sdiv(f32(f32(180.0 - fade_end_angle) + early_fade_angle), rotation(1.0)))

	static func _hour_of_day(h: float) -> float:
		var r := f32(fmod(f32(h), 24.0))
		return f32(r + 24.0) if r < 0.0 else r

	static func _day_of_cycle(day: int) -> int:
		return posmod(day - 1, CYCLE)

	## Godzina wschodu w danym dniu (pętla 24-dniowa od 16 Last Seed).
	func rise_hour(day: int) -> float:
		if daily_increment == 0.0:
			return 0.0
		var skipped := f32(f32(24.0 - absf(f32(24.0 / daily_increment))) * floorf(f32(f32(day + START_INCREMENTS - 1) / 24.0)))
		var h := f32(fmod(f32(daily_increment * f32(f32(day + START_INCREMENTS - 1) - skipped)), 24.0))
		if daily_increment < 0.0 and h > EPS:
			h = f32(h - 24.0)
		if daily_increment >= 0.0 and h <= EPS:
			h = f32(h + 24.0)
		return h

	func _invisible_hour(hour: float, rise: float) -> bool:
		var t := _hour_of_day(f32(hour - rise))
		return t < _until_visible() or t >= f32(_until_invisible() - EPS)

	## Godzina, o której księżyc – niewidoczny – przechodzi na wschód następnego dnia (999 – wcale).
	func handover_hour(prev: float, next: float) -> float:
		var inv := func(h: float) -> bool:
			var transparent := hourly_alpha(h) <= 0.0
			return (transparent or _invisible_hour(h, prev)) and (_invisible_hour(h, next) or (transparent and h < sunrise_hour))
		if inv.call(0.0):
			return 0.0
		var fade := f32(fade_out_finish - f32(ONE_MINUTE))
		var out := 999.0
		if fade >= 0.0 and inv.call(fade):
			out = fade
		for r in [prev, next]:
			var h := _hour_of_day(f32(r + _until_invisible()))
			if inv.call(h):
				out = minf(out, h)
		return out

	func _build_cycle() -> void:
		_cycle.resize(CYCLE)
		var first := 1 - CYCLE
		var cur := rise_hour(first)
		for day in range(first + 1, CYCLE + 1):
			var nxt := rise_hour(day)
			var ho := handover_hour(cur, nxt)
			if day >= 1:
				_cycle[_day_of_cycle(day)] = [cur, ho]
			if ho < 24.0:
				cur = nxt

	## Kąt od horyzontu wschodu (0 … 180, po zachodzie 0).
	func angle(day: int, hour: float) -> float:
		var h := f32(hour)
		var c: Array = _cycle[_day_of_cycle(day)]
		var rise: float = _cycle[_day_of_cycle(day + 1)][0] if h >= c[1] else c[0]
		var t := f32(h - rise)
		if t < 0.0:
			t = f32(t + 24.0)
		var a := rotation(t)
		return a if absf(a) < 180.0 else 0.0

	func hourly_alpha(hour: float) -> float:
		# Morrowind gasi księżyc minutę wcześniej – tylko gdy są godziny, w których jest przezroczysty
		var out_finish := f32(fade_out_finish - f32(ONE_MINUTE)) if fade_in_start > fade_out_finish else fade_out_finish
		if hour >= fade_out_start and hour < out_finish:
			return (out_finish - hour) / (out_finish - fade_out_start)
		if hour >= out_finish and hour < fade_in_start:
			return 0.0
		if hour >= fade_in_start and hour < fade_in_finish:
			return (hour - fade_in_start) / (fade_in_finish - fade_in_start)
		return 1.0

	func early_shadow_alpha(a: float) -> float:
		var e1 := fade_end_angle - early_fade_angle
		var end2 := 180.0 - fade_end_angle
		var e2 := end2 + early_fade_angle
		if a >= e1 and a < fade_end_angle:
			return (a - e1) / early_fade_angle
		if a >= fade_end_angle and a < end2:
			return 1.0
		if a >= end2 and a < e2:
			return (e2 - a) / early_fade_angle
		return 0.0

	## Udział tekstury fazy względem jednolitej tarczy w kolorze nieba (wschód/zachód).
	func shadow_blend(a: float) -> float:
		var fade := fade_start_angle - fade_end_angle
		var end2 := 180.0 - fade_end_angle
		var start2 := 180.0 - fade_start_angle
		if a >= fade_end_angle and a < fade_start_angle:
			return (a - fade_end_angle) / fade
		if a >= fade_start_angle and a < start2:
			return 1.0
		if a >= start2 and a < end2:
			return (end2 - a) / fade
		return 0.0

	## Pełnia 16 Last Seed, potem cykl 3-dniowy (indeks MOON_PHASE_TEX); faza zmienia się razem z godziną wschodu.
	func phase(day: int, hour: float) -> int:
		var d := day + 1 if f32(hour) >= float(_cycle[_day_of_cycle(day)][1]) else day
		return (d / 3) % 8

	## calculateState: kąt, przesunięcie osi, faza, mieszanie cienia, alfa.
	func state(day: int, hour: float) -> Dictionary:
		var a := angle(day, hour)
		return {"angle": a, "axis": axis_offset, "phase": phase(day, hour), "shadow_blend": shadow_blend(a),
			"alpha": early_shadow_alpha(a) * hourly_alpha(hour)}

	## Moon::setState: kierunek rotX(kąt) · rotZ(oś) · (0, 1, 0) w układzie MW (x wschód, y północ, z góra)
	## i osie kwadratu (u, v) – kwadrat zwrócony do kamery.
	static func direction_mw(st: Dictionary) -> Array:
		var ax := deg_to_rad(float(st.angle))
		var az := deg_to_rad(float(st.axis))
		var dir := Vector3(-sin(az) * cos(ax), cos(az) * cos(ax), sin(ax))
		var u := Vector3(cos(az), sin(az), 0.0)
		var v := Vector3(-sin(az) * sin(ax), cos(az) * sin(ax), -cos(ax))
		return [dir, u, v]

var masser: MoonModel = null
var secunda: MoonModel = null

func moons() -> Array:
	if masser == null:
		masser = MoonModel.new(self, "Masser")
		secunda = MoonModel.new(self, "Secunda")
	return [masser, secunda]
