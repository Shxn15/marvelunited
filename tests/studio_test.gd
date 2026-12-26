extends SceneTree
## Exercise real previews and validate the runtime end of the editor debugger channel.
static var studio_profile := preload("res://design/studio.tres")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var receiver := root.get_node("StudioReceiver")
	var original: float = studio_profile.sichtfeld
	var ambient: float = studio_profile.umgebungslicht
	assert(not receiver._capture("other", [{}]))
	assert(not receiver._capture("preview", ["invalid"]))
	for name in ["menu", "heroes", "villains", "board", "card", "plan", "impact", "bam"]:
		var scene = load("res://editor_previews/" + name + ".tscn").instantiate()
		root.add_child(scene)
		await process_frame
		await process_frame
		match name:
			"menu":
				assert(scene.selection.get_node("MainMenu").visible)
			"heroes":
				assert(scene.selection.screen.visible and not scene.selection._choosing_foe)
			"villains":
				assert(scene.selection.screen.visible and scene.selection._choosing_foe)
			"board":
				assert(scene.board.location_views.size() == 6)
				assert(receiver._capture("preview", [{"sichtfeld": 35.0, "umgebungslicht": 9, "script": null}]))
				assert(is_equal_approx(scene.board.camera.fov, 35.0))
				assert(is_equal_approx(scene.board._world.environment.ambient_light_energy, 2.0))
				assert(receiver._capture("preview", [{}]))
				assert(is_equal_approx(scene.board.camera.fov, original))
				assert(is_equal_approx(scene.board._world.environment.ambient_light_energy, ambient))
			"card":
				scene._repeat()
				assert(scene.flights.busy())
				var card: FlightLayer.Flight = scene.flights._flights.back()
				assert(card.paper is PlayedCard and card.duration == scene.studio_profile.ausspielen_dauer)
				scene.flights.finish_all()
				assert(scene.storyline.strip_numbered(scene.board.game.storyline.size()).modulate.a == 1.0)
				WipSettings.set_enabled(WipSettings.STORY_PLAY, false)
				scene._repeat()
				assert(scene.flights._flights.back().texture != null)
				WipSettings.set_enabled(WipSettings.STORY_PLAY, true)
			"plan":
				assert(scene.plan.visible and scene.plan.thrown and scene.plan.deal < 1.0)
				# A short interval does not throw a second card on top of the first.
				scene._repeat()
				assert(scene.plan.get_children().filter(func(node: Node) -> bool: return node is PlanSlam).size() == 1)
				while scene.plan.thrown:
					await process_frame
				assert(scene.plan.deal == 1.0)
				WipSettings.set_enabled(WipSettings.PLAN_SLAM, false)
				scene._repeat()
				assert(scene.plan.deal < 1.0 and not scene.plan.thrown)
				WipSettings.set_enabled(WipSettings.PLAN_SLAM, true)
			"impact", "bam":
				scene._repeat()
				assert(scene.flights.get_child(0) is ComicImpact)
		scene.queue_free()
		await process_frame
	print("STUDIO_OK")
	quit()
