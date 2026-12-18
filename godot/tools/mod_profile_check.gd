extends Node
## Etap 11: sprawdzenie profilu z modami na RTX (MCP Godota: godot_run_start ze sceną
## res://tools/mod_profile_check.tscn, bez przejmowania wejścia – okno bez fokusu). Konfiguracja jak w długiej sesji:
## res://tools/soak_config.json {"data": katalog profilu, "start": komórka, "cli": {"base": konwersja bazowa}}.
## Po wczytaniu komórki: NPC (rekord, animacja bezczynności, liczba siatek, materiały bez tekstury), przedmioty
## z ekwipunku NPC, zrzut ekranu do res://tools/soak_out/mod_check.png; wiersz MWGODOT_MODCHECK, potem koniec.
## Zapisy i ustawienia w user://soak – profil i zapisy gracza bez zmian.

var main: Node
var t := 0.0
var done := false

func _ready() -> void:
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://tools/soak_config.json"))
	if not cfg is Dictionary:
		get_tree().quit(2)
		return
	var dir := ProjectSettings.globalize_path("user://soak")
	DirAccess.make_dir_recursive_absolute(dir.path_join("saves"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/soak_out"))
	var sp := dir.path_join("settings.json")
	var f := FileAccess.open(sp, FileAccess.WRITE)
	f.store_string(JSON.stringify({"window_mode": "windowed", "resolution": "1600x900", "vsync": false}))
	f.close()
	for kv in [["data", str(cfg.get("data", ""))], ["settings", sp], ["no-focus", "1"], ["project", dir],
			["saves", dir.path_join("saves")], ["start", str(cfg.get("start", "Seyda Neen"))], ["player-storage", dir.path_join("player")]]:
		ProjectSettings.set_setting("mwgodot/cli/" + kv[0], kv[1])
	if cfg.get("cli") is Dictionary:
		for k in cfg["cli"]:
			ProjectSettings.set_setting("mwgodot/cli/" + String(k), str(cfg["cli"][k]))
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(main)

func _process(dt: float) -> void:
	t += dt
	if done or t < 12.0 or main == null or main.get("game_state") != "running":
		if t > 90.0 and not done:
			print("MWGODOT_MODCHECK ", JSON.stringify({"error": "timeout", "state": main.get("game_state") if main else null}))
			get_tree().quit(3)
		return
	done = true
	var out := {"interior": main.interior, "base_roots": Array(MWModelCache.base_roots), "npcs": [], "untextured": 0}
	var untextured := {}
	for k in main.loaded:
		for n in main.loaded[k].get_node("Refs").get_children():
			if String(n.get_meta("mw_actor", "")) != "npc":
				continue
			var ap := (n as Node).find_child("MWAnimations", true, false) as AnimationPlayer
			var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
			for mi in meshes:
				var m := mi as MeshInstance3D
				if m.mesh == null:
					continue
				for si in m.mesh.get_surface_count():
					var mat = m.get_active_material(si)
					if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture == null:
						untextured[String(m.name)] = true
			var inv := []
			if main.get("interaction") != null:
				for e in main.interaction.inventory.contents(String(n.get_meta("mw_sid", "")), main.interaction.records.record("npc", String(n.get_meta("mw_base", "")).to_lower())):
					inv.append(String(e.get("id", "")))
			out.npcs.append({"base": n.get_meta("mw_base", ""), "anim": ap.current_animation if ap else "",
				"playing": ap != null and ap.is_playing(), "anims": ap.get_animation_list().size() if ap else 0,
				"meshes": meshes.size(), "inventory": inv})
	out.untextured = untextured.keys()
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://tools/soak_out/mod_check.png"))
	print("MWGODOT_MODCHECK ", JSON.stringify(out))
	get_tree().quit(0)
