extends "res://tests/wip_scene.gd"
## WIP "Tiefenunschärfe beim Heranfahren": what is in focus close to the table, and when all of
## it stays sharp: from afar, between two places, while a figure is moved, for a question, in
## the villain's turn and without the switch.

var blur: FocusBlur


func run() -> void:
	await _start()
	blur = board.get_node("FocusBlur")
	assert(blur.layer < hud.layer, "The HUD is never blurred.")
	_run_on()
	assert(blur.amount == 0.0 and not blur._pane.visible)
	board.inspect_location(2)
	_run_on()
	assert(blur.subject == 2 and is_equal_approx(blur.amount, 1.0) and blur._pane.visible)
	_check_outline(board.location_position(2), Vector3(3.0, 0, 3.0))
	board.inspect_location(BoardControls.DASHBOARD)
	_run_on()
	assert(blur.subject == BoardControls.DASHBOARD and is_equal_approx(blur.amount, 1.0))
	_check_outline(board._core.position, Vector3(3.6, 0, 3.0))
	_check_sharp(func() -> void: board.moving = true, func() -> void: board.moving = false)
	_check_sharp(func() -> void: g.pending = {"title": "?"}, func() -> void: g.pending = {})
	var phase := g.phase
	_check_sharp(func() -> void: g.phase = GameController.Phase.VILLAIN, func() -> void: g.phase = phase)
	_check_sharp(WipSettings.set_enabled.bind(WipSettings.FOCUS_BLUR, false), WipSettings.set_enabled.bind(WipSettings.FOCUS_BLUR, true))
	board._focus = board.location_position(0).lerp(board.location_position(1), 0.5)
	board._calm_target = board._focus
	_run_on(false)
	assert(blur.amount == 0.0, "Between two places nothing is in focus.")
	board.reset_camera()
	_run_on()
	assert(blur.amount == 0.0 and not blur._pane.visible)
	await _stop()
	print("FOCUS_BLUR_OK")
	quit()


func _run_on(with_camera := true) -> void:
	for i in 80:
		if with_camera:
			board._process(0.05)
		blur._process(0.05)


## The place lies within the sharp shape, its neighbours do not.
func _check_outline(middle: Vector3, half: Vector3) -> void:
	var count: int = blur._glass.get_shader_parameter("corners")
	var hull: PackedVector2Array = blur._glass.get_shader_parameter("outline")
	assert(count >= 4 and hull.size() == 16)
	hull.resize(count)
	for side: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		assert(Geometry2D.is_point_in_polygon(board.camera.unproject_position(board.to_global(middle + half * side)), hull))
	for tile in board.location_views:
		if tile.position.distance_to(middle) > 1.0:
			assert(not Geometry2D.is_point_in_polygon(board.camera.unproject_position(tile.global_position), hull))


func _check_sharp(begin: Callable, end: Callable) -> void:
	begin.call()
	_run_on(false)
	assert(blur.amount == 0.0 and not blur._pane.visible)
	end.call()
	_run_on(false)
	assert(is_equal_approx(blur.amount, 1.0))
