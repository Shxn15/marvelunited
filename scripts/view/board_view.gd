class_name BoardView
extends Node3D
## Baut das 3D-Spielbrett (Orte im Ring, Pucks, Kamera, Licht) und synchronisiert es
## mit dem GameController. Enthaelt keine Spielregeln.
##
## Kamera-Steuerung:
##   Linke Maustaste halten + ziehen  -> Brett drehen (waagerecht) / Neigung (senkrecht)
##   Mausrad                          -> Zoom; beim Ranzoomen wandert der Fokus
##                                       zum aktuell gespielten Helden.

signal location_clicked(index: int)
signal location_hovered(index: int)
signal location_unhovered(index: int)

const PUCK_SCENE := preload("res://scenes/puck.tscn")
const RING_RADIUS := 5.6

# Kamera-Grenzen
const DIST_MIN := 5.0
const DIST_MAX := 24.0
const DIST_DEFAULT := 21.0
const PITCH_MIN := 30.0
const PITCH_MAX := 85.0
const DRAG_THRESHOLD := 6.0  # Pixel, ab denen ein Klick als Ziehen zaehlt
const ROTATE_SPEED := 0.008
const PITCH_SPEED := 0.25

## Bildschirmbereich, den die HUD verdeckt (in Pixeln) - das Brett wird im freien
## Bereich zentriert. Wird von main.gd aus der HUD gesetzt.
var screen_margin_left := 0.0
var screen_margin_right := 440.0
var screen_margin_top := 110.0
var screen_margin_bottom := 190.0

var game: GameController
var location_views: Array = []
var hero_pucks: Array = []
var villain_puck: Puck
var camera: Camera3D

var _initialized := false
var _yaw := 0.0
var _pitch := 60.0
var _distance := DIST_DEFAULT
var _target_distance := DIST_DEFAULT
var _focus := Vector3.ZERO
var _pressing := false
var _dragged := false
var _press_pos := Vector2.ZERO
var _last_yaw := INF


func setup(p_game: GameController) -> void:
	game = p_game
	_build_environment()
	var n := game.locations.size()
	for i in n:
		var lv := LocationView.new()
		add_child(lv)
		lv.position = location_position(i)
		lv.build(game.locations[i])
		lv.clicked.connect(_on_location_clicked)
		lv.hovered.connect(func(idx): location_hovered.emit(idx))
		lv.unhovered.connect(func(idx): location_unhovered.emit(idx))
		location_views.append(lv)
	for h in game.heroes:
		var p: Puck = PUCK_SCENE.instantiate()
		add_child(p)
		p.configure(h.name, h.color, h.model, h.texture)
		hero_pucks.append(p)
	villain_puck = PUCK_SCENE.instantiate()
	add_child(villain_puck)
	villain_puck.configure(game.villain.name, game.villain.color, game.villain.model, game.villain.texture)


## Position eines Ortes: Index steigt im Uhrzeigersinn (von oben gesehen).
func location_position(i: int) -> Vector3:
	var a := TAU * float(i) / float(game.locations.size())
	return Vector3(sin(a) * RING_RADIUS, 0, -cos(a) * RING_RADIUS)


func _build_environment() -> void:
	camera = Camera3D.new()
	camera.fov = 42
	camera.current = true
	add_child(camera)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#141a26")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#8090b0")
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)

	# Tisch
	var table := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = RING_RADIUS + 3.2
	cyl.bottom_radius = RING_RADIUS + 3.2
	cyl.height = 0.1
	cyl.radial_segments = 64
	table.mesh = cyl
	table.position.y = -0.2
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color("#222a3a")
	table.material_override = tm
	add_child(table)

	# Pfeil-Hinweis fuer Uhrzeigersinn in der Mitte
	var hint := Label3D.new()
	hint.text = "Schurke bewegt sich\nim Uhrzeigersinn  >"
	hint.font_size = 40
	hint.pixel_size = 0.006
	hint.rotation_degrees = Vector3(-90, 0, 0)
	hint.modulate = Color(1, 1, 1, 0.35)
	hint.name = "Hint"
	add_child(hint)


