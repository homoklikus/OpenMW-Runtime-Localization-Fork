extends Node3D
## RotateCallback pocisku czaru (projectilemanager.cpp): obrót wokół osi (0, −1, 0) MW – osi lotu, z +Y MW na
## −Z Godota: oś (0, 0, 1) Godota – o czas symulacji × 2π.

var speed := TAU

func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	basis = Basis(Vector3(0, 0, 1), fposmod(t * speed, TAU))
