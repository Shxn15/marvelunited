extends SceneTree
## Exercise the same scene, menu, master-plan playback and HUD as the build.
const Campaign := preload("res://scripts/core/gauntlet.gd")
var scene
var g: GameController


func _initialize() -> void:
	_run.call_deferred()


func _settle() -> void:
	for frame in 900:
		await process_frame
		if scene.hud.banner.visible:
			scene.hud.banner.finish()
		if g.waiting:
			scene.playback.skipping = true
		elif not g.pending.is_empty():
			g.resolve_choice(0)
		else:
			assert(not scene.playback.running)
			return
	assert(false, "Wiedergabe hängt")


func _run() -> void:
	Engine.time_scale = 6.0
	root.size = Vector2i(1600, 900)
	var session := root.get_node("ReleaseSession") as ReleaseSessionService
	for final_game in [false, true]:
		session.next_gauntlet = {"opponents":Campaign.CHILDREN.duplicate() if final_game else ["ebony_maw"],
			"team":["iron_man","black_widow"], "stones":["stone_time","stone_space"],"unlocked":[1,2]}
		scene = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		scene.setup_seed = 88
		var menu = scene._selection
		assert(not menu.list_of("villain").has("thanos") and menu.list_of("villain").has("ebony_maw"))
		menu._open_gauntlet()
		await process_frame
		var modal = menu.get_node("GauntletMenu")
		assert(not modal.begin.disabled and modal.locked == final_game)
		assert(modal.choice == modal.candidates[0])
		assert(modal.candidates[0] == ("thanos" if final_game else "black_dwarf"))
		modal.begin.pressed.emit()
		for frame in 10:
			await process_frame
			if scene.game != null:
				break
		g = scene.game
		assert(g.gauntlet.enabled and g.gauntlet.finale == final_game)
		await _settle()
		var ui = scene.hud.gauntlet_view
		assert(ui.glove.stones.size() == 6 and ui.glove.get_mask() == 36)
		ui.toggle.pressed.emit()
		assert(ui.details.visible)
		await process_frame
		assert(ui.details.get_global_rect().end.x <= 1600)
		assert(ui.miniature.get_global_rect().position.x > 1300)
		ui.toggle.pressed.emit()
		if not final_game:
			for p in g.gauntlet.powers:
				g.gauntlet.challenge = p
				ui.details.show()
				ui.refresh()
				await process_frame
			ui.details.hide()
			var gem: MasterPlanCard = g.villain.deck.cards.filter(g.gauntlet.marker)[0]
			g.villain.deck.cards = [gem, MasterPlanCard.from_dict(g.db.villains.black_dwarf.master_plan[7])]
			g._add_steps([g._villain_turn, g._start_hero_turn])
			g.process()
			assert(ui.closeup.visible == false and g.waiting)
			await _settle()
			assert(g.gauntlet.stones.size() == 3 and ui.glove.get_mask() == g.gauntlet.mask())
			assert(not ui.closeup.visible and g.storyline.size() == 2)
			assert(scene.hud.dock.visible and not g.game_over)
		else:
			g.gauntlet.random_cards = false
			g._knock_out(g.active_hero())
			g._start_hero_turn()
			var id: String = g.pending.options[0].value
			g.resolve_choice(0)
			g.resolve_choice(2)
			await _settle()
			assert(scene.board.hero_pucks[0].display_name == g.db.heroes[id].name)
			assert(g.heroes[0].hand.size() == 4 and scene.board.hero_pucks[0].visible)
			assert(scene.hud.hero_decks._actors[0].id == id)
		scene.queue_free()
		await process_frame
		await process_frame
	session.next_gauntlet.clear()
	print("GAUNTLET_UI_OK")
	quit()
