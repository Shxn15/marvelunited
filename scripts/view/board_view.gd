class_name BoardView
extends Node3D
## Nur die Kamera umkreist den Tisch. Plättchen, Figuren, Marker und
## Aufdrucke behalten beim Betrachten ihre Position in der Welt.

signal threat_clicked(actions: Array)
signal action_preview(symbols: Array)
var _preview_symbols: Array = []
var _preview_key := Vector3i(-1,-1,-1)
signal move_mode_changed(on: bool)
signal location_clicked(index: int)
signal location_hovered(index: int)
signal threat_hovered(index: int)
signal location_unhovered(index: int)

const CameraMath := preload("res://scripts/view/board_camera_math.gd")
const FigureLayout := preload("res://scripts/view/figure_layout.gd")
const PUCK_SCENE := preload("res://scenes/puck.tscn")
const RING_RADIUS := 9.4
const PITCH_DEFAULT := 40.0
const DASHBOARD := -2

# Kamera-Grenzen
const DIST_MIN := 4.65
const DIST_MAX := 24.0
const DIST_DEFAULT := 21.0
const PITCH_MIN := 15.0
const PARK_PITCH_MIN := 28.0
const PITCH_MAX := 85.0
const DRAG_THRESHOLD := 6.0  # Pixel, ab denen ein Klick als Ziehen zaehlt
const MANUAL_CAMERA_GRACE_MS := 3000
const ROTATE_SPEED := 0.008
const PITCH_SPEED := 0.25
const CALM_FOV := 25.0
const CALM_PAN_SPEED := 42.0
const CALM_PAN_LIMIT := 22.0

## Bildschirmbereich, den die HUD verdeckt (in Pixeln) - das Brett wird im freien
## Bereich zentriert. Wird von main.gd aus der HUD gesetzt.
var screen_margin_left := 0.0
var screen_margin_right := 440.0
var screen_margin_top := 110.0
var screen_margin_bottom := 190.0

var game: GameController
var location_views: Array = []
var hero_pucks: Array = []
var _hero_ids: Array = []
var villain_puck: Puck
var camera: Camera3D
var calm_camera := false
var rotation_multiplier := 1.0
var pan_multiplier := 1.0
var dynamic_camera := false
var _right_pressed := false
var _right_dragged := false
var _right_origin := Vector2.ZERO
var _right_last := Vector2.ZERO
var _busy_camera_pressed := false
var _busy_camera_dragged := false
var _busy_camera_origin := Vector2.ZERO
var _camera_override_until := 0
var _was_waiting := false
var _manual_pan := false
var traffic_enabled := true

var _initialized := false
var _yaw := 0.0
var _pitch := PITCH_DEFAULT
var _distance := DIST_DEFAULT
var _target_distance := DIST_DEFAULT
var _focus := Vector3.ZERO
var _calm_target := Vector3.ZERO
var _pressing := false
var _dragged := false
var _press_pos := Vector2.ZERO
var moving := false
var move_with_wild := false
var _grab: Puck
var _cursor := Vector2.ZERO
var _hover := -1
var _hover_threat := false
var _core: MissionDashboard
var _crisis: Array[Node3D] = []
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
		var plan_number: int = game.locations[i].plan_number
		if plan_number > 0:
			lv.setup_plan(load(game.db.villains[game.villain.id].plan_tokens[plan_number]))
		location_views.append(lv)
	for h in game.heroes:
		var p: Puck = PUCK_SCENE.instantiate()
		add_child(p)
		p.configure(h.name, h.color, h.model, h.texture)
		hero_pucks.append(p)
		_hero_ids.append(h.id)
		var marker := BoardMesh.decal(p,Vector2(0.62,0.62),Vector3(-0.54,0.22,0.38),
			preload("res://assets/textures/tokens/crisis.svg"))
		var count := BoardMesh.label(marker, "", Vector3(0.33,0.02,0.1),0.38,0.38,Color.WHITE)
		count.outline_size = 24
		_crisis.append(marker)
	villain_puck = PUCK_SCENE.instantiate()
	add_child(villain_puck)
	villain_puck.configure(game.villain.name, game.villain.color, game.villain.model, game.villain.texture)


var _park: Node3D
var _table: MeshInstance3D
var _world: WorldEnvironment
var _classic: Environment

