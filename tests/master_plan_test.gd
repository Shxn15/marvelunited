extends SceneTree
## Exercise the same 3D slots, deck hit targets, printed cutouts and space
## events used in a real match. No dependency on a randomly drawn plan.
var scene: Node
var game: GameController
var board: BoardView
var hud: Hud
var playback: BoardPlayback
var db := ContentDB.new()


func _initialize() -> void:
	run.call_deferred()


func _space(echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.pressed = true
	event.echo = echo
	root.push_input(event,true)
	event = InputEventKey.new()
	event.keycode = KEY_SPACE
	root.push_input(event,true)


func _start(id: String, players: int) -> void:
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.restart_villain = id
	session.restart_ids = ["iron_man","black_widow","hulk","black_panther"].slice(0,players)
	session.restart_training = true
	session.restart_location_pool = preload("res://tests/base_match.gd").original_pool()
	scene = load("res://scenes/main.tscn").instantiate()
	scene.setup_seed = 16
	root.add_child(scene)
	game = scene.game
	board = scene.board
	hud = scene.hud
	playback = scene.playback
	hud.banner.finish()
	game.scenario.training = false
	for h in game.heroes:
		h.location = 4
	for loc in game.locations:
		loc.threat = null
		loc.tokens.clear()
	game.villain.location = 0
	game.process()
	board._place_pucks(false)
	await process_frame
	await process_frame


func _play(number: int) -> void:
	var plan := MasterPlanCard.from_dict(db.villains[game.villain.id].master_plan[number-1])
	game.villain.deck.cards = [plan]
	game._add_steps([game._villain_turn,game._start_hero_turn])
	game.process()
	assert(game.waiting and hud.banner.visible)
	_space()
	assert(not hud.banner.visible and not playback.skipping)


func _until(key: String) -> void:
	for frame in 600:
		if playback.plan and playback.plan.visible and playback.plan.active == key:
			assert(not playback.skipping)
			return
		await process_frame
	assert(false, "Missing plan stage " + key)


func _finish() -> void:
	for frame in 1200:
		if not game.waiting:
			break
		await process_frame
	assert(not game.waiting and not playback.running and not playback.skipping)
	assert(not playback.plan.visible and not playback.plan.card)
	for loc in game.locations:
		var tile: LocationView = board.location_views[loc.index]
		for i in tile._tokens.size():
			var token := tile._tokens[i]
			assert(token.visible == (i < loc.tokens.size()))
			assert(is_equal_approx(token.position.y,0.086))
			assert(token.rotation.is_zero_approx() and token.scale.is_equal_approx(Vector3.ONE))
		assert(not tile._outline.visible)
	hud.banner.finish()


func _close() -> void:
	scene.queue_free()
	await process_frame
	await process_frame


func _hover(control: Control) -> void:
	var event := InputEventMouseMotion.new()
	event.position = control.get_global_rect().get_center()
	root.push_input(event,true)


func _toggle(tray: DeckTray) -> void:
	_hover(tray.toggle)
	for press in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = tray.toggle.get_global_rect().get_center()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = press
		root.push_input(click,true)
	for frame in 80:
		if not tray._slide or not tray._slide.is_valid():
			break
		await process_frame


func _fill(index: int, free := 0) -> void:
	var loc: LocationState = game.locations[index]
	while loc.free_slots() > free:
		loc.add_token(Sym.THUG)


func _decks() -> void:
	var left := hud.villain_deck
	var right := hud.hero_decks
	assert(left.slots.size() == 1 and right.slots.size() == game.heroes.size())
	assert(left.get_global_rect().end.y < 901 and left.position.x < 40)
	assert(right.get_global_rect().end.x > 1550)
	for i in right.slots.size():
		_hover(right.slots[i])
		assert(right._hovered == i and game.heroes[i].name in right.count_text(i))
		assert(str(game.heroes[i].deck.size())+" Karten" in right.count_text(i))
		assert(right.covers[i] != null)
	_hover(left.slots[0])
	assert(left._hovered == 0 and "12 Karten" in left.count_text(0))
	await _toggle(right)
	assert(not right.expanded and left.expanded and not right.slots[0].visible)
	await _toggle(left)
	assert(not left.expanded and not left.slots[0].visible)
	await _toggle(right)
	assert(right.expanded and right.slots[0].visible)


func _ultron() -> void:
	await _start("ultron",4)
	await _decks()
	_play(6)
	await _until("")
	assert(playback.plan._origin.get_center().is_equal_approx(hud.villain_deck.toggle.get_global_rect().get_center()-playback.plan.position))
	assert("0 Karten" in hud.villain_deck.count_text(0))
	_space()
	await _until("move")
	assert(not board.villain_puck.is_moving())
	assert(playback.plan.stages == ["move","center","sides"])
	assert(playback.plan._regions.size() == 1 and playback.plan.deal == 1.0)
	_space(true)
	assert(not playback.skipping)
	await _until("center")
	var center: LocationView = board.location_views[1]
	var left: LocationView = board.location_views[0]
	var right: LocationView = board.location_views[2]
	assert(playback.plan._regions.size() == 1 and "3 Zivilisten" in playback.plan.caption.text)
	assert(not center._tokens[0].visible and not left._tokens[0].visible and not right._tokens[0].visible)
	for frame in 150:
		await process_frame
		if center._tokens[0].visible:
			break
	assert(center._tokens[0].visible and center._tokens[0].position.y > 0.1)
	_space()
	await _until("sides")
	assert(playback.plan._regions.size() == 2)
	assert(center._tokens[2].visible and not left._tokens[0].visible and not right._tokens[0].visible)
	for frame in 150:
		await process_frame
		if left._tokens[0].visible:
			break
	assert(left._tokens[0].visible and right._tokens[0].visible)
	await _finish()
	assert(game.locations[1].count(Sym.CIVILIAN) == 3)
	await _toggle(hud.villain_deck)
	# Resolve a printed placement with two full locations between source and destination.
	for loc in game.locations:
		loc.tokens.clear()
	_fill(1)
	_fill(2)
	game.villain.location = 0
	game.process()
	board._place_pucks(false)
	_play(7)
	await _until("center")
	for frame in 150:
		await process_frame
		if playback.plan._title == "ÜBERLAUF":
			break
	assert(game.locations[1].name in playback.plan.caption.text and game.locations[3].name in playback.plan.caption.text)
	assert(not board.location_views[3]._tokens[0].visible)
	for frame in 200:
		await process_frame
		if board.location_views[3]._tokens[0].visible:
			break
	assert(board.location_views[3]._tokens[0].visible)
	_space()
	await _until("sides")
	_space()
	await _finish()
	assert(game.locations[3].count(Sym.THUG) >= 3)
	for loc in game.locations:
		loc.tokens.clear()
	game.process()
	_play(3)
	await _until("move")
	assert("0" in playback.plan.caption.text)
	_space()
	await _until("special")
	assert(playback.plan._regions.size() == 1 and "Krise" in playback.plan.caption.text)
	assert(game.locations.all(func(l): return l.tokens.is_empty()))
	_space()
	await _finish()
	assert(game.locations[0].count(Sym.THUG) == 1)
	# A left-hand overflow reserves the final free centre slot, even though
	# the player sees the centre group first.
	for loc in game.locations:
		loc.tokens.clear()
	_fill(0)
	_fill(1,1)
	game.villain.location = 0
	game.process()
	board._place_pucks(false)
	_play(6)
	await _until("center")
	assert("reserviert" in playback.plan.caption.text and center._glows.back().visible)
	_space()
	await _until("sides")
	assert(not center._glows.back().visible and not center._tokens.back().visible)
	_space()
	await _finish()
	assert(center._tokens.back().visible and game.locations[1].tokens.back() == Sym.CIVILIAN)
	await _impact()
	await _close()


func _impact() -> void:
	var h := game.active_hero()
	var loc: LocationState = game.locations[h.location]
	game.perform({"kind":"play","index":0})
	game.turn.pool = {Sym.ATTACK:1}
	loc.tokens = [Sym.THUG]
	game.process()
	board.reset_camera()
	board._process(0.5)
	var camera := board.camera.global_transform
	var seen := []
	# The blow in ink and smoke; holo_hit_test looks at the one in light.
	WipSettings.set_enabled(WipSettings.HOLO_HIT, false)
	game.perform({"kind":"attack_thug","slot":0})
	for frame in 200:
		await process_frame
		assert(board.camera.global_transform.is_equal_approx(camera))
		for child in hud._root.get_children():
			if child is ComicImpact and not child.kind in seen:
				seen.append(child.kind)
		if not game.waiting and not game.flow_open:
			break
	WipSettings.set_enabled(WipSettings.HOLO_HIT, true)
	assert(seen.has(ComicImpact.Kind.STRIKE) and seen.has(ComicImpact.Kind.LAND))
	await create_timer(0.70).timeout
	assert(not hud._root.get_children().any(func(node): return node is ComicImpact))


func _overflow(id: String, players: int) -> void:
	await _start(id,players)
	_fill(0)
	_fill(1)
	game.process()
	_play(6)
	await _until("bam")
	assert(playback.plan._regions.size() == 1)
	assert(game.crisis_tokens.is_empty() and game.villain.plot_value == 0)
	await _until("center")
	assert(playback.plan.stages == ["move","bam","center","sides"])
	await _until("sides")
	if id == "red_skull":
		assert(board._core.plot_cube.position.is_equal_approx(board._core.plot_positions[4]))
	else:
		assert(board.location_views[1]._crisis_count.text == "×2")
		assert(not board.location_views[0]._crisis.visible)
	_space()
	await _finish()
	assert(game.locations[2].count(Sym.CIVILIAN) == 1)
	if id == "red_skull":
		assert(game.villain.plot_value == 5)
		assert(board._core.plot_cube.position.is_equal_approx(board._core.plot_positions[5]))
	else:
		assert(game.crisis_tokens[game.locations[0]] == 1 and game.crisis_tokens[game.locations[1]] == 2)
		assert(hud._plot.text == "KRISEN  ×3")
	await _close()


func run() -> void:
	db.load_all()
	root.size = Vector2i(1600,900)
	Engine.time_scale = 6.0
	await _ultron()
	await _overflow("red_skull",2)
	await _overflow("taskmaster",3)
	print("MASTER_PLAN_TEST_OK")
	quit()
