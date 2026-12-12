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
const RING_RADIUS := 6.7

# Kamera-Grenzen
const DIST_MIN := 4.65
const DIST_MAX := 24.0
const DIST_DEFAULT := 21.0
const PITCH_MIN := 15.0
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
var _pitch := 42.0
var _distance := DIST_DEFAULT
var _target_distance := DIST_DEFAULT
var _focus := Vector3.ZERO
var _pressing := false
var _dragged := false
var _press_pos := Vector2.ZERO
var _last_yaw := INF
var _core: Node3D
var _meter: Label3D
var _segments: Array[StandardMaterial3D] = []
var _inspect := -1
var _arrows: Array[MeshInstance3D] = []
var _figure_yaw := 0.0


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
		lv.hovered.connect(_on_location_hovered)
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
	var a := TAU * (float(i) + 0.5) / float(game.locations.size())
	return Vector3(sin(a) * RING_RADIUS, 0, -cos(a) * RING_RADIUS)


func _build_environment() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	add_child(camera)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#081220")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#dce8ff")
	e.ambient_light_energy = 0.54
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("#a3b8dc")
	sky.sky_horizon_color = Color("#b2c5e1")
	sky.ground_horizon_color = Color("#546784")
	sky.ground_bottom_color = Color("#3d466c")
	e.sky.sky_material = sky
	env.environment = e
	add_child(env)
	_light(Vector3(-48, -32, 0), Color("#fff3e4"), 1.03, true)
	_light(Vector3(-24, 144, 0), Color("#a5eaff"), 1.25, false)

	var table := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(144,144)
	table.mesh = plane
	table.position.y = -0.26
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/view/playmat.gdshader")
	mat.set_shader_parameter("radius", RING_RADIUS)
	table.material_override = mat
	add_child(table)
	for i in game.locations.size():
		var a := TAU * float(i) / game.locations.size()
		var pos := Vector3(sin(a)*RING_RADIUS,-0.23,-cos(a)*RING_RADIUS)
		var arrow := BoardMesh.decal(self, Vector2(0.66,0.52), pos, preload("res://assets/textures/direction.svg"))
		arrow.rotation.y = -a
		_arrows.append(arrow)
	_build_core()