func set_park(enabled: bool) -> void:
	if enabled == is_instance_valid(_park):
		return
	if _pressing or _right_pressed or _grab != null:
		_cancel()
	_clear_hover()
	if enabled:
		# Load the city kit only when this map is visible.
		_park = load("res://maps/manhattan/park.tscn").instantiate()
		_calm_target = _limit_focus(_calm_target)
		_focus = _limit_focus(_focus)
		add_child(_park)
		set_traffic_enabled(traffic_enabled)
		var sunset := _classic.duplicate() as Environment
		sunset.background_mode = Environment.BG_SKY
		sunset.sky = Sky.new()
		var sky_material := ShaderMaterial.new()
		sky_material.shader = preload("res://maps/manhattan/sunset.gdshader")
		sky_material.set_shader_parameter("panorama", load("res://maps/manhattan/evening.webp"))
		sunset.sky.sky_material = sky_material
		_world.environment = sunset
	else:
		remove_child(_park)
		_park.queue_free()
		_park = null
		_world.environment = _classic
	_table.visible = not enabled
	for i in location_views.size():
		location_views[i].position = location_position(i)
		var angle := TAU * float(i) / location_views.size()
		_arrows[i].position.z = ring_point(angle,enabled).y
	_place_pucks(false)
	_process(0.0)


func set_traffic_enabled(enabled: bool) -> void:
	traffic_enabled = enabled
	if is_instance_valid(_park):
		var traffic := _park.get_node_or_null("Traffic")
		if traffic != null:
			traffic.call("set_movement_enabled", enabled)


## Shared X/Z positions for cards, arrows and the park planting plan.
static func ring_point(angle: float, park: bool) -> Vector2:
	var point := Vector2(sin(angle), -cos(angle)) * RING_RADIUS
	if park:
		point.y += 0.84 * maxf(0.0, -cos(angle))
	return point


## Position eines Ortes: Index steigt im Uhrzeigersinn (von oben gesehen).
func location_position(i: int) -> Vector3:
	var a := TAU * (float(i) + 0.5) / float(game.locations.size())
	var p := ring_point(a, _park != null)
	return Vector3(p.x, 0, p.y)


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
	_world = env
	_classic = e
	env.environment = e
	add_child(env)
	_light(Vector3(-48, -32, 0), Color("#fff3e4"), 1.03, true)
	_light(Vector3(-24, 144, 0), Color("#a5eaff"), 1.25, false)

	var table := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(144,144)
	_table = table
	table.mesh = plane
	table.position.y = -0.26
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/view/playmat.gdshader")
	mat.set_shader_parameter("radius", RING_RADIUS)
	table.material_override = mat
	add_child(table)
	for i in game.locations.size():
		var a := TAU * float(i) / game.locations.size()
		var point := ring_point(a, false)
		var pos := Vector3(point.x,-0.23,point.y)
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
	_core = MissionDashboard.new()
	_core.position.z = 0.53
	add_child(_core)
	_core.build(game)


## Die klassische Ansicht bleibt unveraendert. Der alternative Modus nutzt
## eine lange Brennweite und einen von Neigung und Drehung unabhaengigen Bildmassstab.
func set_camera_mode(calm: bool) -> void:
	if calm_camera == calm or camera == null:
		return
	if _pressing or _right_pressed or _grab != null:
		_cancel()
	_manual_pan = false
	calm_camera = calm
	if calm:
		_calm_target = _limit_focus(_focus)
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE if calm else Camera3D.PROJECTION_ORTHOGONAL
	if calm:
		camera.fov = CALM_FOV
	_clear_hover()
	_process(0.0)


func set_camera_preferences(rotation: float, pan: float, dynamic: bool) -> void:
	rotation_multiplier = rotation
	pan_multiplier = pan
	dynamic_camera = dynamic


func focus_event(index: int) -> void:
	if not dynamic_camera or not calm_camera or _pressing or _right_pressed or _busy_camera_pressed or _grab != null or _manual_camera_recent():
		return
	if index >= 0 and index < location_views.size():
		_set_calm_focus(location_position(index))


func reset_camera() -> void:
	_camera_override_until = 0
	_manual_pan = false
	_calm_target = Vector3.ZERO
	_target_distance = DIST_DEFAULT
	_yaw = 0.0
	_pitch = PITCH_DEFAULT
	_show_location(-1)
	_figure_yaw = 0.0
	for p in hero_pucks + [villain_puck]:
		p.face_yaw(_figure_yaw)


