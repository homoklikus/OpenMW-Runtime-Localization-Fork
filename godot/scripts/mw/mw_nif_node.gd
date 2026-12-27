extends Node
## (bez class_name – ładowany przez preload: pamięć klas globalnych projektu nie wymaga ponownego importu)
## Węzły NIF liczone co klatkę względem kamery lub innego węzła (rzadkie, głównie modele z modów):
##  - NiLODNode (extras mw_lod_levels [[od, do] m], mw_lod_center): widoczne ostatnie dziecko, którego zakres zawiera
##    odległość kamery od środka LOD (OpenMW 0.52, RemoveLodOverlapVisitor – zakresy nie nakładają się);
##  - NiLookAtController (0.52, nifosg LookAtController): obrót węzła osią x (y, z – znaczniki) ku celowi, góra – pion
##    świata; bez znacznika odwrócenia oś jest skierowana od celu.
##  - NiRollController (RollController): obrót wokół osi z węzła z prędkością z kluczy (rad na 1/60 s).
## Węzeł dołączony pod sterowanym węzłem przez MWControllers.apply – zapisuje się ze sceną modelu.

@export var kind := ""                       # "lod" | "lookat" | "roll"
@export var levels: Array = []
@export var center := Vector3.ZERO
@export var target := NodePath()
@export var flags := 0
@export var roll := {}
var _time := 0.0

func _ready() -> void:
	process_priority = 50                    # po animacjach modelu
	_process(0.0)

func _process(dt: float) -> void:
	var n := get_parent() as Node3D
	if n == null or not n.is_inside_tree():
		return
	if kind == "lod":
		MWNative.update_lod(n, levels, center, get_viewport().get_camera_3d())
	elif kind == "roll":
		_time += dt
		var v: float = MWControllers._sample(roll.keys, MWControllers.controller_time(roll, _time), 0.0)
		n.rotate_object_local(Vector3.UP, v * dt * 60.0)
	elif kind == "lookat":
		var t := n.get_node_or_null(target) as Node3D
		if t != null:
			var b = look_basis(t.global_position - n.global_position, flags)
			if b != null:
				var p := n.get_parent_node_3d()
				var rot: Basis = b
				if p != null:
					rot = p.global_basis.orthonormalized().inverse() * rot
				n.basis = rot * Basis.from_scale(n.basis.get_scale())

## Obrót w świecie (osie Godota) dla kierunku do celu; null – kierunek pionowy albo zerowy.
static func look_basis(dir: Vector3, fl: int) -> Variant:
	if dir.length() < 1e-6:
		return null
	var fwd := dir.normalized()
	if not (fl & 1):
		fwd = -fwd
	var left := Vector3.UP.cross(fwd)
	if left.length() < 1e-6:
		return null
	left = left.normalized()
	var up := fwd.cross(left)
	var x := fwd
	var y := left
	var z := up
	if fl & 4:
		x = left
		y = up
		z = fwd
	elif fl & 2:
		x = fwd.cross(up)
		y = fwd
		z = up
	# osie modelu MW (x, y, z) → Godot (x, z, −y)
	return Basis(x, z, -y)
