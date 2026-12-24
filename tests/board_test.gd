extends SceneTree
## Startet die echte Hauptszene einschließlich Importen, HUD und Spielfiguren.
## godot --headless --script res://tests/board_test.gd

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	preload("res://tests/base_match.gd").prepare_original_pool(root)
	var main := load("res://scenes/main.tscn").instantiate() as Node
	main.animate_turns = false
	main.setup_seed = 26
	root.add_child(main)
	await process_frame
	await process_frame
	var board: BoardView = main.board
	var hud: Hud = main.hud
	var game: GameController = main.game
	assert(board.location_views.size() == 6)
	await _check_continuous_motion(board)
	_check_holo_table(board, game)
	_check_table_light(board)
	_check_table_life(board)
	_check_park(board)
	_check_right_pan(board)
	_check_threat_preview(board, hud, game)
	# The only camera: a 25 degree perspective whose distance does not change
	# with the pitch, and whose picking hits the same table points.
	board._process(0.5)
	assert(board.camera.projection == Camera3D.PROJECTION_PERSPECTIVE)
	assert(is_equal_approx(board.camera.fov, 25.0))
	var stable_distance := board.camera.position.distance_to(board._focus)
	for pitch in [30.0, 55.0, 82.0]:
		board._pitch = pitch
		board._yaw = 0.7
		board._process(0.5)
		assert(is_equal_approx(board.camera.position.distance_to(board._focus), stable_distance))
		for lv in board.location_views:
			var point: Vector3 = lv.position + Vector3(0.1,0.15,0.2)
			var pixel := board.camera.unproject_position(point)
			assert(board.world_point(pixel, point.y).distance_to(point) < 0.01)
	# New mode: clicking a location fixes the orbit center through zoom and turns.
	var target := board.location_position(0)
	board._focus_calm_click(board.camera.unproject_position(target), 0)
	board._target_distance = 9.0
	board._process(0.5)
	assert(board._focus.distance_to(target) < 0.01)
	board.sync(false)
	board._process(0.5)
	assert(board._focus.distance_to(target) < 0.01)
	assert(is_equal_approx(board._target_distance, 9.0))
	board._yaw = 0.0
	board._pan_calm(Vector2(1, 0), 0.2)
	assert(board._calm_target.x > target.x)
	board._process(0.5)
	assert(board._focus.distance_to(board._calm_target) < 0.01)
	board.reset_camera()
	board._process(0.5)
	assert(board._focus.is_zero_approx())
	var actors := game.heroes + [game.villain]
	var figures := board.hero_pucks + [board.villain_puck]
	for i in actors.size():
		var p: Puck = figures[i]
		assert(p.has_model() and p.display_name == actors[i].name)
		assert(not p._model_meshes.is_empty())
		assert(p.has_node("ModelRoot/PortraitStand"))
	_check_models(board, game)
	for l in game.locations:
		var v: LocationView = board.location_views[l.index]
		assert(v._tokens.size() == l.slots)
		for j in l.slots:
			assert(v._tokens[j].visible == (j < l.tokens.size()))
			if j < l.tokens.size():
				var print_mat = v._tokens[j].get_surface_override_material(0)
				assert(print_mat.albedo_texture == LocationView.TOKENS[l.tokens[j]])
	var hero := game.active_hero()
	figures = board.hero_pucks + [board.villain_puck]
	board.inspect_location(hero.location)
	board._process(0.5)
	assert(board.zoom_amount() > 0.7)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	board._unhandled_input(down)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(220,0)
	motion.relative = motion.position
	motion.alt_pressed = true
	board._unhandled_input(motion)
	board._process(0.5)
	assert(absf(board.hero_pucks[0].rotation.y) > 1.0)
	motion.alt_pressed = false
	board._unhandled_input(motion)
	assert(absf(board._yaw) > 1.0)
	down.pressed = false
	board._input(down)
	board.reset_camera()
	board._process(0.5)
	assert(board.zoom_amount() == 0.0)
	assert(board.location_views.all(func(v): return v.visible))

	# Stark Labs über die Kartenhand ansteuern. Der Tausch darf den
	# Storyline-Eintrag weder duplizieren noch seine Symbole sofort spielen.
	var loc := LocationState.from_dict(game.db.locations.stark_labs,hero.location)
	loc.slots = game.locations[hero.location].slots
	game.locations[hero.location] = loc
	var first: HeroCard = hero.hand.front()
	hud.hand_view._cards[0].card_pressed.emit(hud.hand_view._cards[0])
	assert(game.phase == GameController.Phase.HERO_ACTIONS)
	var chosen: HeroCard = hero.hand.front()
	var use := game.get_actions().filter(func(a): return a.get("use_location",false))
	assert(use.size() == 1)
	game.perform(use.front())
	assert(game.pending.kind == "hand" and hud.hand_view._cards[0].interactive)
	hud.hand_view._cards[0].card_pressed.emit(hud.hand_view._cards[0])
	assert(game.storyline.back().card == chosen and hero.hand.front() == first)
	assert(game.active_hero() != hero)
	hud.show_location(loc.index)
	assert(hud._tooltip.visible)
	hud.hide_location(loc.index)
	assert(not hud._tooltip.visible)
	# Die Szene auch mit ausstehender Auswahl ohne Zyklen verlassen.
	game.damage_hero(game.active_hero(),1)
	game.process()
	assert(game.pending.kind == "discard")
	main.queue_free()
	await process_frame
	assert(game.pending.is_empty())
	print("BOARD_TEST_OK")
	quit()


