extends RefCounted
## Obejście błędu Godota 4.8 przy rysowaniu w osobnym wątku (uszkodzona sterta, „corrupted size vs. prev_size” po podróży).
##
## SceneShaderForwardClustered trzyma dane shaderów na liście SelfList. Shader BaseMaterial3D powstaje w wątku głównym
## (shader_create_from_code – pod singleton_mutex), a zwalnia go wątek rysowania i ~ShaderData usuwa element listy bez tej
## blokady – jednoczesne dopisanie i usunięcie psuje listę (docs/GODOT-LISTA-SHADEROW-WATEK.md). Port tworzył i zwalniał shadery bez
## przerwy: BaseMaterial3D ze scen modeli dostaje shader, po zamianie na MWLit materiał znika, a z nim shader.
##
## Rozwiązanie: dla każdego układu właściwości, od których zależy shader (flagi i wyliczenia), zostaje jeden pusty materiał
## tego samego rodzaju – Godot współdzieli shader między materiałami o tym samym kluczu, więc nie jest już zwalniany.

static var _pins := {}                      # klucz → BaseMaterial3D
static var _props := PackedStringArray()

static var enabled := not "--shader-pin=0" in OS.get_cmdline_user_args()      # 0 – tylko porównanie pamięci (tools/leak_check.gd)

static func pin(m: BaseMaterial3D) -> void:
	if not enabled:
		return
	if _props.is_empty():
		for p in ClassDB.class_get_property_list("BaseMaterial3D", true):
			if int(p.type) in [TYPE_BOOL, TYPE_INT] and int(p.usage) & PROPERTY_USAGE_STORAGE:
				_props.append(String(p.name))
	var key := [m.get_class()]
	for p in _props:
		key.append(m.get(p))
	if _pins.has(key):
		return
	var c: BaseMaterial3D = ClassDB.instantiate(m.get_class())
	for i in _props.size():
		c.set(_props[i], key[i + 1])
	c.get_rid()                      # shader od razu (zwykle dopiero na końcu klatki – po zwolnieniu oryginału)
	_pins[key] = c

static func count() -> int:
	return _pins.size()