func inspect_location(idx: int) -> void:
	if calm_camera:
		if idx == DASHBOARD:
			_set_calm_focus(_core.position + Vector3(0, 0, 0.54))
			_target_distance = 6.85
		elif idx >= 0 and idx < location_views.size():
			_set_calm_focus(location_position(idx))
			_target_distance = 7.85
		else:
			reset_camera()
		return
	_manual_pan = false
	if idx == _inspect:
		reset_camera()
	elif idx >= 0 and idx < location_views.size():
		_show_location(idx)
		_target_distance = 7.85
		_pitch = 58.0
		_yaw = 0.0
	elif idx == DASHBOARD:
		_show_location(DASHBOARD)
		_target_distance = 6.85
		_yaw = 0.0
		_pitch = 82.0


func _show_location(idx: int) -> void:
	_inspect = idx
	_clear_hover()
	_core.visible = idx < 0
	for arrow in _arrows:
		arrow.visible = idx == -1
	for lv in location_views:
		lv.visible = idx == -1 or lv.index == idx
	for hero in game.heroes:
		hero_pucks[hero.index].visible = not hero.eliminated and (idx == -1 or hero.location == idx)
	villain_puck.visible = _villain_visible(idx)


func _villain_visible(idx: int) -> bool:
	if not game.villain.in_play:
		return game.villain.absent_on_dashboard and idx == -1
	return idx == -1 or game.villain.location == idx


# ------------------------------------------------------------------ Eingabe

## Kameratransformation inklusive h_offset und v_offset. Der Schnitt mit
## der tatsächlichen Ebene des Markers bleibt auch bei flachen Winkeln exakt.
func world_point(pixel: Vector2, height := 0.0) -> Vector3:
	if calm_camera:
		return CameraMath.ray_plane(camera.project_ray_origin(pixel), camera.project_ray_normal(pixel), height)
	return CameraMath.orthographic_plane(pixel, get_viewport().get_visible_rect().size, camera.size, camera.get_camera_transform(), height)


func _location_at(pixel: Vector2) -> int:
	var point := world_point(pixel)
	for lv in location_views:
		if lv.visible and (lv.contains(point) or lv.over_threat(point)):
			return lv.index
	return -1


func _over_puck(pixel: Vector2, pawn: Puck) -> bool:
	if not pawn.visible:
		return false
	var base := camera.unproject_position(pawn.position)
	var head := camera.unproject_position(pawn.position + Vector3.UP * 1.58 * pawn.scale.x)
	var radius: float
	if calm_camera:
		if camera.is_position_behind(pawn.position):
			return false
		var right := camera.get_camera_transform().basis.x * (0.76 * pawn.scale.x)
		radius = base.distance_to(camera.unproject_position(pawn.position + right))
	else:
		radius = 0.76 * pawn.scale.x * get_viewport().get_visible_rect().size.y / camera.size
	return Geometry2D.get_closest_point_to_segment(pixel, base, head).distance_to(pixel) < radius


func _marker_at(pixel: Vector2) -> int:
	var lv: LocationView = location_views[game.active_hero().location]
	if not lv.visible:
		return -1
	return lv.marker_at(world_point(pixel, LocationView.TOKEN_Y))


func _highlight() -> void:
	var targets := game.move_targets() if moving else {}
	if game.pending.get("kind") == "location":
		for opt in game.pending.options:
			targets[opt.value] = 0
	var allowed := []
	if not moving:
		for action in game.get_actions():
			if action.kind in ["threat", "clear_crisis"]:
				allowed.append(action.kind)
			if action.kind == "rescue":
				allowed.append(Sym.CIVILIAN)
			if action.kind == "attack_thug":
				allowed.append(Sym.THUG)
	for lv in location_views:
		var i: int = lv.index
		lv.set_highlight(targets.has(i), i == _hover and (targets.is_empty() or targets.has(i)), targets.get(i,0))
		lv.show_actions(game.locations[i], allowed if game.active_hero().location == i else [])


func _show_queued_attacks() -> void:
	if game.active_hero() == null or game.phase != GameController.Phase.HERO_ACTIONS:
		return
	var tile: LocationView = location_views[game.active_hero().location]
	for i in tile._glows.size():
		if i in game.rapid_attack_slots:
			tile._glows[i].visible = true
			tile._glows[i].material_override.set_shader_parameter("tint", Color("#ffd24d"))
		elif game.can_queue_rapid_attack(i):
			tile._glows[i].visible = true
			tile._glows[i].material_override.set_shader_parameter("tint", Color("#ff3027"))


