extends SceneTree
## Use the real selection, HUD, board, playback and report. Never write a
## finished match to the user's history in this fixture.
const Show := preload("res://scripts/view/deadpool/chaos_show.gd")


func _initialize() -> void:
	_run.call_deferred()


func _frames(n := 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1600, 900)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _frames()
	var s: Node = scene._selection
	scene.animate_turns = false
	scene.setup_seed = 19
	var menu: Control = s.get_node("MainMenu")
	# Wait for the shared preview cache before loading the same actor textures
	# again in the campaign and board. Never destroy the menu mid-request.
	for i in 800:
		if s._previews.group_ready("actor") and s._previews.group_ready("location"):
			break
		await process_frame
	menu._campaigns()
	var campaign: Control = menu.get_node("CampaignScreen")
	await create_timer(0.7).timeout
	assert(campaign._page.find_children("*", "Button", true, false).size() == 9)
	campaign._page.find_child("Later",true,false).pressed.emit()
	await create_timer(0.5).timeout
	assert(campaign._strip.scroll_horizontal == 768)
	campaign._page.find_child("DeadpoolStart",true,false).pressed.emit()
	await create_timer(0.45).timeout
	assert(s._mode == "score" and s._villain == "deadpool")
	s._set_count(3)
	s._selected = ["deadpool_hero","lady_deadpool","bob_hero"]
	s._refresh()
	assert(s.can_launch() and not s.foe_open() and s.launch_words() == "SPIELEN")
	s.screen.open_board(SelectionScreen.Board.RULES)
	var chaos: Array = s.screen.rules._tiles.filter(func(tile: RuleTile) -> bool: return tile.rule == "deadpool_chaos")
	chaos[0].toggled.emit(1)
	assert(s.challenges().deadpool_chaos and chaos[0].level == 1)
	s._show_foe_page()
	await _frames(8)
	var g: GameController = scene.game
	var hud: Hud = scene.hud
	assert(g.villain.id == "deadpool" and g.chaos.enabled and g.heroes.size() == 3)
	assert(scene.board._core.insert.mesh.surface_get_array_len(0) == 12)
	assert(scene.board._core.insert.get_node("Total").text == str(g.points()))
	for i in 200:
		if g.pending.is_empty():
			break
		g.resolve_choice(0)
	assert(not g.game_over and g.pending.is_empty())
	var strip: Control = hud.score_view
	assert(strip.visible and strip.total.text == str(g.points()))
	assert(strip.get_global_rect().end.x <= hud._root.size.x)
	assert(strip.position.y > Hud.TOP_H)
	g.rescued_total += 1
	hud.refresh()
	g.defeated_total += 1
	hud.refresh()
	assert(strip.change.text == "+2" and not g.waiting)
	g.score.eliminated += 1
	hud.refresh()
	assert(strip.change.text == "-10" and strip.rank.text == g.score_rank())
	await create_timer(0.88).timeout
	assert(not strip.change.visible)
	var loc := g.chaos.tile.index
	assert(scene.board.location_views[loc].get_node("ChaosPawn").visible)
	var h := g.active_hero()
	g.chaos.pile = [19, 3]
	g.chaos.choose_two(g, h)
	hud.refresh()
	assert(hud.decision.visible and not hud._decision.visible)
	assert(hud.decision.has_node("ChaosCard0") and hud.decision.has_node("ChaosCard1"))
	hud.decision.get_node("ChaosCard0").pressed.emit()
	await _frames()
	assert(g.pending.is_empty() and not hud.decision.visible)
	g.villain.behaviour._ouch(g, h)
	hud.refresh()
	assert(hud.decision.visible and g.pending.kind == "ouch")
	g.pending = {}
	g.villain.behaviour.replace_eliminated(g, h)
	hud.refresh()
	assert(hud.decision.visible and g.pending.kind == "reinforce")
	g.pending = {}
	hud.refresh()
	var start := {"kind":"chaos_setup","location":loc,"art":g.db.chaos.challenge,"message":g.locations[loc].name}
	await Show.play(scene.playback, start)
	var c: Dictionary = g.db.chaos.cards[0]
	await Show.play(scene.playback, {"kind":"chaos","title":c.name,"steps":2,"location":loc,"name":g.locations[loc].name,"message":c.text,"art":c.art})
	await Show.play(scene.playback, {"kind":"regenerate","location":loc,"count":1})
	await _frames()
	assert(not hud._root.has_node("ComicInsert"))
	g.rescued_total = 60
	g.game_over = true
	g.game_over_reason = "Test"
	hud.refresh()
	await create_timer(1.42).timeout
	assert(hud._overlay.visible and hud._overlay.find_child("ScoreFinal", true, false) != null)
	var number: Label = hud._overlay.find_child("FinalPoints", true, false)
	assert(number.text == str(g.points()) and hud._overlay.next_button.visible)
	scene.queue_free()
	await _frames()
	print("DEADPOOL_UI_OK")
	quit()
