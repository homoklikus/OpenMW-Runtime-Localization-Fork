extends Node
## Muzyka jak w OpenMW 0.51: część muzyczna SoundManager (streamMusic z typem Normal/MWScript – muzyki skryptu
## MWScript nie przerywają strumienie Normal; advanceMusic z wyciszeniem; updateMusic: po końcu utworu następny
## albo typ Normal) oraz playlisty skryptu scripts/omw/music/music.lua. Gdy wbudowane skrypty Lua OpenMW są
## włączone (music.lua działa w porcie), playlisty prowadzi oryginalny skrypt, a tutaj zostaje tylko SoundManager
## (lua_playlists = true). Bez nich – ta sama logika music.lua w GDScript (tick): bitwa (priorytet 10) przed
## eksploracją (100), kolejność losowa bez powtórzenia na styku kolejek, „newPlaylist == currentPlaylist and
## musicPlaying” – nie przerywa, śmierć gracza: music/special/mw_death.mp3 (Normal). Głośność jak OpenMW [Sound]
## music volume 0,5.

var data_root := ""
var enabled := true
var volume := 0.5
var fade_time := 1.0

var playlists := {}            # id → {"priority", "tracks": [ścieżki względne], "order": [indeksy], "active"}
var current := ""              # id bieżącej playlisty (currentPlaylist music.lua)
var music_type := "normal"     # SoundManager::mMusicType: normal | mwscript
var track := ""                # bieżący plik (względem <dane>)
var lua_playlists := false     # playlisty prowadzi scripts/omw/music/music.lua (wbudowane skrypty Lua)
var _player: AudioStreamPlayer = null
var _fade := 0.0               # > 0: wyciszanie w toku (pozostały czas)
var _fade_len := 1.0
var _next := ""
var _skipped_frame := false
var rng := RandomNumberGenerator.new()
var started := 0               # testy: ile utworów rozpoczęto
var logic_runs := 0            # test_mechanics_owner: ile klatek wykonała logika playlist GDScript

func setup(root: String) -> void:
	data_root = root
	rng.randomize()
	_register("battle", 10)
	_register("explore", 100)

func _register(id: String, priority: int) -> void:
	var tracks := []
	# etap 11: profil z modami – utwory z katalogu profilu i katalogów bazy (VFS: suma katalogów, bez powtórzeń)
	for root in [data_root] + Array(MWModelCache.base_roots):
		var d := DirAccess.open(String(root).path_join("music").path_join(id))
		if d != null:
			for f in d.get_files():
				var t := "music/%s/%s" % [id, f]
				if not t in tracks:          # helpers.getTracksFromDirectory: vfs.pathsWithPrefix – każdy plik
					tracks.append(t)
	tracks.sort()
	playlists[id] = {"priority": priority, "tracks": tracks, "order": _order(tracks.size(), -1), "active": id == "explore"}

