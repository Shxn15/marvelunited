extends SceneTree
## Both entries use the campaign menu, the actual HUD and the 3D board.
const Arrival := preload("res://scripts/view/horsemen/arrival.gd")


func _initialize() -> void:
	_run.call_deferred()


func _wait_frames(n := 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	for prelude in [true,false]:
		root.size = Vector2i(1280,720) if prelude else Vector2i(1920,1080)
		var scene: Node = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		await _wait_frames()
		scene.animate_turns = false
		scene.setup_seed = 781
		var s: Node = scene._selection
		for i in 800:
			if s._previews.group_ready("actor") and s._previews.group_ready("location"):
				break
			await process_frame
		var menu := s.get_node("MainMenu")
		menu._campaigns()
		var campaign: Control = menu.get_node("CampaignScreen")
		await create_timer(0.82).timeout
		# The fifth card lies behind the arrow.
		campaign._page.find_child("Later",true,false).pressed.emit()
		await create_timer(0.5).timeout
		var start: Button = campaign._page.find_child("Prelude" if prelude else "Survival",true,false)
		assert(start and start.is_visible_in_tree() and start.get_global_rect().end.x <= root.get_visible_rect().end.x+1)
		start.pressed.emit()
		await create_timer(0.45).timeout
		assert(s._mode == ("prelude" if prelude else "survival"))
		s._set_count(3)
		s._selected = ["apocalypse_hero","lady_deadpool","deadpool_hero"]
		s._refresh()
		s._show_foe_page()
		await _wait_frames(10)
		var g: GameController = scene.game
		for i in 60:
			if g.pending.is_empty():
				break
			g.resolve_choice(0)
		scene.hud.refresh()
		scene.board.sync(false)
		var tracker: Control = scene.hud.horsemen_view
		assert(tracker.visible and tracker.position.y > Hud.TOP_H)
		assert(tracker.get_global_rect().end.x <= scene.hud._root.size.x)
		if prelude:
			assert(g.prelude and g.missions.is_empty() and scene.board._core.focus.visible)
			assert(scene.board.villain_puck.display_name == g.villain.name)
			var stage: Dictionary = g.prelude.stages[g.prelude.current]
			await Arrival.play(scene.playback, {"kind":"rider_enter","stage":g.prelude.current,"title":stage.name,"message":g.prelude.goal(),"art":stage.back})
			for i in 4:
				if not g.game_over:
					g.prelude._pass_on(g, i%2 == 0)
			scene.board.sync(false)
			scene.hud.refresh()
			await _wait_frames(5)
			assert(scene.hud._overlay.next_button.text.begins_with("ZUM FINALE"))
		else:
			assert(g.riders and scene.board.rider_pucks.size() == 4)
			assert(scene.board._core.plot_positions.size() == 17 and not scene.board._core.health.visible)
			var src: int = g.riders.pawns.war
			g.riders.pawns.war = (src+1)%6
			await Arrival.play(scene.playback,{"kind":"rider_move","id":"war","from":src,"steps":1})
			await Arrival.hit(scene.playback,{"id":"war","health":2,"cleared":false})
			g.riders.hit(g,"war",g.riders.pawns.war,5)
			scene.board.sync(false)
			assert(not scene.board.rider_pucks.war.visible)
			g.riders._resurrect(g,"war")
			scene.board.sync(false)
			assert(scene.board.rider_pucks.war.visible)
			g.perform({"kind":"play","index":0})
			g.missions_completed = 1
			scene.hud.refresh()
			var exchange: Button = scene.hud._end_actions.get_node("ExchangeLocation")
			assert(exchange.is_visible_in_tree())
			exchange.pressed.emit()
			assert(g.pending.options.size() > 10)
			g.resolve_choice(0)
			scene.board.sync(false)
			assert(g.locations[3].id != "starlight_citadel")
		g.abandon()
		scene.queue_free()
		await _wait_frames()
	print("HORSEMEN_UI_OK")
	quit()
