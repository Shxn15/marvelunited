class_name BoardView
extends BoardControls
## Nur die Kamera umkreist den Tisch. Plättchen, Figuren, Marker und
## Aufdrucke behalten beim Betrachten ihre Position in der Welt.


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
		p.configure(h.name, h.color, h.model, h.texture, h.id)
		hero_pucks.append(p)
		_hero_ids.append(h.id)
		var marker := BoardMesh.decal(p,Vector2(0.62,0.62),Vector3(-0.54,0.22,0.38),
			preload("res://assets/textures/tokens/crisis.svg"))
		var count := BoardMesh.label(marker, "", Vector3(0.33,0.02,0.1),0.38,0.38,Color.WHITE)
		count.outline_size = 24
		_crisis.append(marker)
	if game.six:
		for m in game.six.members.values():
			var pawn: Puck = PUCK_SCENE.instantiate()
			add_child(pawn)
			pawn.configure(m.name, m.color, "", "", m.id, true)
			six_pucks[m.id] = pawn
	villain_puck = PUCK_SCENE.instantiate()
	add_child(villain_puck)
	if not game.six:
		villain_puck.configure(game.villain.name, game.villain.color, game.villain.model, game.villain.texture, game.villain.id, true)
	else:
		villain_puck.hide()


## The map shown under the board when it is switched on (data/maps, ContentDB.maps).
const DEFAULT_MAP := {"scene": "res://maps/manhattan/park.tscn", "sky_shader": "res://maps/manhattan/sunset.gdshader",
	"panorama": "res://maps/manhattan/evening.webp", "traffic": true, "camera_distance": 96.0}
var map_def: Dictionary = DEFAULT_MAP


func set_park(enabled: bool) -> void:
	if enabled == is_instance_valid(_park):
		return
	if _pressing or _right_pressed or _grab != null:
		_cancel()
	_clear_hover()
	if enabled:
		# Load the city kit only when this map is visible.
		_park = load(str(map_def.get("scene", DEFAULT_MAP.scene))).instantiate()
		_calm_target = _limit_focus(_calm_target)
		_focus = _limit_focus(_focus)
		add_child(_park)
		set_traffic_enabled(traffic_enabled)
		var sunset := _classic.duplicate() as Environment
		sunset.background_mode = Environment.BG_SKY
		sunset.sky = Sky.new()
		var sky_material := ShaderMaterial.new()
		sky_material.shader = load(str(map_def.get("sky_shader", DEFAULT_MAP.sky_shader)))
		sky_material.set_shader_parameter("panorama", load(str(map_def.get("panorama", DEFAULT_MAP.panorama))))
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


func focus_event(index: int) -> void:
	if not dynamic_camera or not calm_camera or _pressing or _right_pressed or _busy_camera_pressed or _grab != null or _manual_camera_recent():
		return
	if index >= 0 and index < location_views.size():
		_set_calm_focus(location_position(index))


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
				if event.pressed and _grab == null and not _wheel_blocked():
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
				for p in hero_pucks + [villain_puck] + six_pucks.values():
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
	for id in six_pucks:
		if _over_puck(pos, six_pucks[id]):
			var choices := game.get_actions().filter(func(a): return a.get("id") == id)
			if not choices.is_empty():
				threat_clicked.emit(choices)
				return
	if _over_puck(pos,villain_puck):
		for action in game.get_actions():
			if action.kind in ["attack_villain", "heroic_hit"]:
				game.perform(action)
				return
	if idx == hero.location:
		var tile: LocationView = location_views[idx]
		var point := world_point(pos, 0.09)
		var kind := "clear_crisis" if tile.over_crisis(point) else "threat" if tile.over_threat(point) else ""
		if kind == "threat" and loc.hidden_threat:
			kind = "reveal_threat"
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
	camera.position = _focus + axis * (float(map_def.get("camera_distance", 96.0)) if _park != null else 32.0)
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


func sync(animate := true) -> void:
	if game == null:
		return
	if location_views.size() != game.locations.size():
		_rebuild_ring()
	_refresh_wip()
	if _inspect != -1 and not _manual_camera_recent():
		reset_camera()
	for h in game.heroes:
		if _hero_ids[h.index] != h.id:
			var old: Puck = hero_pucks[h.index]
			var replacement: Puck = PUCK_SCENE.instantiate()
			add_child(replacement)
			replacement.configure(h.name, h.color, h.model, h.texture, h.id)
			_crisis[h.index].reparent(replacement, false)
			hero_pucks[h.index] = replacement
			_hero_ids[h.index] = h.id
			old.queue_free()
	for i in location_views.size():
		location_views[i].refresh(game.locations[i], int(game.crisis_tokens.get(game.locations[i], 0)))
	preload("res://scripts/view/challenge_markers.gd").sync(game, location_views, hero_pucks)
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
	if game.six:
		_core.place(self, anim)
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


func _rebuild_ring() -> void:
	_clear_hover()
	_inspect = -1
	for lv in location_views:
		lv.hide()
		lv.queue_free()
	location_views.clear()
	while _arrows.size() > game.locations.size():
		var arrow: MeshInstance3D = _arrows.pop_back()
		arrow.hide()
		arrow.queue_free()
	for loc in game.locations:
		var lv := LocationView.new()
		add_child(lv)
		lv.position = location_position(loc.index)
		lv.build(loc)
		location_views.append(lv)
		var a: float = TAU * loc.index / game.locations.size()
		var p := ring_point(a, _park != null)
		_arrows[loc.index].position = Vector3(p.x,-0.23,p.y)
		_arrows[loc.index].rotation.y = -a
	_show_location(-1)
	_place_pucks(true)


## True while the mouse is over a window that scrolls itself (training room).
func _wheel_blocked() -> bool:
	var node: Node = get_viewport().gui_get_hovered_control()
	while node != null:
		if node.is_in_group("camera_wheel_block"):
			return true
		node = node.get_parent()
	return false
