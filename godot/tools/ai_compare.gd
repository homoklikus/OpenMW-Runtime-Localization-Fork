extends SceneTree
## Porównanie zachowań AI z OpenMW – logika w tools/ai_compare_node.gd (także scena tools/ai_compare.tscn).
## godot --headless --path godot -s res://tools/ai_compare.gd -- --data=DANE --pos=x,y,z --request=ai_request.json
##     --out=wynik.json --scripts=0

func _init() -> void:
	root.add_child.call_deferred(load("res://tools/ai_compare_node.gd").new())
