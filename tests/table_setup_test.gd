extends "res://tests/wip_scene.gd"
## WIP improvement 20 "Spielaufbau zum Start" (TableSetup): order, fall, bounce and shadows
## of the pieces; banner and first turn wait; afterwards every piece, the hand and the
## camera are exactly where a match without it has them. A skip loses no click. Only fresh
## matches lay out their table, none with the switch off, and the rules never notice.
## godot --headless --path . --script res://tests/table_setup_test.gd
const STEP := 0.02
const SKIM := 20.0
const SAVE := "user://table_setup_test.save"

var _setup: TableSetup


## A match with the real playback. Its clocks stand still: the frames after loading are long,
## and nothing may move on before it is measured. _advance() runs the set-up.
func _begin(laid_out := true, villain := "ultron", training := false) -> void:
	_load(laid_out, villain, training)
	hud.banner.set_process(false)
	if _setup != null:
		_setup.set_process(false)
	await _frames(3)


## The same before its first frame, with running clocks.
func _load(laid_out := true, villain := "ultron", training := false) -> void:
	Fixture.prepare(root)
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.restart_villain = villain
	session.restart_training = training
	_take(load("res://scenes/main.tscn").instantiate(), laid_out)


func _take(scene: Node, laid_out: bool) -> void:
	main = scene
	main.animate_setup = laid_out
	main.setup_seed = 16
	root.add_child(main)
	hud = main.hud
	board = main.board
	g = main.game
	_setup = main.playback.opening if main.playback != null else null


## Runs the clock by itself, without frames in between.
func _advance(until: float, each := Callable()) -> void:
	_setup._loading = 0
	while not _setup._over and _setup._time < until:
		_setup._process(STEP)
		if each.is_valid() and not _setup._over:
			each.call()


func _frames(count := 3) -> void:
	for i in count:
		await process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = pressed
		root.push_input(key, true)


func _on_screen(node: Node3D) -> Vector2:
	return board.camera.unproject_position(node.global_position)


## Places of all pieces and their parts, the shadows and the camera.
func _table() -> Dictionary:
	var found := {}
	var pieces: Array = [board._core] + board.location_views + board.figures()
	for i in pieces.size():
		var parts: Array = [pieces[i]] + pieces[i].find_children("*", "Node3D", true, false)
		for j in parts.size():
			var part: Node3D = parts[j]
			var at := part.global_transform
			var numbers := [at.origin, at.basis.x, at.basis.y, at.basis.z, Vector3(float(part.visible), 0, 0)]
			var ink := (part as MeshInstance3D).material_override as ShaderMaterial if part is MeshInstance3D else null
			if ink != null and ink.shader == TableSetup.CONTACT:
				var half: Vector2 = ink.get_shader_parameter("half_size")
				numbers.append(Vector3(half.x, half.y, ink.get_shader_parameter("falloff")))
				numbers.append(Vector3(ink.get_shader_parameter("strength"), 0, 0))
			found["piece %d part %d" % [i, j]] = numbers
	var eye := board.camera.global_transform
	found["camera"] = [eye.origin, eye.basis.x, eye.basis.y, eye.basis.z]
	return found


