class_name BoardInput
extends BoardControls
## Pointer and keyboard input of the 3D board: clicks on locations, markers, figures
## and the villain, dragging, panning, focus and cancelling. BoardView (board_view.gd)
## extends this layer with the table itself.


var _clicks := ClickGuard.new()


## Centre of location `i` on the table; BoardView.
func location_position(_i: int) -> Vector3:
	return Vector3.ZERO


## Places hero and villain figures; BoardView.
func _place_pucks(_anim: bool, _villain_at := -1) -> void:
	pass


## One frame of camera and figure motion; BoardView. Declared here because a pan
## calls it directly: a layer may only call functions it or its bases declare.
func _process(_delta: float) -> void:
	pass


func focus_event(index: int) -> void:
	if not dynamic_camera or _pressing or _right_pressed or _busy_camera_pressed or _grab != null or _manual_camera_recent():
		return
	if index >= 0 and index < location_views.size():
		_set_calm_focus(location_position(index))


func inspect_location(idx: int) -> void:
	if idx == DASHBOARD:
		_set_calm_focus(_core.position + Vector3(0, 0, 0.54))
		_target_distance = 6.85
	elif idx >= 0 and idx < location_views.size():
		_set_calm_focus(location_position(idx))
		_target_distance = 7.85
	else:
		reset_camera()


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
		if not carried and game.pending.is_empty():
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
	var companion := _companion_at(pos)
	if not companion.is_empty():
		for action in game.get_actions():
			if action.kind == "attack_companion" and action.id == companion:
				_perform_once(action, companion)
				return
	var rider := _rider_at(pos)
	if not rider.is_empty() and game._pool_has(Sym.ATTACK):
		_perform_once({"kind":"attack_rider","id":rider,"symbol":Sym.ATTACK}, rider)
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
				_perform_once(action, "villain")
				return
	if idx == hero.location:
		var tile: LocationView = location_views[idx]
		var point := world_point(pos, 0.09)
		if tile.gap_at(world_point(pos, LocationView.TOKEN_Y)) or (tile.card_held and not tile.shows_threat(loc) and tile.over_threat(point)):
			# The token was taken or the threat beaten a moment ago; the click is not for
			# what the table shows there next.
			return
		var kind := "clear_crisis" if tile.over_crisis(point) else "threat" if tile.over_threat(point) else ""
		if kind == "threat" and loc.hidden_threat:
			kind = "reveal_threat"
		var actions := game.get_actions().filter(func(a): return a.kind == kind)
		if not actions.is_empty():
			threat_clicked.emit(actions)
			return
	if not carried and game.pending.is_empty():
		_focus_calm_click(pos, idx)


## An enemy that stays after the hit is not hit twice by a double click.
func _perform_once(action: Dictionary, target: String) -> void:
	if not game.flowing or not _clicks.repeats(target):
		game.perform(action)


## A normal click selects an orbit center, without changing zoom or hiding cards.
func _focus_calm_click(pixel: Vector2, idx: int) -> void:
	if idx >= 0 and idx < location_views.size():
		_set_calm_focus(location_position(idx))
		return
	var point := world_point(pixel)
	if point.is_finite() and absf(point.x) <= 4.32 and point.z >= -2.6 and point.z <= 4.82:
		_set_calm_focus(point)


## True while the mouse is over a window that scrolls itself (training room).
func _wheel_blocked() -> bool:
	var node: Node = get_viewport().gui_get_hovered_control()
	while node != null:
		if node.is_in_group("camera_wheel_block"):
			return true
		node = node.get_parent()
	return false