## helpers.initTracksOrder + zamiana, gdy pierwszy z nowej kolejki to ostatnio grany (music.lua).
func _order(n: int, last: int) -> Array:
	var o := range(n)
	for i in range(n - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = o[i]
		o[i] = o[j]
		o[j] = t
	if n > 1 and o[n - 1] == last:            # zdejmowany jest koniec tablicy (table.remove)
		var k := rng.randi_range(0, n - 2)
		var t2 = o[n - 1]
		o[n - 1] = o[k]
		o[k] = t2
	return o

func is_playing() -> bool:
	return _player != null and is_instance_valid(_player) and _player.playing

## music.lua onFrame (tylko gdy playlist nie prowadzi skrypt Lua): in_combat – helpers.isInCombat (aktor
## z celem walki i AI włączone), dead – gracz martwy. Co klatkę także updateMusic (wyciszenie, następny utwór).
func tick(delta: float, in_combat: bool, dead := false) -> void:
	update(delta)
	if lua_playlists or not enabled:
		return
	logic_runs += 1
	if not _skipped_frame:                   # „Skip a first frame to allow other scripts to update playlists state”
		_skipped_frame = true
		return
	var playing := is_playing()
	if dead and playing:
		return
	playlists.battle.active = in_combat
	var want := ""
	for id in playlists:
		var pl: Dictionary = playlists[id]
		if bool(pl.get("active", false)) and not (pl.tracks as Array).is_empty():
			if want.is_empty() or int(pl.priority) < int(playlists[want].priority):
				want = id
	if want.is_empty():
		stop_lua()                           # ambient.stopMusic()
		current = ""
		return
	if want == current and playing:
		return
	_switch(want)

func _switch(id: String) -> void:
	var pl: Dictionary = playlists[id]
	var order: Array = pl.order
	if order.is_empty():
		order = _order((pl.tracks as Array).size(), -1)
	var idx: int = order.pop_back()
	if order.is_empty():
		order = _order((pl.tracks as Array).size(), idx)
	pl.order = order
	stream(String(pl.tracks[idx]), "normal", fade_time)
	current = id

## SoundManager::streamMusic: strumień Normal nie przerywa muzyki MWScript.
func stream(file: String, type := "normal", fade := 1.0) -> void:
	if music_type == "mwscript" and type != "mwscript":
		return
	music_type = type
	_advance(file.replace("\\", "/").to_lower(), fade)

## ambient.streamMusic (soundbindings.cpp: MusicType::Normal, ścieżka VFS bez poprawiania).
func stream_lua(file: String, fade := 1.0) -> void:
	stream(file, "normal", fade)

## MWScript StreamMusic (Misc::ResourceHelpers::correctMusicPath: prefiks „music/”, MusicType::MWScript).
func stream_script(file: String, fade := 1.0) -> void:
	var f := file.replace("\\", "/").to_lower()
	if not f.begins_with("music/"):
		f = "music/" + f
	stream(f, "mwscript", fade)

## ambient.stopMusic: muzyki MWScript nie zatrzymuje.
func stop_lua() -> void:
	if music_type == "mwscript":
		return
	stop_music()

## Engine::go: muzyka tytułowa w menu głównym (MWSound::titleMusic, MusicType::Normal – playlisty gry ją zastąpią).
const TITLE_MUSIC := "music/special/morrowind title.mp3"

func play_title() -> bool:
	if not enabled or not FileAccess.file_exists(MWModelCache.resolve_root(data_root, TITLE_MUSIC).path_join(TITLE_MUSIC)):
		push_warning("Title music not found")
		return false
	music_type = "normal"
	current = ""
	_next = ""
	_fade = 0.0
	_start(TITLE_MUSIC)
	return is_playing()

## SoundManager::stopMusic.
func stop_music() -> void:
	_next = ""
	_fade = 0.0
	_stop()
	track = ""

## Wstrzymanie na czas filmu (pauseSounds VideoPlayback).
func set_paused(on: bool) -> void:
	if _player != null and is_instance_valid(_player):
		_player.stream_paused = on

## LevelupDialog::onOpen: streamMusic(triumphMusic, MusicType::Normal).
func play_triumph() -> void:
	stream("music/special/mw_triumph.mp3", "normal", fade_time)

## music.lua playerDied (zdarzenie „Died” gracza) – tylko bez skryptu Lua playlist.
func player_died() -> void:
	if lua_playlists:
		return
	stream("music/special/mw_death.mp3", "normal", fade_time)

## SoundManager::advanceMusic: gdy nic nie gra – od razu, inaczej wyciszenie bieżącego i potem następny.
func _advance(file: String, fade: float) -> void:
	if not is_playing():
		_start(file)
		return
	_next = file
	_fade = maxf(fade, 0.01)
	_fade_len = _fade

## SoundManager::updateMusic.
func update(delta: float) -> void:
	if _fade > 0.0:
		_fade -= delta
		if is_playing():
			_player.volume_db = linear_to_db(maxf(volume * clampf(_fade / _fade_len, 0.0, 1.0), 0.0001))
		if _fade > 0.0:
			return
		_fade = 0.0
		_stop()
	if not is_playing():
		_stop()
		if not _next.is_empty():
			var n := _next
			_next = ""
			_start(n)
		else:
			music_type = "normal"

func _stop() -> void:
	if _player != null and is_instance_valid(_player):
		_player.queue_free()
	_player = null

func _start(file: String) -> void:
	_stop()
	if not enabled:                                   # wyłączona (np. zamykanie gry) – nic nie startuje
		return
	track = file
	var path := MWModelCache.resolve_root(data_root, file).path_join(file)
	var s: AudioStream = null
	if FileAccess.file_exists(path):
		match file.get_extension().to_lower():
			"mp3": s = AudioStreamMP3.load_from_file(path)
			"wav": s = AudioStreamWAV.load_from_file(path)
			"ogg": s = AudioStreamOggVorbis.load_from_file(path)
	if s == null:
		push_warning("Failed to load audio from \"%s\"" % file)
		return
	_player = AudioStreamPlayer.new()
	_player.stream = s
	_player.volume_db = linear_to_db(maxf(volume, 0.0001))
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_player)
	_player.play()
	started += 1
	print("MWMUSIC Playing \"%s\"" % file)
