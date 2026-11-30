extends SceneTree
## Porównanie nokautu z OpenMW – logika w tools/knock_compare_node.gd (także scena tools/knock_compare.tscn).
## godot --headless --path godot -s res://tools/knock_compare.gd -- --data=DANE --pos=x,y,z --request=knock_request.json
##     --out=wynik.json --scripts=0

func _init() -> void:
	root.add_child.call_deferred(load("res://tools/knock_compare_node.gd").new())
