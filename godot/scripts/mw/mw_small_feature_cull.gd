class_name MWSmallFeatureCull
## [Camera] small feature culling (osg::CullStack::isCulled, CullSettings::SMALL_FEATURE_CULLING): obiekt,
## którego sfera otaczająca ma na ekranie promień mniejszy niż „small feature culling pixel size” pikseli,
## nie jest rysowany. OSG: pixelSize = r / (środek · pixelSizeVector) ≈ r · (H/2) / (głębokość · tan(fovy/2)),
## więc obiekt o promieniu r znika dalej niż D = r · (H/2) / (P · tan(fovy/2)) (głębokość wzdłuż osi widoku).
## Godot mierzy odległość euklidesową (visibility_range_end), dlatego granica jest liczona dla najdalszego rogu
## ekranu (D / cos kąta rogu) – port nigdy nie ukrywa obiektu, który OpenMW jeszcze rysuje.
## Dotyczy siatek statycznych odniesień komórek (bez aktorów, siatek ze szkieletem i cząsteczek); sfera jak
## osg::BoundingSphere(BoundingBox) – połowa przekątnej prostopadłościanu w skali świata.

const META := "mw_sfc_r"

## Mnożnik promienia → odległość końca widoczności; 0 – bez odrzucania.
static func factor(enabled: bool, pixel_size: float, viewport_h: float, viewport_w: float, fov_y_deg: float) -> float:
	if not enabled or pixel_size <= 0.0 or viewport_h <= 0.0:
		return 0.0
	var ty := tan(deg_to_rad(clampf(fov_y_deg, 1.0, 179.0)) * 0.5)
	var tx := ty * (viewport_w / viewport_h)
	var cos_corner := 1.0 / sqrt(1.0 + tx * tx + ty * ty)      # kąt między osią widoku a rogiem ekranu
	return (viewport_h * 0.5) / (pixel_size * ty) / cos_corner

## Promień sfery otaczającej siatki (skala świata, niezależny od obrotu).
static func radius(mi: GeometryInstance3D) -> float:
	var s := mi.global_transform.basis.get_scale()
	return (mi.get_aabb().size * s.abs()).length() * 0.5

## Oznacza siatki statyczne poddrzewa (zapamiętuje promień) i ustawia ich zasięg widoczności.
static func tag(root: Node, f: float) -> int:
	if root == null:
		return 0
	var n := 0
	for c in root.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null or mi.skin != null or not mi.is_inside_tree() or mi.has_meta(META):
			continue
		if mi.visibility_range_end > 0.0 or _in_actor(mi):
			continue                                   # własny zasięg (roślinność, LOD) albo aktor
		mi.set_meta(META, radius(mi))
		apply_one(mi, f)
		n += 1
	return n

static func apply_one(mi: GeometryInstance3D, f: float) -> void:
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	mi.visibility_range_end_margin = 0.0
	mi.visibility_range_end = float(mi.get_meta(META, 0.0)) * f if f > 0.0 else 0.0

## Nowy mnożnik (zmiana rozdzielczości, pola widzenia albo ustawień) dla już oznaczonych siatek.
static func apply_all(root: Node, f: float) -> void:
	if root == null:
		return
	for c in root.find_children("*", "MeshInstance3D", true, false):
		if c.has_meta(META):
			apply_one(c as GeometryInstance3D, f)

static func _in_actor(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p.has_meta("mw_actor"):
			return true
		p = p.get_parent()
	return false