func select_move(on: bool, prefer_wild := false) -> void:
	moving = on and not game.move_targets().is_empty()
	move_with_wild = moving and prefer_wild
	if moving:
		if _inspect != -1:
			_show_location(-1)
		if not calm_camera:
			_target_distance = maxf(_target_distance, DIST_DEFAULT)
		location_unhovered.emit(-1)
	_highlight()
	move_mode_changed.emit(moving)


func _clear_hover() -> void:
	_set_action_preview([])
	_preview_key = Vector3i(-1,-1,-1)
	_hover = -1
	_hover_threat = false
	location_unhovered.emit(-1)


func _threat_at(pos: Vector2) -> int:
	var point := world_point(pos, 0.09)
	if not point.is_finite():
		return -1
	for lv in location_views:
		if lv.visible and game.locations[lv.index].has_active_threat() and lv.over_threat(point):
			return lv.index
	return -1


func _set_action_preview(symbols: Array) -> void:
	if symbols != _preview_symbols:
		_preview_symbols = symbols
		action_preview.emit(symbols)


func _preview_at(pos: Vector2) -> void:
	var symbols: Array = []
	if game.active_hero() == null or game.is_busy() or game.phase != GameController.Phase.HERO_ACTIONS:
		_set_action_preview(symbols)
		return
	var hero := game.active_hero()
	var slot := _marker_at(pos)
	var idx := _location_at(pos)
	var tile: LocationView = location_views[hero.location]
	var point := world_point(pos, 0.09)
	for a in game.get_actions():
		var match_target := false
		match a.kind:
			"move": match_target = idx == int(a.to) and (moving or slot < 0 and not _hover_threat)
			"rescue": match_target = slot >= 0 and game.locations[hero.location].tokens[slot] == Sym.CIVILIAN
			"attack_thug": match_target = slot >= 0 and game._can_remove(game.locations[hero.location], Sym.THUG, Sym.ATTACK, slot)
			"attack_villain": match_target = _over_puck(pos, villain_puck)
			"threat": match_target = idx == hero.location and tile.over_threat(point)
			"clear_crisis": match_target = idx == hero.location and tile.over_crisis(point)
		if match_target:
			var sym := ActionArt.action_symbol(a)
			if not symbols.has(sym):
				symbols.append(sym)
	var preview_key := Vector3i(idx,slot,1 if _over_puck(pos,villain_puck) else 0)
	if preview_key != _preview_key or symbols != _preview_symbols:
		_preview_key = preview_key
		_highlight()
		if Sym.MOVE in symbols and idx >= 0 and not moving:
			location_views[idx].set_highlight(true,true,int(game.move_targets().get(idx,0)))
		if slot >= 0 and slot < tile._glows.size() and (Sym.ATTACK in symbols or Sym.HEROIC in symbols):
			var glow: MeshInstance3D = tile._glows[slot]
			if glow.visible:
				glow.material_override.set_shader_parameter("tint",Color("#ffcf5b"))
		elif Sym.ATTACK in symbols and _over_puck(pos,villain_puck):
			location_views[game.villain.location].set_highlight(true,true)
	_set_action_preview(symbols)


func _hover_at(pos: Vector2) -> void:
	var can_preview := not game.waiting and not moving and not _pressing and not _right_pressed and game.pending.is_empty()
	var threat := _threat_at(pos) if can_preview else -1
	var current := threat if threat >= 0 else _location_at(pos)
	var is_threat := threat >= 0
	if current == _hover and is_threat == _hover_threat:
		_preview_at(pos)
		return
	_clear_hover()
	_hover = current
	_hover_threat = is_threat
	if current >= 0 and can_preview:
		if is_threat:
			threat_hovered.emit(current)
		elif _inspect < 0:
			location_hovered.emit(current)
	_highlight()
	_preview_at(pos)


func _cancel() -> void:
	var had_grab := _grab != null
	_right_pressed = false
	_right_dragged = false
	_busy_camera_pressed = false
	_busy_camera_dragged = false
	_pressing = false
	_dragged = false
	_grab = null
	_clear_hover()
	select_move(false)
	if had_grab and not game.waiting:
		_place_pucks(true)