func _check_holo_table(board: BoardView, game: GameController) -> void:
	var table := board._table
	var phase := game.phase
	board._process(0.8)
	assert(table.surface.get_shader_parameter("alarm") == 0.0)
	var mask: int = table.surface.get_shader_parameter("threats")
	game.phase = GameController.Phase.VILLAIN
	board.sync()
	board._process(0.2)
	var level: float = table.surface.get_shader_parameter("alarm")
	assert(level > 0.0 and level < 1.0)
	board._process(0.8)
	assert(table.surface.get_shader_parameter("alarm") == 1.0)
	assert(table.buildings.get_shader_parameter("alarm") == 1.0)
	assert(table.surface.get_shader_parameter("threats") == mask)
	game.phase = phase
	board.sync()
	board._process(0.8)
	assert(table.surface.get_shader_parameter("alarm") == 0.0)


## Bloom, haze, gloss and soft shadows go on and off together and stay off the city map.
func _check_table_light(board: BoardView) -> void:
	var table := board._table
	var shades := board.get_tree().get_nodes_in_group(BoardMesh.SHADES)
	assert(shades.size() == board.location_views.size() + 1)
	var env := board._classic
	for on: bool in [false, true]:
		WipSettings.set_enabled(WipSettings.TABLE_LIGHT, on)
		assert(env.glow_enabled == on)
		for key: String in ["bloom", "gloss", "depth"]:
			assert((table.surface.get_shader_parameter(key) > 0.0) == on, key)
		assert((table.buildings.get_shader_parameter("depth") > 0.0) == on)
		assert(shades.all(func(shade: MeshInstance3D) -> bool: return shade.visible == on))
	# Printed cards are at most 1.0 bright: they never glow and keep their exact colours.
	assert(env.glow_hdr_threshold > 1.0 and env.glow_bloom == 0.0)
	assert(env.tonemap_mode == Environment.TONE_MAPPER_LINEAR)
	board.set_park(true)
	assert(not board._world.environment.glow_enabled)
	assert(shades.all(func(shade: MeshInstance3D) -> bool: return not shade.visible))
	board.set_park(false)
	assert(board._world.environment.glow_enabled)
	assert(shades.all(func(shade: MeshInstance3D) -> bool: return shade.visible))


