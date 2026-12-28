extends MWActorBody
## MWActor – wspólna podstawa gracza, NPC i stworzeń (plan, rewizja 2.0, §2.5).
##
## Aktor ma wspólny ruch (chód, bieg, skok, latanie, grawitacja, kolizja kapsułą) i dane (rekord, sid,
## statystyki – etap 4, wygląd – etap 2). Różnice między rodzajami realizują KONTROLERY: węzeł z metodą
## control(actor, delta), który ustawia intencje aktora (move_input, want_run, want_jump, obrót).
## Gracz: mw_player_controller.gd (wejście + kamera); NPC/stworzenia: AI (mw_ai.gd).
##
## Krok fizyki i pola ruchu są w klasie natywnej MWActorBody (gdextension/src/actor_body.*, etap 12); tu – kształt kolizji,
## kontroler i dźwięk lądowania. Znaczenie pól:
## * walk_speed, run_speed, fly_speed, swim_speed, levitate_speed – m/s; jump_velocity; gravity i max_fall_speed jak w
##   Morrowindzie (Constants::GravityUnits, MaxFallSpeed); air_factor – sterowanie w powietrzu (fJumpMoveBase + …);
## * water_level (y w Godocie; -INF – brak wody), swim_height_scale (fSwimHeightScale), height, render_half_z (połowa wysokości
##   z „Bounding Box” szkieletu × wzrost rasy – NPC i gracz; 0 – z kształtu kolizji); aktor pływa, gdy punkt na wysokości
##   swim_height_scale jego wzrostu jest pod wodą;
## * ruch z animacji (movementFromAnimation): anim_move_factor – chwilowe tempo przesunięcia korzenia grupy ruchu względem
##   średniego; anim_owed – droga korzenia do przebycia (m; NAN – nieużywana, MWAi._root_travel); anim_shift – przesunięcie
##   spoza chodu (atak, trafienie, bezczynność); anim_root – animacja całego ciała zastępuje zamierzony ruch; anim_free – ruch
##   wprost z intencji mimo braku grupy ruchu;
## * move_scale – skala referencji × waga rasy; levitate, slow_fall, water_walk, inert, no_gravity – skutki magii i lotu
##   (MWMagic.apply_movement); can_fly – stworzenie z flagą Flies; aquatic – stworzenie tylko wodne;
## * ai_pitch – pochylenie ruchu aktora AI, gdy może się poruszać w osi Z (can_move_by_z);
## * terrain_height, position_adjusted, pre_adjust_mw, adjust_frame – World::adjustPosition przy pierwszej aktualizacji;
## * capsule_* – kształt kolizji (capsule_center NAN – połowa wysokości; capsule_extents zero – z promienia i wysokości);
## * intencje: move_input (x: w prawo, y: do tyłu), want_run, want_jump, want_sneak; move_flags – ForceSneak/ForceRun/…;
## * step_velocity – prędkość z ostatniego kroku fizyki (getActorVelocity).
## Sygnały: landed(wysokość upadku w j. MW), jumped.

signal controller_changed(controller: Node)

var kind := "npc"                  # player | npc | creature
var record_id := ""                # id rekordu NPC_/CREA (gracz: "player")
var sid := ""                      # stabilny id referencji w świecie ("" dla gracza)
var stats := {}                    # etap 4: atrybuty, umiejętności, zdrowie…
## CharacterController (lądowanie po skoku/upadku, tylko NPC i gracz): dźwięk „DefaultLandWater” w wodzie albo na
## niej, „DefaultLand” na podłożu – (aktor, w wodzie). Ustawia main.
static var land_sound := Callable()
## Upadek NPC i stworzeń (gracz – sygnał w main): (aktor, wysokość w j. MW). Ustawia main.
static var fell := Callable()
## MovementSolver::move: w burzy (isInStorm, na zewnątrz) prędkość × (1 + fStromWalkMult × cos kąta do kierunku wiatru):
## kierunek wiatru × fStromWalkMult (Godot); zero – bez burzy.
static var storm: Vector3:
	get:
		return MWActorBody.get_storm()
	set(v):
		MWActorBody.set_storm(v)