func _input(event: InputEvent) -> void:
	if not _initialized:
		return
	# Beim Loslassen über der GUI erreicht uns kein _unhandled_input.
	# In diesem Fall darf die Figur nie auf dem verdeckten Feld landen.
	if _pressing and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_release_over_gui.call_deferred()
	if _right_pressed and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed:
		_release_right_over_gui.call_deferred()
	if _busy_camera_pressed and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_busy_camera_pressed = false
		_busy_camera_dragged = false
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		if _busy_camera_pressed:
			_update_busy_rotation(event)
			get_viewport().set_input_as_handled()
			return
		if _right_pressed:
			_update_right_pan(event.position)
		if get_viewport().gui_get_hovered_control() != null and _hover >= 0:
			_clear_hover()
			_highlight()


func _release_right_over_gui() -> void:
	_right_pressed = false


func _release_over_gui() -> void:
	if _pressing:
		_cancel()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and _initialized:
		if _pressing or _right_pressed or _busy_camera_pressed:
			_cancel()
		_clear_hover()


func _unhandled_input(event: InputEvent) -> void:
	if not _initialized:
		return
	if game.waiting and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# A click is accepted immediately while the preceding attack animates.
		# Other busy states still block input as before.
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not event.alt_pressed and game.active_hero() != null:
			var slot := _marker_at(event.position)
			var accepted := game.queue_rapid_attack(slot)
			if not accepted and slot < 0:
				var tile: LocationView = location_views[game.active_hero().location]
				if tile.visible:
					var old_slot := tile.marker_at(world_point(event.position, LocationView.TOKEN_Y),true)
					accepted = game.queue_rapid_attack_from_previous_slot(old_slot)
			if accepted:
				_show_queued_attacks()
				get_viewport().set_input_as_handled()
				return
		if event.pressed and not _right_pressed:
			_busy_camera_pressed = true
			_busy_camera_dragged = false
			_busy_camera_origin = event.position
			_clear_hover()
		elif not event.pressed:
			_busy_camera_pressed = false
			_busy_camera_dragged = false
		return
	if event is InputEventKey and event.pressed:
		if game.waiting and event.keycode != KEY_R:
			return
		if event.keycode == KEY_ESCAPE:
			_cancel()
			if _inspect != -1:
				reset_camera()
		elif event.keycode == KEY_R:
			_cancel()
			reset_camera()
	if event is InputEventMouseButton:
		var pos: Vector2 = event.position
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					if _right_pressed:
						return
					_clear_hover()
					_pressing = true
					_dragged = false
					_press_pos = pos
					_grab = null
					var pawn: Puck = hero_pucks[game.active_hero().index]
					if not event.alt_pressed and _over_puck(pos,pawn) and not game.move_targets().is_empty():
						_grab = pawn
				elif _pressing:
					_release(pos)
			MOUSE_BUTTON_RIGHT:
				if event.pressed:
					if moving or _grab != null:
						_cancel()
						return
					if _pressing:
						return
					_clear_hover()
					_right_pressed = true
					_right_dragged = false
					_right_origin = pos
					_right_last = pos
				elif _right_pressed:
					_release_right_over_gui()
					# A short right click can inspect in classic mode, but never resets.
					if not game.waiting and not _right_dragged and not _pressing and not calm_camera:
						var point := world_point(pos)
						var idx := DASHBOARD if absf(point.x) <= 4.32 and point.z >= -2.6 and point.z <= 4.82 else _location_at(pos)
						if idx != -1 and idx != _inspect:
							inspect_location(idx)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed and _grab == null:
					var factor := 0.88 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/0.88
					_target_distance = clampf(_target_distance * factor, DIST_MIN, DIST_MAX)
					_note_manual_camera()
					_clear_hover()
	elif event is InputEventMouseMotion:
		if _right_pressed:
			_update_right_pan(event.position)
			return
		if _busy_camera_pressed:
			_update_busy_rotation(event)
			return
		if game.waiting:
			return
		_hover_at(event.position)
		if not _pressing:
			return
		if not _dragged and event.position.distance_to(_press_pos) > DRAG_THRESHOLD:
			_dragged = true
			_clear_hover()
			if _grab != null:
				select_move(true)
		if _dragged:
			if _grab != null:
				_cursor = event.position
				_hold_pawn()
			elif event.alt_pressed:
				_figure_yaw += event.relative.x * ROTATE_SPEED
				for p in hero_pucks + [villain_puck]:
					p.face_yaw(_figure_yaw)
			else:
				_rotate_camera(event.relative)