## The new turn's colour runs out from the figure; answers age and leave nothing behind.
func _check_table_life(board: BoardView) -> void:
	var table := board._table
	var P := BoardView.HoloTable.Pulse
	board._process(1.0)
	var from := board.location_position(3)
	table.turn(true, true, from)
	table.advance(0.1, board.location_views)
	assert(table.surface.get_shader_parameter("sweep") == 1.0 and table.buildings.get_shader_parameter("sweep") == 1.0)
	assert(table.surface.get_shader_parameter("sweep_from") == Vector2(from.x, from.z))
	# Turning back on the way keeps the front: it only runs the other way.
	table.turn(false, true)
	table.advance(0.02, board.location_views)
	assert(table.surface.get_shader_parameter("sweep") == 1.0)
	table.advance(1.0, board.location_views)
	assert(table.surface.get_shader_parameter("sweep") == 0.0 and table._alarm == 0.0)
	for i in 6:
		table.pulse(P.WAVE, from, Color.RED)
		table.advance(0.05, board.location_views)
	assert(table._pulses.size() == 4 and table._pulses.all(func(p: Vector4) -> bool: return p.w == P.WAVE))
	table.advance(2.0, board.location_views)
	assert(table.surface.get_shader_parameter("pulses").all(func(p: Vector4) -> bool: return p == Vector4.ZERO))
	# A turn banner strikes: the table shakes and answers from the banner's side.
	board.strike(true)
	assert(board.lens.shift() != Vector2.ZERO and table._pulses[0].w == P.WAVE)
	assert(board.camera.global_basis.x.dot(Vector3(table._pulses[0].x, 0, table._pulses[0].y)) > 0.0)
	board.lens.clear()
	table.advance(2.0, board.location_views)
	# A location that has just been secured gets its light, one that is threatened again none.
	var tile: LocationView = board.location_views[1]
	var secured := tile._check.visible
	tile._check.hide()
	table.advance(0.0, board.location_views)
	assert(table._pulses[0].w == P.NONE)
	tile._check.show()
	table.advance(0.0, board.location_views)
	assert(table._pulses[0].w == P.SAFE and is_equal_approx(table._pulses[0].x, tile.position.x))
	tile._check.visible = secured
	table.advance(2.0, board.location_views)
	# Without the switch everything changes at once, as before, and nothing answers.
	WipSettings.set_enabled(WipSettings.TABLE_LIFE, false)
	table.pulse(P.BEAT, from, Color.BLUE)
	table.turn(true, true, from)
	table.advance(0.2, board.location_views)
	assert(table._pulses[0] == Vector4.ZERO and table.surface.get_shader_parameter("sweep") == 0.0)
	table.turn(false, false)
	WipSettings.set_enabled(WipSettings.TABLE_LIFE, true)
	table.set_boot(0.3)
	table.advance(0.0, board.location_views)
	assert(not table.labels[0].visible and table.buildings.get_shader_parameter("boot") < 0.31)
	table.set_boot(1.0)
	table.advance(0.0, board.location_views)
	assert(table.labels[0].visible)


func _check_park(board: BoardView) -> void:
	board.set_park(false)
	var original := board.location_position(2)
	board._set_calm_focus(Vector3(22,0,-22))
	board._pitch = BoardView.PITCH_MIN
	board._process(0.5)
	board.set_traffic_enabled(true)
	board.set_park(true)
	assert(not board._table.visible and not board._table.labels[0].is_visible_in_tree())
	assert(board._park.has_node("Midtown/EmpireState"))
	assert(board.location_views[2].position.z > original.z)
	assert(board._pitch >= BoardView.PARK_PITCH_MIN)
	assert(board._focus.length() < 11.0)
	board._target_distance = BoardView.DIST_MIN
	board._process(0.5)
	board._pan_calm(Vector2(1,1),2.0)
	assert(board._calm_target.length() <= 15.21)
	var traffic = board._park.get_node("Traffic")
	var inner: Transform3D = traffic.lane_pose(0,0.0)
	var outer: Transform3D = traffic.lane_pose(1,0.0)
	traffic._process(0.1)
	for lane in 2:
		var pose: Transform3D = traffic.lane_pose(lane,traffic.running[lane])
		var start := inner if lane == 0 else outer
		var step := pose.origin-start.origin
		# The inner lane crosses the loop seam in reverse.
		assert(step.length() > 0.1 and step.length() < 0.2)
		assert(step.normalized().dot(start.basis.x) > 0.95)
	assert(inner.origin.distance_to(outer.origin) > 0.5)
	assert(inner.basis.x.dot(outer.basis.x) < -0.99)
	board.set_traffic_enabled(false)
	var frozen: Array = traffic.running.duplicate()
	traffic._process(0.5)
	assert(traffic.running == frozen and not traffic.is_processing())
	board.set_traffic_enabled(true)
	traffic._process(0.1)
	assert(traffic.running != frozen and traffic.is_processing())
	board.set_traffic_enabled(false)
	board.set_park(false)
	board.set_park(true)
	assert(not board._park.get_node("Traffic").is_processing())
	board.set_park(false)
	board.set_traffic_enabled(true)
	assert(board._table.visible and board.location_views[2].position == original)
	board.reset_camera()
	board._process(0.5)


