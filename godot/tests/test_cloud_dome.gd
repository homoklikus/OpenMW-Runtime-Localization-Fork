extends SceneTree
## Kopuła chmur jak SkyManager (sky_clouds_01.nif): profil pierścieni, alfa wierzchołków (ModVertexAlphaVisitor::Clouds)
## i płaskie UV z modelu; obrót kopuły w kierunku burzy. Siatka syntetyczna o geometrii kopuły Morrowinda
## (pierścienie 16-kątne na wysokościach 306,7 / 288,4 / 254,3 / 200,1 / 100 j., przesunięcie −15 j.).
## godot --headless --path godot -s res://tests/test_cloud_dome.gd

const Env := preload("res://scripts/mw/mw_environment.gd")

var failures: Array[String] = []
var checks := 0

func check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures.append(m)
		printerr("FAIL: ", m)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var upm := MWCoords.UNITS_PER_METER
	var rings_mw := [[0.0, 306.7], [275.0, 288.4], [461.8, 254.3], [687.9, 200.1], [1000.0, 100.0]]
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for ri in rings_mw.size():
		var r: float = rings_mw[ri][0]
		var z: float = rings_mw[ri][1]
		var n := 1 if r == 0.0 else 16
		for k in n:
			var a := TAU * k / 16.0
			var mw := Vector3(r * sin(a), r * cos(a), z)
			verts.append(MWCoords.mw_to_godot(mw))
			uvs.append(Vector2(2.5 + 0.0025 * mw.x, -1.5 - 0.0025 * mw.y))
	for i in verts.size() - 2:
		idx.append_array([0, i + 1, i + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var model := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.position = MWCoords.mw_to_godot(Vector3(0, 0, -15))
	model.add_child(mi)
	var prof := Env.cloud_dome_profile(model)
	check(not prof.is_empty(), "profil kopuły odczytany")
	if not prof.is_empty():
		var rings: Array = prof.rings
		check(rings.size() == 5, "5 pierścieni (wierzchołek + 4) – %d" % rings.size())
		check(absf((rings[0] as Vector3).y * upm - 291.7) < 0.1 and (rings[0] as Vector3).x < 1e-4, "wierzchołek kopuły na 291,7 j. (z przesunięciem −15)")
		check(absf((rings[4] as Vector3).x * upm - 1000.0) < 0.5 and absf((rings[4] as Vector3).y * upm - 85.0) < 0.1, "najniższy pierścień r = 1000, z = 85")
		check((rings[4] as Vector3).z == 0.0 and absf((rings[3] as Vector3).z - 0.25098) < 1e-5 and (rings[2] as Vector3).z == 1.0,
			"alfa wierzchołków: 0 / 0,25098 / 1 (%s)" % str(rings.map(func(x): return x.z)))
		# UV: u = 2,5 + 0,0025·x_MW = 2,5 + 0,0025·upm·x_G; v = −1,5 − 0,0025·y_MW = −1,5 + 0,0025·upm·z_G
		var cu: Vector3 = prof.u
		var cv: Vector3 = prof.v
		check(absf(cu.x - 0.0025 * upm) < 1e-4 and absf(cu.y) < 1e-4 and absf(cu.z - 2.5) < 1e-4, "UV u liniowe (%s)" % cu)
		check(absf(cv.x) < 1e-4 and absf(cv.y - 0.0025 * upm) < 1e-4 and absf(cv.z + 1.5) < 1e-4, "UV v liniowe (%s)" % cv)
	# kierunek burzy: północ – bez obrotu, wschód (MW +X) – obrót o −90° (R_y · (0, 0, −1) = (1, 0, 0))
	check(absf(Env.cloud_yaw_for(Vector3(0, 1, 0))) < 1e-6, "kopuła bez burzy – bez obrotu")
	var yaw := Env.cloud_yaw_for(Vector3(1, 0, 0))
	var east := Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)
	check(east.is_equal_approx(Vector3(1, 0, 0)), "obrót kopuły na wschód (%s)" % east)
	model.free()
	# walec atmosfery (sky_atmosphere.nif: 16-kąt, r ≈ 1586,8 j., pierścienie na 100 i 800 j., pokrywa z wierzchołkiem
	# w środku): (promień, dolny, górny) – podstawa mieszania koloru nieba z kolorem mgły (ModVertexAlphaVisitor::Atmosphere)
	var cv := PackedVector3Array()
	cv.append(MWCoords.mw_to_godot(Vector3(0, 0, 800)))
	for z in [800.0, 100.0]:
		for k in 16:
			var a := TAU * k / 16.0
			cv.append(MWCoords.mw_to_godot(Vector3(1586.8 * sin(a), 1586.8 * cos(a), z)))
	var carr := []
	carr.resize(Mesh.ARRAY_MAX)
	carr[Mesh.ARRAY_VERTEX] = cv
	var cm := ArrayMesh.new()
	cm.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, carr)
	var cyl := Node3D.new()
	var cmi := MeshInstance3D.new()
	cmi.mesh = cm
	cyl.add_child(cmi)
	var at := Env.atmosphere_cylinder(cyl)
	check(absf(at.x * upm - 1586.8) < 0.5 and absf(at.y * upm - 100.0) < 0.1 and absf(at.z * upm - 800.0) < 0.1,
		"walec atmosfery r = 1586,8, pierścienie 100 / 800 (%s)" % str(at * upm))
	cyl.free()
	print("RESULT ", JSON.stringify({"test": "cloud_dome", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