## Direct grab-and-drag: the board follows the mouse, never a held velocity.
func _update_right_pan(pos: Vector2) -> void:
	if not _right_dragged:
		if pos.distance_to(_right_origin) <= DRAG_THRESHOLD:
			return
		_right_dragged = true
	if pos.is_equal_approx(_right_last):
		return
	var before := world_point(_right_last)
	var after := world_point(pos)
	_right_last = pos
	if not before.is_finite() or not after.is_finite():
		return
	_note_manual_camera()
	_manual_pan = true
	_set_calm_focus(_focus + (before - after) * pan_multiplier)
	_focus = _calm_target
	# Update the projection immediately so successive motion events share
	# the same camera transform, even within a single rendered frame.
	_process(0.0)


func _note_manual_camera() -> void:
	_camera_override_until = Time.get_ticks_msec() + MANUAL_CAMERA_GRACE_MS


func _manual_camera_recent() -> bool:
	return Time.get_ticks_msec() < _camera_override_until


func _rotate_camera(relative: Vector2) -> void:
	_note_manual_camera()
	_yaw -= relative.x * ROTATE_SPEED * rotation_multiplier
	_pitch = clampf(_pitch + relative.y * PITCH_SPEED * rotation_multiplier, PITCH_MIN, PITCH_MAX)


func _update_busy_rotation(event: InputEventMouseMotion) -> void:
	if not _busy_camera_dragged:
		if event.position.distance_to(_busy_camera_origin) <= DRAG_THRESHOLD:
			return
		_busy_camera_dragged = true
	_rotate_camera(event.relative)


func _hold_pawn() -> void:
	var at := world_point(_cursor,0.84)
	at.y = 0.32
	_grab.move_to(at,false)


func _release(pos: Vector2) -> void:
	_pressing = false
	var carried := _grab != null and _dragged
	_grab = null
	if _dragged and not carried:
		return
	var idx := _location_at(pos)
	if moving:
		if game.move_targets().has(idx):
			location_clicked.emit(idx)
		else:
			_cancel()
		return
	if game.pending.get("kind") == "location":
		location_clicked.emit(idx)
		return
	if game.is_busy() or game.phase != GameController.Phase.HERO_ACTIONS:
		if calm_camera and not carried and game.pending.is_empty():
			_focus_calm_click(pos, idx)
		return
	var slot := _marker_at(pos)
	var hero := game.active_hero()
	var loc: LocationState = game.locations[hero.location]
	if slot >= 0:
		var kind := "rescue" if loc.tokens[slot] == Sym.CIVILIAN else "attack_thug"
		for action in game.get_actions():
			if action.kind == kind:
				if kind == "attack_thug" and not game._can_remove(loc, Sym.THUG, Sym.ATTACK, slot):
					continue
				action.slot = slot
				game.perform(action)
				return
		return
	if _over_puck(pos,villain_puck):
		for action in game.get_actions():
			if action.kind == "attack_villain":
				game.perform(action)
				return
	if idx == hero.location:
		var tile: LocationView = location_views[idx]
		var point := world_point(pos, 0.09)
		var kind := "clear_crisis" if tile.over_crisis(point) else "threat" if tile.over_threat(point) else ""
		var actions := game.get_actions().filter(func(a): return a.kind == kind)
		if not actions.is_empty():
			threat_clicked.emit(actions)
			return
	if calm_camera and not carried and game.pending.is_empty():
		_focus_calm_click(pos, idx)


## A normal click selects an orbit center, without changing zoom or hiding cards.
func _focus_calm_click(pixel: Vector2, idx: int) -> void:
	if idx >= 0 and idx < location_views.size():
		_set_calm_focus(location_position(idx))
		return
	var point := world_point(pixel)
	if point.is_finite() and absf(point.x) <= 4.32 and point.z >= -2.6 and point.z <= 4.82:
		_set_calm_focus(point)


func _limit_focus(point: Vector3) -> Vector3:
	return CameraMath.limit_focus(point, _park != null, zoom_amount(), CALM_PAN_LIMIT)


