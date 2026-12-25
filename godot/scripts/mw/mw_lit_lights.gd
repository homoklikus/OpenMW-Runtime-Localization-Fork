extends Node
## Dane oświetlenia dla materiałów MWLit (shaders/mw_lighting.gdshaderinc), co klatkę:
## - słońce i otoczenie z MWEnvironment (kolory gamma jak w rekordach pogody / komórki),
## - światła punktowe (grupa „mw_point_lights”, MWCellBuilder.configure_light): najbliższe kamerze, do MAX_LIGHTS,
##   z wygaszaniem [Shaders] maximum light distance / light fade start (LightManager), zanikaniem aktora (AI)
##   i jasnością kontrolera migotania/pulsowania (MWCellBuilder.update_light_controller, co klatkę).
## Tekstura mw_lights: wiersz na światło, 3 teksele: (położenie m, promień j. MW), (diffuse gamma, stałe),
## (liniowe, kwadratowe, 0, 0).

const MAX_LIGHTS := 64
const GROUP := "mw_point_lights"

var envr = null                      # MWEnvironment
var img: Image
var tex: ImageTexture
var count := 0

func _ready() -> void:
	img = Image.create(3, MAX_LIGHTS, false, Image.FORMAT_RGBAF)
	tex = ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_set("mw_lights", tex)
	process_priority = 1000            # po ruchu kamery i świateł
	# także w pauzie (OpenMW rysuje i przelicza światła dalej): komunikat albo okno otwarte zaraz po zmianie komórki
	# zostawiało słońce, otoczenie i światła poprzedniej komórki aż do zamknięcia okna
	process_mode = Node.PROCESS_MODE_ALWAYS

## Czas symulacji (LightController: FrameStamp::getSimulationTime – stoi w pauzie).
var sim_time := 0.0

func _process(dt: float) -> void:
	if not get_tree().paused:
		sim_time += dt
	for l in get_tree().get_nodes_in_group(MWCellBuilder.CONTROLLED_LIGHTS):
		MWCellBuilder.update_light_controller(l as Light3D, sim_time)
	update_sun()
	update_lights()

func update_sun() -> void:
	if envr == null or envr.get("sun") == null:
		return
	var sun: DirectionalLight3D = envr.sun
	var d: Vector3 = sun.global_transform.basis.z.normalized()
	var on := 1.0 if sun.is_visible_in_tree() and sun.light_energy > 0.0 else 0.0
	RenderingServer.global_shader_parameter_set("mw_sun_dir", Vector4(d.x, d.y, d.z, on))
	var sc: Color = sun.light_color * sun.light_energy if sun.is_visible_in_tree() else Color(0, 0, 0)
	RenderingServer.global_shader_parameter_set("mw_sun_diffuse", Vector4(sc.r, sc.g, sc.b, 1.0))
	var amb: Color = envr.env.ambient_light_color * envr.env.ambient_light_energy
	RenderingServer.global_shader_parameter_set("mw_ambient", Vector4(amb.r, amb.g, amb.b, 1.0))

## Wygaszanie światła z odległością od kamery (LightManager: maximum light distance, light fade start).
static func distance_fade(dist_units: float, max_dist: float, fade_start: float) -> float:
	if max_dist <= 0.0:
		return 1.0
	var start := max_dist * fade_start
	if dist_units <= start:
		return 1.0
	return clampf(1.0 - (dist_units - start) / maxf(max_dist - start, 0.001), 0.0, 1.0)

func update_lights() -> void:
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	var cpos := cam.global_position if cam != null else Vector3.ZERO
	var max_d: float = MWCellBuilder.light_fade_end
	var fs: float = MWCellBuilder.light_fade_start
	var cand := []
	for n in get_tree().get_nodes_in_group(GROUP):
		var l := n as OmniLight3D
		if l == null or not l.is_visible_in_tree():
			continue
		var dist := l.global_position.distance_to(cpos) * MWCoords.UNITS_PER_METER
		var f := distance_fade(dist, max_d, fs)
		if f <= 0.0:
			continue
		cand.append([dist, l, f])
	cand.sort_custom(func(x, y): return x[0] < y[0])
	count = mini(cand.size(), MAX_LIGHTS)
	for i in count:
		var l: OmniLight3D = cand[i][1]
		# LightController: mDiffuseColor (zwykłe) albo × mBrightness × actorFade (migoczące, pulsujące)
		var k: float = float(cand[i][2]) * MWCellBuilder.light_mult(l)
		var c: Color = l.get_meta("mw_color", l.light_color)
		var att: Vector3 = l.get_meta("mw_attenuation", Vector3(0.0, 0.0, 0.0))
		var p := l.global_position
		img.set_pixel(0, i, Color(p.x, p.y, p.z, float(l.get_meta("mw_radius_lit", 16.0))))
		img.set_pixel(1, i, Color(c.r * k, c.g * k, c.b * k, att.x))
		img.set_pixel(2, i, Color(att.y, att.z, 0.0, 0.0))
	# kopia: przy rysowaniu w osobnym wątku serwer czyta obraz później, a img zmienia się już w następnej klatce
	tex.update(img.duplicate())
	RenderingServer.global_shader_parameter_set("mw_light_count", count)
