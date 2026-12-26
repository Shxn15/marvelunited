extends SceneTree
## Use the real campaign route, Godot board meshes and animation queue.
var scene: Node
var g: GameController


func _initialize() -> void:
	_run.call_deferred()


func _frames(count := 3) -> void:
	for i in count:
		await process_frame


func _settle() -> void:
	for frame in 1000:
		if scene.hud.banner.visible:
			scene.hud.banner.finish()
		if g.waiting:
			assert(g.get_actions().is_empty())
			await process_frame
		elif not g.pending.is_empty():
			g.resolve_choice(0)
		else:
			assert(not scene.playback.running and scene.playback.events.is_empty())
			return
	assert(false, "Playback never handed back control")


func _run() -> void:
	root.size = Vector2i(1600,900)
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _frames()
	scene.setup_seed = 781
	scene.animate_turns = false
	var s: Node = scene._selection
	var menu: Node = s.get_node("MainMenu")
	menu._campaigns()
	var campaign: Control = menu.get_node("CampaignScreen")
	campaign.find_child("NimrodStart",true,false).pressed.emit()
	await create_timer(0.55).timeout
	assert(s._mode == "days_of_future_past" and s._villain == "nimrod")
	# The level of the hunter, and its printed card.
	s.screen.open_board(SelectionScreen.Board.RULES)
	var rules: RulesBoard = s.screen.rules
	var hunter: RuleTile = rules._tiles.filter(func(tile: RuleTile) -> bool: return tile.rule == "sentinel")[0]
	for i in [3,2,1,0,3]:
		hunter.toggled.emit(i)
		assert(s.challenges().sentinel == i and hunter.level == i and RulesBoard.active(s.challenges()) == int(i > 0))
	hunter.print_wanted.emit()
	assert(is_instance_valid(rules._print) and rules.put_away() and not rules.put_away())
	s.screen.close_board()
	s._set_count(3)
	s._selected = ["logan","cyclops","mystique_hero"]
	s._refresh()
	s._show_foe_page()
	await _frames(8)
	g = scene.game
	var board: BoardView = scene.board
	var hud: Hud = scene.hud
	var dashboard: Node = board._core
	var tracker: Node = hud.sentinel_view
	await _settle()
	assert(g.sentinels.challenge == 0 and g.hunting() and g.missions.is_empty())
	assert(not hud.villain_deck.visible and not board.villain_puck.visible)
	assert(dashboard.insert.mesh.get_surface_count() == 2 and dashboard.plot_positions.size() == 16)
	assert(dashboard.stacks.size() == 3 and dashboard.health.text == "10")
	assert(dashboard.markers.size() == 3 and dashboard.markers[0].visible)
	var u: VillainCompanion = g.sentinels.units[0]
	var pawn: Puck = board.companion_pucks[u.id]
	assert(pawn.scale.x > board.hero_pucks.front().scale.x * 1.5)
	assert(tracker.rows[u.id].button.disabled and tracker.rows[u.id].status.text.contains("Logan"))
	hud.show_location(0)
	assert(hud._tooltip.visible)
	tracker.enlarge.pressed.emit()
	assert(not hud._tooltip.visible)
	assert(tracker.reader.find_children("*","Polygon2D",true,false).size() == 4)
	tracker.reader.pressed.emit()
	assert(tracker.reader == null)
	tracker.read.pressed.emit()
	assert(tracker.reader.visible)
	# What is below the mouse then may close it once more.
	tracker.reader.hidden.connect(tracker._close)
	var closed: Control = tracker.reader
	tracker._close()
	assert(tracker.reader == null and closed.is_queued_for_deletion())
	Engine.time_scale = 15
	g.paced = true
	var events := []
	g.presentation.connect(func(e: Dictionary) -> void: events.append(e.kind))
	g.perform({"kind":"play","index":0})
	await _settle()
	g.perform({"kind":"end_turn","use_location":false})
	await _settle()
	assert(g.current_hero == 1 and g.villain.plot_value == 1 and u.location != g.sentinels.origin)
	assert("sentinel_move" in events and "reveal" not in events)
	# Exercise the HUD attack button, last target removal and boss entry.
	for i in [1,2]:
		g.sentinels.units[i].health = 0
		g.sentinels.targets.erase(i)
	u.health = 1
	var hero := g.active_hero()
	hero.location = u.location
	hero.hand[0] = HeroCard.from_dict(g.db.heroes.logan.deck[3],hero.id)
	g.perform({"kind":"play","index":0})
	await _settle()
	g.turn.pool[Sym.ATTACK] = 1
	scene._refresh()
	var button: Button = tracker.rows[u.id].button
	assert(not button.disabled)
	button.pressed.emit()
	assert(hud.dock._flyout.visible and hud.dock._choices.get_child_count() == 1)
	hud.dock._choices.get_child(0).pressed.emit()
	await _settle()
	assert(g.hunting() and not dashboard.markers[0].visible and not pawn.visible)
	g.perform({"kind":"end_turn","use_location":false})
	assert(g.waiting and board.villain_puck.visible)
	assert(board.villain_puck.position.distance_to(board.location_position(g.sentinels.origin)) < 1)
	await _settle()
	assert(g.villain.deck.size() == 11 and hud.villain_deck.visible and events.count("reveal") == 1)
	assert(tracker.title.text == "NIMROD" and not tracker.enlarge.visible)
	assert(g.phase == GameController.Phase.HERO_PLAY)
	scene.queue_free()
	await _frames()
	print("FUTURE_PAST_UI_OK")
	quit()