func _check_right_pan(board: BoardView) -> void:
	for _pass in 2:
		board.reset_camera()
		board._process(0.5)
		var down := InputEventMouseButton.new()
		down.button_index = MOUSE_BUTTON_RIGHT
		down.position = Vector2(800, 450)
		down.pressed = true
		board._unhandled_input(down)
		var motion := InputEventMouseMotion.new()
		motion.position = down.position + Vector2(-120, 0)
		motion.relative = Vector2(-120, 0)
		board._unhandled_input(motion)
		assert(board._right_dragged and board._calm_target.x > 0.0)
		var yaw := board._yaw
		var pitch := board._pitch
		var first := board._calm_target
		board._process(0.1)
		board._process(0.1)
		assert(board._calm_target.is_equal_approx(first))
		motion.position += Vector2(0, 80)
		motion.relative = Vector2(0, 80)
		board._unhandled_input(motion)
		assert(board._calm_target.z < first.z)
		assert(board._yaw == yaw and board._pitch == pitch)
		down.pressed = false
		board._unhandled_input(down)
		assert(not board._right_pressed)
		board.reset_camera()
		board._process(0.5)


func _check_threat_preview(board: BoardView, hud: Hud, game: GameController) -> void:
	for i in game.locations.size():
		if not game.locations[i].has_active_threat():
			continue
		var tile: LocationView = board.location_views[i]
		var point := tile.to_global(Vector3(0, 0.09, LocationView.THREAT_Z))
		assert(board._threat_at(board.camera.unproject_position(point)) == i)
		hud.hover_threat(i)
		assert(not hud._threat_preview.visible and hud._hover_timer.time_left > 0.0)
		hud._show_hover()
		assert(hud._threat_preview.visible and not hud._tooltip.visible)
		assert(hud._threat_preview_title.text == game.locations[i].threat.name)
		if ResourceLoader.exists(game.locations[i].threat.art):
			assert(hud._threat_preview_art.texture != null)
		hud.hide_location(-1)
		assert(not hud._threat_preview.visible)
		return
	assert(false, "Expected at least one active threat")


func _check_continuous_motion(board: BoardView) -> void:
	var pawn: Puck = board.hero_pucks[0]
	var start := pawn.position
	var dest := start + Vector3(8.0, 0.0, 0.0)
	pawn.move_to(dest)
	var motion := pawn._tween
	# A repeated sync must not replace the active movement.
	pawn.move_to(dest)
	assert(pawn._tween == motion)
	for i in 4:
		# Four probes inside the 0.264 s swish, before the tween completes.
		assert(pawn.is_moving())
		motion.custom_step(0.05)
		var before := pawn.position
		pawn.move_to(dest)
		assert(pawn._tween == motion and pawn.position.is_equal_approx(before))
	while pawn.is_moving():
		motion.custom_step(0.1)
	assert(pawn.position.is_equal_approx(dest))
	pawn.move_to(start)
	var reverse := pawn._tween
	reverse.custom_step(0.1)
	var before := pawn.position
	pawn.move_to(start + Vector3(0.0, 0.0, 4.0))
	assert(pawn.position.is_equal_approx(before) and pawn._tween != reverse)
	pawn.move_to(start, false)
	assert(not pawn.is_moving() and pawn.position.is_equal_approx(start))
	await process_frame


## WIP "3D-Figuren": the few models there are take the place of the stand-ups and leave again,
## each on its spot.
func _check_models(board: BoardView, game: GameController) -> void:
	var places: Array = (board.hero_pucks + [board.villain_puck]).map(func(p: Puck) -> Vector3: return p.position)
	for models: bool in [true, false]:
		WipSettings.set_enabled(WipSettings.MODEL_PAWNS, models)
		board.sync(false)
		var figures := board.hero_pucks + [board.villain_puck]
		var actors := game.heroes + [game.villain]
		for i in actors.size():
			var p: Puck = figures[i]
			assert(p.visible and p.position.is_equal_approx(places[i]))
			assert(p.has_node("ModelRoot/PortraitStand") != models)
			assert(not models or p._model_root.get_child(0).scene_file_path == actors[i].model)
		for h: HeroState in game.heroes:
			assert(board._crisis[h.index].get_parent() == board.hero_pucks[h.index])
