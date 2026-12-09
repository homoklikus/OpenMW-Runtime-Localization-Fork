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

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_update_gravity()

func _update_gravity() -> void:
	if gravity_local == Vector3.ZERO:
		gravity = Vector3.ZERO
		return
	if local_coords:                       # cząsteczki w układzie węzła (efekty pogody – układ kamery)
		gravity = gravity_local
		return
	var b := global_basis.orthonormalized() if is_inside_tree() else basis.orthonormalized()
	gravity = b * gravity_local
