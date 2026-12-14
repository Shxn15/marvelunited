extends SceneTree
## Exercise real board and HUD nodes, including dynamic threats and plan counters.
const Fixture := preload("res://tests/base_match.gd")
const Cases := preload("res://tests/expansion_villains_test.gd")
var scene: Node
var g: GameController
var board: BoardView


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
	assert(false, "Wiedergabe hängt bei " + g.villain.name)


func _run() -> void:
	Engine.time_scale = 8
	for id in Cases.IDS:
		Fixture.prepare(root)
		var session: ReleaseSessionService = root.get_node("ReleaseSession")
		session.restart_villain = id
		session.restart_training = true
		scene = load("res://scenes/main.tscn").instantiate()
		scene.setup_seed = 16
		root.add_child(scene)
		g = scene.game
		board = scene.board
		await _settle()
		assert(g.villain.id == id and board.villain_puck._model_root != null, id)
		assert(board._core.insert.get_surface_override_material(0).albedo_texture.resource_path == g.villain.dashboard)
		var data: Dictionary = g.db.villains[id]
		match id:
			"kingpin":
				for loc in g.locations:
					var marker = board.location_views[loc.index]._plan
					assert(marker.visible and marker.material_override.albedo_texture.resource_path == data.plan_tokens[loc.plan_number])
				g.villain.deck.cards.push_front(MasterPlanCard.from_dict(data.master_plan[6]))
			"green_goblin":
				assert(board.location_views.all(func(t): return not t.threat_card))
				g.locations[g.villain.location].tokens = [Sym.CIVILIAN]
				g._villain_special(MasterPlanCard.from_dict(data.master_plan[4]))
				g.process()
				await _settle()
				assert(board._core.scenario_token.visible)
				g.active_hero().location = g.villain.location
				g.perform({"kind":"play","index":0})
				g.turn.pool = {Sym.HEROIC:2}
				g.perform({"kind":"free_hostage"})
				await _settle()
				assert(not board._core.scenario_token.visible and g.rescued_total == 1)
			"kang":
				g.villain.deck.cards.push_front(MasterPlanCard.from_dict(data.master_plan[6]))
			"carnage", "dormammu":
				g.advance_plot(2)
				g.process()
				await _settle()
				assert(board._core.plot_cube.position.is_equal_approx(board._core.plot_positions[2]))
			"killmonger":
				g.locations[0].tokens.clear()
				g.add_crisis(g.locations[0], 2)
				g.process()
				await _settle()
				assert(board.location_views[0]._blocks.size() == 2)
		g._add_steps([g._villain_turn, g._start_hero_turn])
		g.process()
		await _settle()
		match id:
			"kingpin":
				assert(not board.location_views[g.villain.location]._plan.visible)
				assert(board._core.scenario_token.visible and board._core.scenario_count.text == "×1")
			"green_goblin":
				assert(board.location_views.any(func(t): return t.threat_card and t.threat_card.visible))
			"hela":
				assert(board.villain_puck.visible and not g.villain.in_play)
			"kang":
				assert(not board.villain_puck.visible)
			"modok":
				assert(g.villain.location == g.villain.hero_start)
		print("BOARD_OK ", id)
		scene.queue_free()
		await process_frame
		await process_frame
	print("EXPANSION_VILLAIN_UI_OK")
	quit()