var controller: Node = null:
	set(c):
		controller = c
		controlled = c != null and c.has_method("control")
		controller_changed.emit(c)

## [Game] actor collision shape type: 0 – prostopadłościan w osiach świata, 1 – obracany z aktorem. Ustawia main.
static var collision_shape_type := 0

## Actor::Actor: w osiach świata tylko przy kwadratowej podstawie bez przesunięcia modelu.
func _update_rotating() -> void:
	var e := capsule_extents if capsule_extents != Vector3.ZERO else Vector3.ONE
	var c := capsule_center if not is_nan(capsule_center.x) else Vector3.ZERO
	var ratio := e.x / e.z if e.z != 0.0 else 0.0
	rotating_box = collision_shape_type == 1 or absf(c.x) > 0.0001 or absf(c.z) > 0.0001 or ratio < 1.0 / 1.1 or ratio > 1.1

func _ready() -> void:
	_update_rotating()
	if not collide:
		return
	landed.connect(_fell)
	var col := CollisionShape3D.new()
	col.name = "Capsule"
	# prostopadłościan jak w OpenMW (btBoxShape z połówek wymiarów aktora): płaski spód stoi pewnie na krawędziach
	# stopni i trapów; walec w fizyce Godota zaczepiał krawędzią dolnej podstawy o brzeg podłogi (zerowy ruch
	# u szczytu schodów statku więziennego), kapsuła zsuwała się z krawędzi
	var box := BoxShape3D.new()
	# Jolt zaokrągla krawędzie o margines (domyślnie ok. 2,5 j.: róg o jednostkę krótszy) – jak w Bullecie 0,04 j.
	box.margin = 0.04 / MWCoords.UNITS_PER_METER
	var h := maxf(capsule_height, capsule_radius * 2.0)
	box.size = Vector3(capsule_radius * 2.0, h, capsule_radius * 2.0)
	if capsule_extents != Vector3.ZERO:
		box.size = capsule_extents * 2.0
		h = box.size.y
	col.shape = box
	col.position = capsule_center if not is_nan(capsule_center.x) else Vector3(0, h * 0.5, 0)
	add_child(col)
	# World::isUnderwater / MovementSolver: poziom pływania z połówek wymiarów fizycznych aktora (halfExtents.z × 2),
	# nie ze stałego wzrostu – płytko pływająca ryba (kapsuła ~0,4 m) bez tego „nie pływała” i wychodziła z wody;
	# NPC i gracz – wymiary renderowania (Bounding Box szkieletu × wzrost rasy)
	height = render_half_z * 2.0 if render_half_z > 0.0 else h

## Kształt kolizji z „Bounding Box” (Actor: mOriginalHalfExtents, mMeshTranslation) – także po zbudowaniu
## (gracz: model z kreatora). Półwymiary i środek w metrach w osiach Godota.
func set_collision_box(half: Vector3, center: Vector3) -> void:
	capsule_extents = half
	capsule_center = center
	capsule_height = half.y * 2.0
	capsule_radius = maxf(half.x, half.z)
	_update_rotating()
	var col := get_node_or_null("Capsule") as CollisionShape3D
	if col != null and col.shape is BoxShape3D:
		(col.shape as BoxShape3D).size = half * 2.0
		col.position = center
	if render_half_z <= 0.0:
		height = half.y * 2.0

## Przed krokiem fizyki (MWActorBody, tylko z kontrolerem).
func _control(delta: float) -> void:
	controller.control(self, delta)

func _fell(height_mw: float) -> void:
	if fell.is_valid() and height_mw > 0.0 and has_meta("mw_actor"):
		fell.call(self, height_mw)

func _landing_sound(in_water: bool) -> void:
	if land_sound.is_valid():
		land_sound.call(self, in_water)