func _same(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		printerr("%d instead of %d parts" % [a.size(), b.size()])
		return false
	for key: String in a:
		var fits: bool = b.has(key) and a[key].size() == b[key].size()
		for i in a[key].size() if fits else 0:
			fits = fits and (a[key][i] as Vector3).distance_to(b[key][i]) < 0.001
		if not fits:
			printerr("%s: %s / %s" % [key, a[key], b.get(key)])
			return false
	return true


## The hand lies still at its place and takes the mouse again.
func _hand_ready() -> bool:
	var hand := hud.hand_view
	return not hand.offset_transform_enabled and hand.offset_transform_position == Vector2.ZERO \
		and hand.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_INHERITED


func _over() -> bool:
	return not is_instance_valid(main.playback.opening) and hud._root.get_node_or_null("TableSetup") == null \
		and not hud.laying_out and not hud.banner.parked \
		and not board.get_children().any(func(node: Node) -> bool: return node is ShockWave)


## Locations round the ring, markers on each of them, heroes, villain, hand; then the turn.
func _check_course(villain: String, rest: Dictionary) -> void:
	await _begin(true, villain)
	assert(_setup != null and g.waiting and not hud.banner.visible and hud.banner.busy())
	assert(hud.hand_view._shown_cards == g.active_hero().hand and not hud.hand_view._shown_cards.is_empty())
	assert(hud.hand_view.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED)
	for piece in _setup._pieces:
		var at := piece.node.global_position
		assert(board.camera.is_position_behind(at) or board.camera.unproject_position(at).y < 0.0, "in sight too early")
	var log_before := g.log_lines.duplicate()
	var last := {}
	var speed := {}
	var touched := {}
	var shadows := {}
	var hand_way: Array[float] = [INF]
	var eye := board.camera.global_position
	var walked: Array[float] = [0.0]
	_advance(INF, func() -> void:
		assert(not hud.banner.visible and g.waiting and not main.playback.events.is_empty())
		board._process(0.0)
		walked[0] = maxf(walked[0], eye.distance_to(board.camera.global_position))
		var crashed := false
		for piece in _setup._pieces:
			var up := piece.node.position.y - piece.rest.origin.y
			var fell: float = last.get(piece, up) - up
			last[piece] = up
			if not piece.down:
				# Faster and faster until it touches down.
				assert(fell >= float(speed.get(piece, 0.0)) - 0.001)
				speed[piece] = fell
			else:
				if not touched.has(piece):
					touched[piece] = _setup._time
				assert(up >= -0.001 and up < 0.05 * piece.from + TableSetup.THUMP, "it bounces only lightly")
			crashed = crashed or piece.heavy and piece.down
			for shade in piece.shades:
				# Wide and soft high above the ground, small and sharp at the end.
				var soft: float = shade.ink.get_shader_parameter("falloff")
				var dark: float = shade.ink.get_shader_parameter("strength")
				if shadows.has(shade) and not piece.down:
					assert(soft <= shadows[shade][0] + 0.001 and dark >= shadows[shade][1] - 0.001)
				shadows[shade] = [soft, dark]
		assert(crashed or is_zero_approx(board.lens._jolt), "only the villain shakes the picture")
		var down: float = hud.hand_view.offset_transform_position.y
		assert(down <= hand_way[0])
		hand_way[0] = down)
	assert(touched.size() == _setup._pieces.size())
	# The camera only comes a little closer.
	assert(walked[0] > 0.03 * eye.length() and walked[0] < 0.08 * eye.length())
	var tiles: Array[float] = []
	var heroes: Array[float] = []
	var guards: Array[float] = []
	var crash := 0.0
	var drops := {}
	for piece in _setup._pieces:
		var at: float = touched[piece]
		if piece.node is LocationView:
			assert(tiles.size() == (piece.node as LocationView).index and (tiles.is_empty() or at > tiles.back()))
			tiles.append(at)
		elif piece.pawn == null and piece.node != board._core:
			assert(at > tiles[(piece.node.get_parent() as LocationView).index], "no marker before its location")
			drops[snappedf(at, STEP)] = true
		elif piece.heavy:
			assert(crash == 0.0)
			crash = at
		elif piece.pawn in board.hero_pucks:
			heroes.append(at)
		elif piece.pawn != null:
			guards.append(at)
	assert(tiles.size() == board.location_views.size() and heroes.size() == g.heroes.size() and drops.size() >= 5)
	assert(heroes.min() > tiles.max() and crash > heroes.max() and crash > guards.reduce(maxf, 0.0))
	assert(crash == touched.values().max() and crash > drops.keys().max(), "the villain ends it")
	# All of it stands already, but the turn only begins after this input event.
	assert(_setup._over and not hud.banner.visible and g.waiting and g.log_lines == log_before)
	await _frames(1)
	assert(_over() and hud.banner.visible and _hand_ready() and hud.banner._actor == g.villain.id)
	await _frames(2)
	assert(_same(_table(), rest))
	# The banner takes the hand along, then the villain has his turn.
	await _finish_turn()


func _finish_turn() -> void:
	hud.banner.set_process(true)
	Engine.time_scale = SKIM
	await _settle()
	Engine.time_scale = 1.0


## `aufbau_dauer` is the time from the first piece to the banner.
func _check_length() -> void:
	for seconds: float in [3.0, 1.5]:
		TableSetup.studio_profile.aufbau_dauer = seconds
		await _begin()
		var steps := [0]
		var dark := [0]
		_advance(INF, func() -> void:
			if _setup._time > 0.0:
				steps[0] += 1
				return
			# The holo table starts up in blue; no piece falls before the most of it shines.
			dark[0] += 1
			assert(board._table._alarm == 0.0 and board._table._boot <= TableSetup.BOOTED + 0.02))
		assert(absf(dark[0] * STEP - TableSetup.BOOTED * TableSetup.studio_profile.tisch_hochfahren) <= 2.0 * STEP)
		assert(board._table._boot == 1.0 and board._table._target == 1.0, "complete, and the villain's turn")
		assert(absf((steps[0] + 1) * STEP - seconds) <= 2.0 * STEP)
		await _stop()
	TableSetup.studio_profile.aufbau_dauer = 3.0
	# Real frames: the clock starts after the first long ones and swallows no stutter.
	# What was pressed while it loaded (a double click on "SPIELEN") does not skip it.
	_load()
	_click(_on_screen(board.location_views[1]))
	_key(KEY_SPACE)
	main.playback.skip_step()
	await process_frame
	assert(not _setup._over and _setup._time == 0.0 and _setup._boot_time == 0.0)
	await _frames(3)
	assert(_setup._boot_time > 0.0 and _setup._boot_time <= 0.05 * 3)


## Every way to skip: everything at its place, the banner still to come, nothing else hit.
func _check_skip(rest: Dictionary) -> void:
	for way in ["click", "slow click", "card", "right", "space", "escape", "phone", "change"]:
		await _begin()
		# In the middle of the rain, or with the figures and the hand on their way.
		_advance(2.4 if way in ["card", "space", "change"] else 1.3)
		assert(not _setup._over)
		var spot := _on_screen(board.location_views[1])
		match way:
			"click":
				_click(spot)
			"slow click":
				await _press(spot, MOUSE_BUTTON_LEFT, 3)
			"card":
				_click(hud.hand_view._cards[0].get_global_rect().get_center())
			"right":
				await _press(spot, MOUSE_BUTTON_RIGHT, 1)
			"space":
				_key(KEY_SPACE)
			"escape":
				_key(KEY_ESCAPE)
			"phone":
				main.playback.skip_step()
			"change":
				g.changed.emit()
		assert(not is_instance_valid(_setup) or _setup._over, way)
		await _frames(3)
		assert(_over() and hud.banner.visible and _hand_ready(), way)
		assert(not is_instance_valid(hud.pause_menu) and g.journal.is_empty() and g.waiting, way)
		assert(not board.moving and not board._pressing and not board._right_pressed, way)
		assert(_same(_table(), rest), way)
		await _stop()


func _press(pos: Vector2, button: MouseButton, held: int) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = pos
		root.push_input(event, true)
		if pressed:
			await _frames(held)


## A click on a button of the HUD skips and is not lost; wheel and other keys do nothing.
## The first turn does not begin behind the window that was opened.
func _check_buttons() -> void:
	await _begin()
	_advance(1.3)
	await _press(_on_screen(board.location_views[1]), MOUSE_BUTTON_WHEEL_UP, 0)
	_key(KEY_W)
	assert(not _setup._over)
	# Like every real click it is held for some frames; the button acts when it is let go.
	await _press(hud._settings_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, 4)
	assert(_setup._over and is_instance_valid(hud.pause_menu))
	await _frames(3)
	assert(is_instance_valid(hud.pause_menu) and hud.covered() and not hud.banner.visible and g.waiting)
	_key(KEY_ESCAPE)
	await _frames(3)
	assert(_over() and _hand_ready() and hud.banner.visible)
	await _stop()
	# The rule book (F1) leaves the table to itself, but the banner waits as well.
	await _begin()
	_advance(1.3)
	_key(KEY_F1)
	assert(not _setup._over and hud.covered())
	_advance(INF)
	await _frames(3)
	assert(_setup._over and hud.banner.parked and not hud.banner.visible)
	hud.open_rules().close()
	await _frames(3)
	assert(_over() and hud.banner.visible)
	await _stop()


## A hero begins (training): the same course, then his banner, then he may play.
func _check_hero_first() -> void:
	await _begin(true, "ultron", true)
	assert(_setup != null and g.phase == GameController.Phase.HERO_PLAY and not g.waiting)
	assert(hud.hand_view._cards.size() == g.active_hero().hand.size() and not hud.banner.visible)
	var drawn: Array = g.turn.get("drawn_cards", [])
	_advance(2.8)
	_click(hud.hand_view._cards[0].get_global_rect().get_center())
	await _frames(3)
	assert(_over() and _hand_ready() and hud.banner.visible and hud.banner._actor == g.active_hero().id)
	assert(g.journal.is_empty() and hud.hand_view._shown_cards == g.active_hero().hand)
	assert(drawn.is_empty() or not hud.hand_view._pending_draws.is_empty(), "drawn once the banner has gone")
	hud.banner.finish()
	Engine.time_scale = SKIM
	await create_timer(1.5).timeout
	Engine.time_scale = 1.0
	await _play_card(0)
	assert(g.journal.size() == 1 and g.phase != GameController.Phase.HERO_PLAY)
	await _stop()


## Off: the table is ready at once and the banner comes with the first frame, as before.
func _check_off() -> Dictionary:
	WipSettings.set_enabled(WipSettings.TABLE_SETUP, false)
	_load()
	assert(_setup == null and _over() and hud.banner.visible and hud.hand_view._cards.is_empty())
	await _stop()
	await _begin()
	assert(_setup == null and hud.banner.visible)
	var rest := _table()
	WipSettings.set_enabled(WipSettings.TABLE_SETUP, true)
	return rest


## A resumed match, a replay and the tutorial begin with their table.
func _check_only_fresh() -> void:
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	var paths := [session.save_path, session.autosave_path]
	session.save_path = SAVE
	session.autosave_path = SAVE.replace(".save", "_auto.save")
	assert(main._save_game().ok)
	var watch := {"seed": g.initial_seed, "scenario": g.scenario.duplicate(true), "journal": [], "position": 0}
	await _stop()
	for start in ["resume", "watch"]:
		if start == "resume":
			session.resume_requested = true
		else:
			session.watch = watch
		_take(load("res://scenes/main.tscn").instantiate(), true)
		assert(session.resume_error.is_empty() and g != null, session.resume_error)
		assert(_setup == null and _over(), start)
		await _frames(3)
		session.watch = {}
		await _stop()
	for path in [session.save_path, session.autosave_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	session.save_path = paths[0]
	session.autosave_path = paths[1]
	main = load("res://scenes/main.tscn").instantiate()
	main.animate_setup = true
	root.add_child(main)
	await _frames()
	main._selection.get_node("MainMenu").start_tutorial()
	await _frames(8)
	assert(main.game.tutorial_mode() and main.playback.opening == null)
	hud = main.hud
	board = main.board
	assert(_over())
	await _stop()


func run() -> void:
	root.size = Vector2i(1600, 900)
	WipSettings.use_defaults()
	assert(WipSettings.enabled(WipSettings.TABLE_SETUP))
	var rest: Dictionary = await _check_off()
	await _finish_turn()
	var log_without := g.log_lines.duplicate()
	await _stop()
	await _check_course("ultron", rest)
	assert(g.log_lines == log_without and g.journal.is_empty(), "the rules never notice")
	await _check_only_fresh()
	await _check_length()
	await _stop()
	await _check_skip(rest)
	await _check_buttons()
	await _check_hero_first()
	# A whole gang: the last of them crashes for all.
	await _begin(false, "sinister_six")
	rest = _table()
	await _stop()
	await _check_course("sinister_six", rest)
	await _stop()
	# Leaving in the middle of it.
	await _begin()
	_advance(2.6)
	await _stop()
	await _frames()
	print("TABLE_SETUP_OK")
	quit()
