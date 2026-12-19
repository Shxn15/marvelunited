extends SceneTree
## Echter Start über die Auswahl, die Leertaste und zwei Entscheidungstypen.
var scene: Node
var g: GameController
var playback: BoardPlayback


func _initialize() -> void:
	run.call_deferred()


func _click(control: Control, button := MOUSE_BUTTON_LEFT) -> void:
	_click_at(control.get_global_rect().get_center(), button)


func _click_at(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var movement := InputEventMouseMotion.new()
	movement.position = pos
	root.push_input(movement, true)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = pos
		event.pressed = pressed
		root.push_input(event,true)


func _space(echo := false) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.echo = echo
	key.pressed = true
	root.push_input(key,true)
	key = InputEventKey.new()
	key.keycode = KEY_SPACE
	root.push_input(key,true)


func _finish() -> void:
	for i in 480:
		if not g.waiting:
			break
		await process_frame
	assert(not g.waiting and not playback.running and not playback.skipping)


func _wait_for_board() -> void:
	# The selection renders its loading state before creating the match.
	for frame in 8:
		if scene.game != null:
			return
		await process_frame
	assert(scene.game != null)


func run() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var menu = scene._selection
	# The main menu covers the selection until SPIELEN is chosen.
	menu.get_node("MainMenu")._play()
	menu.get_node("MainMenu").hide()
	preload("res://tests/base_match.gd").select(menu)
	await process_frame
	await process_frame
	assert(menu._play.disabled and menu._foe_ids.size() >= 18 and menu._foes.size() <= 84)
	assert(menu._hero_page.visible and not menu._foe_page.visible and menu._next.disabled)
	# The roster outgrew one screen: search brings each hero into view.
	for hero in ["Iron Man", "Black Widow"]:
		menu._hero_search.text = hero
		menu._apply_hero_filters()
		await process_frame
		_click(menu._tiles[hero.to_snake_case()])
	menu._hero_search.text = ""
	menu._apply_hero_filters()
	await process_frame
	# Two-step selection: the villain page follows the hero page.
	assert(not menu._next.disabled)
	_click(menu._next)
	await process_frame
	assert(menu._choosing_foe and menu._foe_page.visible and not menu._hero_page.visible)
	menu._foe_search.text = "Red Skull"
	menu._apply_foe_filters()
	await process_frame
	_click(menu._foes.red_skull)
	assert(not menu._play.disabled and menu._villain == "red_skull")
	menu._foe_search.text = "Taskmaster"
	menu._apply_foe_filters()
	await process_frame
	_click(menu._foes.taskmaster, MOUSE_BUTTON_RIGHT)
	await process_frame
	assert(menu._page.get_child_count() == 12)
	for tab in [1,2]:
		menu._show_page(menu._db.villains.taskmaster,tab,false)
		await process_frame
		assert(menu._page.get_child_count() == (6 if tab == 1 else 1))
	menu._close_gallery()
	await process_frame
	menu._foe_search.text = "Kingpin"
	menu._apply_foe_filters()
	await process_frame
	_click(menu._foes.kingpin, MOUSE_BUTTON_RIGHT)
	await process_frame
	menu._show_page(menu._db.villains.kingpin, 3, false)
	for frame in 10:
		await process_frame
	assert(menu._page.get_child_count() == 9)
	for child in menu._page.get_children():
		if child is TextureRect:
			assert(child.texture != null)
	menu._close_gallery()
	await process_frame
	var data: Dictionary = menu._db.villains.red_skull
	scene.setup_seed = 16
	_click(menu._play)
	await _wait_for_board()
	g = scene.game
	playback = scene.playback
	assert(g.villain.id == "red_skull" and g.heroes[0].id == "iron_man")
	assert(g.waiting and scene.hud.banner.visible and not playback.skipping)
	_space()
	assert(not playback.skipping and not scene.hud.banner.visible)
	await process_frame
	await process_frame
	assert(playback.plan.visible and playback.plan.deal < 1.0)
	_space()
	assert(playback.skipping)
	for frame in 6:
		await process_frame
		if playback.plan.active == "move":
			break
	assert(playback.plan.active == "move" and not playback.skipping)
	assert(playback.plan.deal == 1.0 and playback.plan._regions.size() == 1)
	_space(true)
	assert(not playback.skipping)
	_space()
	assert(playback.skipping)
	Engine.time_scale = 10
	await _finish()
	assert(g.phase == GameController.Phase.HERO_PLAY and g.pending.is_empty())
	var dash: MissionDashboard = scene.board._core
	assert(g.villain.plot_value == 2 and dash.plot_positions.size() == 21)
	assert(dash.plot_cube.position.is_equal_approx(dash.plot_positions[2]))
	scene.hud.banner.finish()
	# Crossbones erzwingt eine Entscheidung während eines weiteren Schurkenzugs.
	for loc in g.locations:
		loc.threat = null
	var home: LocationState = g.locations[g.active_hero().location]
	home.threat = ThreatCard.from_dict(data.threats[4])
	g.villain.location = (home.index + 2) % 6
	g.villain.deck.cards = [MasterPlanCard.from_dict(data.master_plan[4])]
	g._add_steps([g._villain_turn,g._start_hero_turn])
	g.process()
	_space()
	assert(not scene.hud.banner.visible and not playback.skipping)
	await _finish()
	await process_frame
	await process_frame
	assert(g.pending.kind == "option" and scene.hud._decision.visible)
	assert(scene.hud._actions_box.get_child_count() == 3)
	assert(scene.hud._actions_box.get_parent().size.y > 60)
	assert(playback.plan.visible and playback.plan.paused)
	assert(scene.hud._decision.position.x > playback.plan.get_global_rect().end.x)
	_space(true)
	_space()
	assert(g.pending.kind == "option" and not playback.skipping)
	_click(scene.hud._actions_box.get_child(0))
	assert(g.waiting and not playback.skipping)
	_space()
	await _finish()
	assert(g.pending.kind == "discard" and g.pending.chooser == g.heroes[0])
	_space(true)
	assert(g.pending.kind == "discard")
	while not g.pending.is_empty():
		g.resolve_choice(0)
		await _finish()
	assert(g.phase == GameController.Phase.HERO_PLAY)
	scene.hud.banner.finish()
	g.advance_plot(30)
	g.process()
	await _finish()
	assert(g.game_over and dash.plot_cube.position.is_equal_approx(dash.plot_positions[20]))
	assert(scene.hud._overlay.visible)
	scene.queue_free()
	await process_frame
	await process_frame
	await _taskmaster()
	print("VILLAIN_UI_TEST_OK")
	quit()


func _taskmaster() -> void:
	Engine.time_scale = 1
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var menu = scene._selection
	# The main menu covers the selection until SPIELEN is chosen.
	menu.get_node("MainMenu")._play()
	menu.get_node("MainMenu").hide()
	preload("res://tests/base_match.gd").select(menu)
	menu._toggle("iron_man")
	menu._toggle("black_widow")
	menu._show_foe_page()
	menu._choose_villain("taskmaster")
	scene.animate_turns = false
	scene.setup_seed = 16
	menu._launch()
	await _wait_for_board()
	# Exercise the crisis marker hit test on the park map.
	scene.board.set_park(true)
	scene.hud.banner.finish()
	g = scene.game
	assert(g.villain.id == "taskmaster" and not scene.board._core.plot_cube)
	var base: LocationState = g.locations[g.active_hero().location]
	var view: LocationView = scene.board.location_views[base.index]
	g.perform({"kind":"play","index":1})
	base.tokens.clear()
	g.crisis_tokens.clear()
	g.add_crisis(base)
	g.villain_damageable = true
	g.turn.pool = {Sym.HEROIC:1,Sym.ATTACK:1}
	g.process()
	await process_frame
	await process_frame
	assert(view._crisis.visible and view._crisis_glow.visible and not g.can_damage_villain())
	_click_at(scene.board.camera.unproject_position(view._crisis.global_position))
	await process_frame
	await process_frame
	var choices: VBoxContainer = scene.hud.dock._choices
	assert(choices.get_child_count() == 2)
	_click(choices.get_child(1))
	assert(g.can_damage_villain() and not view._crisis.visible)
	assert(g.remaining(Sym.HEROIC) == 0 and g.remaining(Sym.ATTACK) == 1)
	scene.queue_free()
	await process_frame
	await process_frame
