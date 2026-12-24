extends "res://tests/wip_scene.gd"
## Dev Tools of the training room at a real table with the real playback: a button of the page
## shows its window or event, the training match is the same again afterwards and the page is
## back; a test can be ended early at any moment, and the end screen leads back to the training.
## godot --headless --path . --script res://tests/dev_stage_test.gd

const DevPage := preload("res://scripts/view/training/training_dev_page.gd")
const DevStage := preload("res://scripts/view/training/dev_stage.gd")

var room: TrainingRoom
var stage: DevStage


func run() -> void:
	WipSettings.use_defaults()
	Engine.time_scale = 8.0
	seed(7)
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	Fixture.prepare(root)
	session.restart_training = true
	main = load("res://scenes/main.tscn").instantiate()
	main.setup_seed = 16
	root.add_child(main)
	hud = main.hud
	board = main.board
	g = main.game
	await _settle()
	room = hud.training_room
	stage = hud.get_node("DevStage")
	await _check_page()
	await _check_choices()
	await _check_events()
	await _check_end_screen()
	await _check_stops()
	await _stop()
	Engine.time_scale = 1.0
	print("DEV_STAGE_OK")
	quit(0)


func _button(kind: String) -> Button:
	return room.find_child("Dev_" + kind, true, false)


## Opens the page and presses the button of `kind`.
func _press(kind: String) -> void:
	room.open(g.heroes.size() + 3)
	await process_frame
	var button := _button(kind)
	assert(button != null and not button.disabled, kind)
	button.pressed.emit()
	assert(room.testing and room.launcher.text == "TEST BEENDEN", kind)


func _until(done: Callable, what: String) -> void:
	for frame in 4000:
		if done.call():
			return
		await process_frame
	assert(false, "waited in vain: " + what)


## Everything the player can see of the match, and the match itself.
func _table() -> String:
	var figures := board.figures().map(func(p: Puck) -> String: return "%s %s %s" % [p.global_position.snapped(Vector3.ONE * 0.01), p.rotation.snapped(Vector3.ONE * 0.01), p.visible])
	var tiles := board.location_views.map(func(tile: LocationView) -> int: return tile._tokens.size())
	return str([figures, tiles, hud.hand_view._shown_cards.map(func(c: HeroCard) -> String: return c.name), hash(StateCodec.encode(g)),
		g.journal.size(), g.log_lines.size(), hud._decision.visible, hud.decision.visible, hud.crisis_stage.open, hud._overlay.visible, board.villain_gone, hud.banner.visible])


func _check_back(before: String, kind: String) -> void:
	await _until(func() -> bool: return not room.testing, kind + " to end")
	assert(room.visible and room.tab == g.heroes.size() + 3 and room.launcher.text == "TRAININGSRAUM", kind)
	assert(hud.hand_view._cards.all(func(c: CardView) -> bool: return c.visible and c.arrival == null and not c.dealing), "the hand lies still")
	await process_frame
	assert(_table() == before, "%s left a trace:\n%s\n%s" % [kind, before, _table()])
	assert(not hud.has_node("EndTurnWarning") and not hud.end_bubble.is_open() and not hud.end_bubble.only_shown and not hud._overlay.way_back.is_valid() and not hud.end_screen_waits)


func _check_page() -> void:
	room.open(g.heroes.size() + 3)
	await process_frame
	assert(DevPage.LABELS.keys() == Rehearsal.CHOICES + Rehearsal.EVENTS, "every kind has its button")
	for kind: String in DevPage.LABELS:
		var button := _button(kind)
		assert(button != null and not button.disabled and not button.tooltip_text.is_empty(), kind)
		assert(_readable(button.text) and _readable(button.tooltip_text))
	# What cannot be shown says why.
	g.heroes[1].ko = true
	g.changed.emit()
	await process_frame
	await process_frame
	assert(_button("hero").disabled and _button("hero").tooltip_text == Rehearsal.blocked(g, "hero"))
	g.heroes[1].ko = false
	g.changed.emit()
	await process_frame


func _check_choices() -> void:
	var before := _table()
	for kind: String in Rehearsal.CHOICES:
		await _press(kind)
		assert(not room.visible or room._fade.is_valid(), "the window makes way")
		if kind == "end_turn":
			# The second click ends the test, not the turn.
			await _until(func() -> bool: return hud.end_bubble.is_open(), kind)
			hud.end_bubble._since -= EndTurnBubble.SETTLE
			_end_button().pressed.emit()
			assert(not hud.end_bubble.is_open() and g.phase == GameController.Phase.HERO_ACTIONS)
		else:
			await _until(func() -> bool: return not g.pending.is_empty() and not g.waiting, kind)
			assert(stage.step == DevStage.Step.SHOW)
			while not g.pending.is_empty():
				hud.choose_option(0)
				await _until(func() -> bool: return not g.waiting and (hud.exchange._selected < 0 or not hud.exchange.visible), kind + " to answer")
				await process_frame
		await _check_back(before, kind)


func _check_events() -> void:
	var before := _table()
	for kind: String in ["hero_banner", "villain_banner", "bam", "overflow", "knock_out", "mission", "final_blow"]:
		await _press(kind)
		match kind:
			"hero_banner", "villain_banner":
				await _until(func() -> bool: return hud.banner.visible, kind)
			"final_blow":
				await _until(func() -> bool: return main.playback.finale, kind)
				await _until(func() -> bool: return board.villain_gone, kind)
				assert(not hud._overlay.visible, "the end screen stays away")
			_:
				await _until(func() -> bool: return main.playback.running, kind)
		while room.testing and g.pending.is_empty():
			await process_frame
		while not g.pending.is_empty():
			hud.choose_option(0)
			await _until(func() -> bool: return not g.waiting, kind)
		await _check_back(before, kind)


func _check_end_screen() -> void:
	var before := _table()
	for kind: String in ["win", "loss"]:
		await _press(kind)
		await _until(func() -> bool: return hud._overlay.visible and hud._overlay.next_button != null and is_instance_valid(hud._overlay.next_button), kind)
		assert(hud._overlay.next_button.text.begins_with("ZURÜCK ZUM TRAINING"))
		assert(not (hud._overlay.find_child("MainMenu", true, false) as Control).visible)
		hud._overlay.next_button.pressed.emit()
		await _check_back(before, kind)


## The launcher (or T) ends a test while a question waits, a banner flies or the villain acts.
func _check_stops() -> void:
	var before := _table()
	for kind: String in Rehearsal.CHOICES + Rehearsal.EVENTS:
		await _press(kind)
		for frame in 3 + randi() % 30:
			await process_frame
		if room.testing:
			room.launcher.pressed.emit()
		await _check_back(before, kind + " (stopped)")
	# A normal move afterwards.
	assert(g.phase == GameController.Phase.HERO_PLAY and not g.is_busy())
	room.close()
	await _play_card(0)
	await _settle()
	assert(g.phase == GameController.Phase.HERO_ACTIONS and g.journal.size() == 1)