func _set_calm_focus(point: Vector3) -> void:
	if _inspect != -1:
		_show_location(-1)
	_calm_target = _limit_focus(point)
	_clear_hover()


## Movement is relative to camera yaw and scales with zoom for precision.
func _pan_calm(direction: Vector2, delta: float) -> void:
	if direction.is_zero_approx():
		return
	if not calm_camera and not _manual_pan:
		_calm_target = _limit_focus(_focus)
		_manual_pan = true
	_note_manual_camera()
	var speed := CALM_PAN_SPEED * pan_multiplier * clampf(_distance / DIST_DEFAULT, 0.22, 1.2)
	_set_calm_focus(_calm_target + CameraMath.pan_offset(direction, _yaw, speed, delta))


func _read_calm_pan(delta: float) -> void:
	if _grab != null or (_pressing and not _dragged) or not get_window().has_focus():
		return
	if _right_pressed:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit or focused is Slider:
		return
	var direction := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	_pan_calm(direction, delta)


## Zoom-Anteil: 0 = ganz rausgezoomt (ganzes Brett), 1 = ganz nah am Helden.
func zoom_amount() -> float:
	return CameraMath.zoom_amount(_distance, DIST_DEFAULT, DIST_MIN)


func _process(delta: float) -> void:
	if camera == null or game == null:
		return
	_distance = lerpf(_distance, _target_distance, minf(1.0, delta * 10.0))
	# Fokuspunkt: Brettmitte -> aktiver Held, je weiter man reinzoomt
	var hero_pos := Vector3.ZERO
	var h := game.active_hero()
	if h != null and h.index < hero_pucks.size():
		hero_pos = hero_pucks[h.index].position if _grab == null else location_position(h.location)
	if _inspect != -1:
		if _inspect == DASHBOARD:
			hero_pos = _core.position + Vector3(0,0,0.54)
		else:
			hero_pos = location_position(_inspect)
			hero_pos.z += 0.67 + 0.12 * smoothstep(0.73,1.0,zoom_amount())
		if _target_distance >= DIST_DEFAULT:
			reset_camera()
	var t := zoom_amount()
	# Beim Heranzoomen auch die Köpfe im Bild halten.
	if _inspect != DASHBOARD:
		hero_pos.y += 0.96 * smoothstep(0.73 if _inspect >= 0 else 0.45, 1.0, t)
	var wanted_focus := Vector3.ZERO.lerp(hero_pos, smoothstep(0.0, 0.78, t))
	_read_calm_pan(delta)
	if calm_camera or _manual_pan:
		_calm_target = _limit_focus(_calm_target)
		wanted_focus = _calm_target
	if _right_pressed and _right_dragged and (calm_camera or _manual_pan):
		_focus = wanted_focus
	else:
		_focus = _focus.lerp(wanted_focus, minf(1.0, delta * 8.0))

	if _park != null:
		_pitch = maxf(_pitch, PARK_PITCH_MIN)
	var pitch_rad := deg_to_rad(_pitch)
	var axis := Vector3(sin(_yaw) * cos(pitch_rad), sin(pitch_rad), cos(_yaw) * cos(pitch_rad))
	# Keep the orthographic near plane outside the waterfront.
	camera.position = _focus + axis * (96.0 if _park != null else 32.0)
	camera.look_at(_focus, Vector3.UP)
	_apply_screen_offset()

	if _grab != null and _dragged:
		_hold_pawn()
		_hover_at(_cursor)
	elif _initialized and not _pressing and not _right_pressed and not game.waiting and not moving and game.pending.is_empty() and get_window().has_focus() and get_viewport().gui_get_hovered_control() == null:
		_hover_at(get_viewport().get_mouse_position())
	elif _hover >= 0 and not _pressing and _grab == null:
		_clear_hover()
		_highlight()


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
	if calm_camera:
		# Ein fester Umkreis statt eines pro Neigung neu berechneten Rechtecks.
		# Reserve fuer die perspektivisch naehere Tischseite in der Gesamtansicht.
		var radius := 0.0
		for lv in location_views:
			for corner in LocationView.corners():
				radius = maxf(radius, (lv.position + corner).length())
		radius += 0.25
		var stable_units := maxf(2.0 * radius / maxf(1.0, free.x), 2.0 * radius * sin(deg_to_rad(PITCH_DEFAULT)) / maxf(1.0, free.y))
		stable_units *= 1.12 * _distance / DIST_DEFAULT
		var frame_height := stable_units * vp.y
		var camera_distance := frame_height / (2.0 * tan(deg_to_rad(CALM_FOV) * 0.5))
		camera.position = _focus + camera.global_transform.basis.z * camera_distance
		camera.h_offset = shift_px.x * stable_units
		camera.v_offset = -shift_px.y * stable_units
		return
	# Auch die unten vorstehenden Bedrohungen einpassen. Die Drehung des
	# Kameraraums verschiebt deren Mittelpunkt relativ zu den Ortskarten.
	var pitch := deg_to_rad(_pitch)
	var bounds := Rect2()
	for lv in location_views:
		for corner in LocationView.corners():
			var p: Vector3 = (lv.position+corner).rotated(Vector3.UP,-_yaw)
			bounds = bounds.expand(Vector2(p.x,p.z*sin(pitch)))
	var extra := maxf(0.0, 2.25*cos(pitch)-3.90*sin(pitch))
	bounds = bounds.grow_individual(0.35,0.32+extra,0.35,0.35)
	var unit_x := bounds.size.x / maxf(1,free.x)
	var unit_y := bounds.size.y / maxf(1,free.y)
	var units_per_px := maxf(unit_x,unit_y) * _distance / DIST_DEFAULT
	var center := bounds.get_center() * (1.0 - smoothstep(0.0,0.65,zoom_amount()))
	camera.size = units_per_px * vp.y
	camera.h_offset = shift_px.x * units_per_px + center.x
	camera.v_offset = -shift_px.y * units_per_px - center.y