# ------------------------------------------------------------------ Kamera

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_pressing = true
					_dragged = false
					_press_pos = mb.position
				else:
					_pressing = false
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					_target_distance = clampf(_target_distance * 0.88, DIST_MIN, DIST_MAX)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_target_distance = clampf(_target_distance / 0.88, DIST_MIN, DIST_MAX)
	elif event is InputEventMouseMotion and _pressing:
		var mm := event as InputEventMouseMotion
		if not _dragged and mm.position.distance_to(_press_pos) > DRAG_THRESHOLD:
			_dragged = true
		if _dragged:
			_yaw -= mm.relative.x * ROTATE_SPEED
			_pitch = clampf(_pitch + mm.relative.y * PITCH_SPEED, PITCH_MIN, PITCH_MAX)


## Zoom-Anteil: 0 = ganz rausgezoomt (ganzes Brett), 1 = ganz nah am Helden.
func zoom_amount() -> float:
	return clampf(inverse_lerp(DIST_DEFAULT, DIST_MIN, _distance), 0.0, 1.0)


func _process(delta: float) -> void:
	if camera == null or game == null:
		return
	_distance = lerpf(_distance, _target_distance, minf(1.0, delta * 10.0))
	# Fokuspunkt: Brettmitte -> aktiver Held, je weiter man reinzoomt
	var hero_pos := Vector3.ZERO
	var h := game.active_hero()
	if h != null and h.index < hero_pucks.size():
		hero_pos = hero_pucks[h.index].position
	var t := zoom_amount()
	var wanted_focus := Vector3.ZERO.lerp(hero_pos, smoothstep(0.0, 1.0, t))
	_focus = _focus.lerp(wanted_focus, minf(1.0, delta * 8.0))

	var pitch_rad := deg_to_rad(_pitch)
	var offset := Vector3(sin(_yaw) * cos(pitch_rad), sin(pitch_rad), cos(_yaw) * cos(pitch_rad)) * _distance
	camera.position = _focus + offset
	camera.look_at(_focus, Vector3.UP)
	_apply_screen_offset()

	# Orte drehen sich mit, damit Texte immer lesbar zur Kamera zeigen
	if not is_equal_approx(_yaw, _last_yaw):
		_last_yaw = _yaw
		for lv in location_views:
			lv.rotation.y = _yaw
		get_node("Hint").rotation = Vector3(deg_to_rad(-90), 0, 0)
		get_node("Hint").rotate_y(_yaw)
		_place_pucks(false)


## Verschiebt das Bild so, dass das Brett im nicht von der HUD verdeckten Bereich liegt.
func _apply_screen_offset() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.y <= 0:
		return
	var free_center := Vector2(
		(screen_margin_left + vp.x - screen_margin_right) * 0.5,
		(screen_margin_top + vp.y - screen_margin_bottom) * 0.5)
	var shift_px := vp * 0.5 - free_center  # >0: Inhalt muss nach links/oben
	# Welt-Einheiten pro Pixel in Fokus-Entfernung
	var units_per_px := 2.0 * _distance * tan(deg_to_rad(camera.fov) * 0.5) / vp.y
	camera.h_offset = shift_px.x * units_per_px
	camera.v_offset = -shift_px.y * units_per_px


func _on_location_clicked(idx: int) -> void:
	if _dragged:
		return
	location_clicked.emit(idx)


# ------------------------------------------------------------------ Synchronisieren

func sync(animate := true) -> void:
	if game == null:
		return
	for i in location_views.size():
		location_views[i].refresh(game.locations[i])
	var move_targets: Array = []
	for a in game.get_actions():
		if a["kind"] == "move":
			move_targets.append(int(a["to"]))
	if game.pending.get("kind", "") == "location":
		for o in game.pending["options"]:
			move_targets.append(int(o["value"]))
	for i in location_views.size():
		location_views[i].set_highlight(move_targets.has(i))
	_place_pucks(animate and _initialized)
	for h in game.heroes:
		var p: Puck = hero_pucks[h.index]
		p.set_ko(h.ko)
		p.set_active(not game.game_over and h == game.active_hero())
	_initialized = true


func _place_pucks(anim: bool) -> void:
	var rot := Basis(Vector3.UP, _yaw)
	var per_loc := {}
	for h in game.heroes:
		var list: Array = per_loc.get(h.location, [])
		list.append(h)
		per_loc[h.location] = list
	for h in game.heroes:
		var list: Array = per_loc[h.location]
		var slot := list.find(h)
		var offset := rot * Vector3(-1.35 + slot * 0.9, 0, 0.05)
		hero_pucks[h.index].move_to(location_position(h.location) + offset, anim)
	villain_puck.move_to(location_position(game.villain.location) + rot * Vector3(1.35, 0, 0.05), anim)
	for p in hero_pucks + [villain_puck]:
		p.face_yaw(_yaw)
