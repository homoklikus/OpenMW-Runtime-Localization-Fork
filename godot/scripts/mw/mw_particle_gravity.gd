class_name MWParticleGravity
extends CPUParticles3D
## Siła modyfikatorów NiGravity w układzie świata, jak GravityAffector::beginOperate (OpenMW 0.51):
## kierunek wiatru jest zapisany w układzie węzła systemu cząsteczek i co klatkę obracany do świata
## (program->rotateLocalToWorld). CPUParticles3D z local_coords = false stosuje `gravity` w układzie świata,
## więc przyspieszenie przechowywane jest w układzie tego węzła i przeliczane przy każdej zmianie jego
## globalnego położenia (obrót obiektu, efekt pogody obracany w kierunku burzy).

@export var gravity_local := Vector3.ZERO

func _ready() -> void:
	set_notify_transform(true)
	_update_gravity()
	if has_meta("mw_ops") and not Engine.is_editor_hint():
		add_child(preload("res://scripts/mw/mw_particle_sim.gd").new(), false, Node.INTERNAL_MODE_BACK)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_update_gravity()

## Układ lokalny (MWControllers._setup_local): punkt i kierunek emisji z bieżącego położenia emitera względem węzła
## systemu – emiter animowany (krąży wokół postaci), cząsteczki już wypuszczone zostają w układzie systemu.
var _em: Node3D = null

func _process(_dt: float) -> void:
	if local_coords and has_meta("mw_local_emitter"):
		_update_local()

func _update_local() -> void:
	if _em == null or not is_instance_valid(_em):
		_em = get_parent().get_node_or_null(get_meta("mw_local_emitter")) as Node3D if get_parent() != null else null
		if _em == null:
			return
	var rel := global_transform.affine_inverse() * _em.global_transform
	var b := rel.basis.orthonormalized()
	var pts: PackedVector3Array = get_meta("mw_local_points", PackedVector3Array([Vector3.ZERO]))
	emission_points = Transform3D(b, rel.origin) * pts
	if has_meta("mw_local_normals"):          # kierunki pierścienia/stożka (MWControllers.shoot_set)
		emission_normals = Transform3D(b, Vector3.ZERO) * (get_meta("mw_local_normals") as PackedVector3Array)
		return
	var d0: Vector3 = get_meta("mw_local_dir", Vector3.UP)
	if d0 != Vector3.ZERO:
		direction = (b * d0).normalized()

func _update_gravity() -> void:
	if gravity_local == Vector3.ZERO:
		gravity = Vector3.ZERO
		return
	if local_coords:                       # cząsteczki w układzie węzła (efekty pogody – układ kamery)
		gravity = gravity_local
		return
	var b := global_basis.orthonormalized() if is_inside_tree() else basis.orthonormalized()
	gravity = b * gravity_local