func _light(angles: Vector3, color: Color, energy: float, shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = shadows
	add_child(light)


func _build_core() -> void:
	_core = Node3D.new()
	add_child(_core)
	BoardMesh.contact(_core, Vector2(5.4,5.4), Vector3(0,-0.25,0), 2.7, 0.45, 0.8)
	BoardMesh.disc(_core, 2.68, 0.15, -0.18, Color("#060f19"))
	BoardMesh.disc(_core, 2.60, 0.07, -0.08, Color("#4c677f"))
	BoardMesh.disc(_core, 2.55, 0.06, -0.03, Color("#142739"))
	BoardMesh.disc(_core, 2.12, 0.06, 0.0, Color("#435269"))
	BoardMesh.disc(_core, 2.09, 0.05, 0.04, Color("#101926"))
	BoardMesh.decal(_core, Vector2(2.1,2.1), Vector3(0,0.08,-0.58), preload("res://assets/textures/ultron.svg"))
	BoardMesh.label(_core, game.villain.name.to_upper(), Vector3(0,0.09,0.64), 0.68, 2.9, Color("#f3f5ff"))
	_meter = BoardMesh.label(_core, "UPLOAD  00 / 14", Vector3(0,0.09,1.22), 0.40, 2.6, Color("#ff7371"))
	var steps := game.villain.plot_max
	for i in steps:
		var a := TAU * (float(i) + 0.5) / steps
		var point := Vector3(2.33*sin(a),0.03,-2.33*cos(a))
		var segment := BoardMesh.plate(_core, Vector3(13.45/steps,0.04,0.22), point, 0.05, Color.WHITE)
		segment.rotation.y = -a
		_segments.append(segment.get_surface_override_material(0))


func _refresh_core() -> void:
	var v := game.villain
	_meter.text = "%s   %02d / %02d" % [v.plot_name.to_upper(), v.plot_value, v.plot_max] if v.plot_max > 0 else ""
	for i in _segments.size():
		_segments[i].albedo_color = Color("#ff483c") if i < v.plot_value else Color("#38526b")


func reset_camera() -> void:
	_target_distance = DIST_DEFAULT
	_yaw = 0.0
	_pitch = 42.0
	_show_location(-1)
	_figure_yaw = 0.0
	_last_yaw = INF


func inspect_location(idx: int) -> void:
	if idx == _inspect:
		reset_camera()
	elif idx >= 0 and idx < location_views.size():
		_show_location(idx)
		_target_distance = 7.4
		_pitch = 26.0


func _show_location(idx: int) -> void:
	_inspect = idx
	location_unhovered.emit(-1)
	_core.visible = idx < 0
	for arrow in _arrows:
		arrow.visible = idx < 0
	for lv in location_views:
		lv.visible = idx < 0 or lv.index == idx
	for hero in game.heroes:
		hero_pucks[hero.index].visible = idx < 0 or hero.location == idx
	villain_puck.visible = idx < 0 or game.villain.location == idx


func _on_location_hovered(idx: int) -> void:
	if _inspect < 0 and not _pressing:
		location_hovered.emit(idx)


# ------------------------------------------------------------------ Kamera

func _input(event: InputEvent) -> void:
	# Loslassen über der Kartenhand beendet den Drehvorgang ebenfalls.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_pressing = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		reset_camera()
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
			MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					if _inspect >= 0:
						reset_camera()
						return
					for lv in location_views:
						if lv.hovered_now:
							inspect_location(lv.index)
							break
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
			location_unhovered.emit(-1)
		if _dragged:
			if mm.alt_pressed:
				_figure_yaw += mm.relative.x * ROTATE_SPEED
				_last_yaw = INF
			else:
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
	if _inspect >= 0:
		hero_pos = location_position(_inspect)
		hero_pos += Basis(Vector3.UP,_yaw) * Vector3(0,0,-0.74) * smoothstep(0.82,1.0,zoom_amount())
		if _target_distance >= DIST_DEFAULT:
			reset_camera()
	var t := zoom_amount()
	# Beim Heranzoomen auch die Köpfe im Bild halten.
	hero_pos.y += 0.96 * smoothstep(0.45, 1.0, t)
	var wanted_focus := Vector3.ZERO.lerp(hero_pos, smoothstep(0.0, 0.78, t))
	_focus = _focus.lerp(wanted_focus, minf(1.0, delta * 8.0))

	var pitch_rad := deg_to_rad(_pitch)
	var offset := Vector3(sin(_yaw) * cos(pitch_rad), sin(pitch_rad), cos(_yaw) * cos(pitch_rad)) * 32.0
	camera.position = _focus + offset
	camera.look_at(_focus, Vector3.UP)
	_apply_screen_offset()

	# Orte drehen sich mit, damit Texte immer lesbar zur Kamera zeigen
	if not is_equal_approx(_yaw, _last_yaw):
		_last_yaw = _yaw
		for lv in location_views:
			lv.rotation.y = _yaw
		_core.rotation.y = _yaw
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
	# Den sichtbaren Ring für beliebige Seitenverhältnisse einpassen.
	var free := vp - Vector2(screen_margin_right + screen_margin_left, screen_margin_top + screen_margin_bottom)
	var depth := 0.0
	var width := 0.0
	for lv in location_views:
		var at: Vector3 = lv.position.rotated(Vector3.UP, -_yaw)
		depth = maxf(depth, absf(at.z)*2.0)
		width = maxf(width, absf(at.x)*2.0)
	var unit_x := (width + LocationView.SIZE.x + 0.88) / maxf(1,free.x)
	var unit_y := ((depth + LocationView.SIZE.z)*sin(deg_to_rad(_pitch)) + 1.15) / maxf(1,free.y)
	var units_per_px := maxf(unit_x,unit_y) * _distance / DIST_DEFAULT
	camera.size = units_per_px * vp.y
	camera.h_offset = shift_px.x * units_per_px
	camera.v_offset = -shift_px.y * units_per_px + 0.14 * (1.0 - zoom_amount())


func _on_location_clicked(idx: int) -> void:
	if _dragged:
		return
	location_clicked.emit(idx)


# ------------------------------------------------------------------ Synchronisieren

func sync(animate := true) -> void:
	if game == null:
		return
	if _inspect >= 0:
		reset_camera()
	for i in location_views.size():
		location_views[i].refresh(game.locations[i])
	_refresh_core()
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
	var figures := hero_pucks + [villain_puck]
	var actors := game.heroes + [game.villain]
	for i in location_views.size():
		var group := []
		for j in actors.size():
			if actors[j].location == i:
				group.append(figures[j])
		for j in group.size():
			var p: Puck = group[j]
			var spacing := minf(1.64, 4.65 / group.size())
			var offset := rot * Vector3((j - (group.size()-1)*0.5)*spacing, 0.018, -0.74)
			p.scale = Vector3.ONE * (spacing / 1.64)
			p.move_to(location_position(i) + offset, anim)
			p.face_yaw(_yaw + _figure_yaw)