# ------------------------------------------------------------------ Synchronisieren

func sync(animate := true) -> void:
	if game == null:
		return
	if _inspect != -1 and not _manual_camera_recent():
		reset_camera()
	for h in game.heroes:
		if _hero_ids[h.index] != h.id:
			var old: Puck = hero_pucks[h.index]
			var replacement: Puck = PUCK_SCENE.instantiate()
			add_child(replacement)
			replacement.configure(h.name, h.color, h.model, h.texture)
			_crisis[h.index].reparent(replacement, false)
			hero_pucks[h.index] = replacement
			_hero_ids[h.index] = h.id
			old.queue_free()
	for i in location_views.size():
		location_views[i].refresh(game.locations[i], int(game.crisis_tokens.get(game.locations[i], 0)))
	_core.refresh(game)
	villain_puck.visible = _villain_visible(_inspect)
	if not game.villain.in_play and game.villain.absent_on_dashboard:
		villain_puck.move_to(_core.position + Vector3(-2.37,0.09,-1.62),false)
	_pressing = false
	_grab = null
	_clear_hover()
	select_move(false)
	if not calm_camera and game.waiting and not _was_waiting and not _manual_camera_recent() and zoom_amount() > 0.0:
		_target_distance = DIST_DEFAULT
	_was_waiting = game.waiting
	if not game.waiting or not _initialized:
		_place_pucks(animate and _initialized)
	for h in game.heroes:
		var p: Puck = hero_pucks[h.index]
		if h.eliminated:
			p.hide()
		var tag := _crisis[h.index]
		var count := int(game.crisis_tokens.get(h,0))
		tag.visible = count > 0
		tag.get_child(0).text = str(count) if count > 1 else ""
		p.set_ko(h.ko)
		p.set_active(game.phase in [GameController.Phase.HERO_PLAY, GameController.Phase.HERO_ACTIONS] and h == game.active_hero())
	_initialized = true
	if game.waiting:
		_show_queued_attacks()


func _place_pucks(anim: bool, villain_at := -1) -> void:
	var figures := hero_pucks + [villain_puck]
	var actors := game.heroes + [game.villain]
	for i in location_views.size():
		var group := []
		for j in actors.size():
			if (actors[j] is HeroState and actors[j].eliminated) or (actors[j] == game.villain and not game.villain.in_play):
				continue
			var loc: int = villain_at if figures[j] == villain_puck and villain_at >= 0 else actors[j].location
			if loc == i:
				group.append(figures[j])
		for j in group.size():
			var p: Puck = group[j]
			var offset := FigureLayout.offset(j, group.size())
			p.scale = FigureLayout.scale_for_count(group.size())
			p.move_to(location_position(i) + offset, anim)
			p.face_yaw(_figure_yaw)
