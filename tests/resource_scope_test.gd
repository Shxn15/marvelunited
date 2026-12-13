extends SceneTree
## Fresh process: a roster is metadata, not a preloaded texture collection.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var idle_card := "res://assets/heroes/ant_man/cards/01.webp"
	var idle_turn := "res://assets/heroes/iron_man/turn.webp"
	var idle_model := "res://assets/heroes/iron_man/model.glb"
	for path in [idle_card,idle_turn,idle_model]:
		assert(ResourceLoader.exists(path))
		assert(not ResourceLoader.has_cached(path), path)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var menu = scene._selection
	menu.set_process(false)
	assert(scene.game == null)
	for path in [idle_card,idle_turn,idle_model]:
		assert(not ResourceLoader.has_cached(path), path)
	var db: ContentDB = menu._db
	db.scenario["villain"] = "ultron"
	db.scenario["training"] = true
	scene.animate_turns = false
	scene.setup_seed = 42
	scene._start_game(["captain_america","hulk"],db)
	await process_frame
	await process_frame
	assert(scene.game.heroes.size() == 2)
	assert(scene.board.hero_pucks.size() == 2)
	assert(scene.game.locations.size() == 6 and scene.board.location_views.size() == 6)
	for path in [idle_card,idle_turn,idle_model]:
		assert(not ResourceLoader.has_cached(path), path)
	for loc in db.locations.values():
		var selected := false
		for active in scene.game.locations:
			if active.id == loc.id:
				selected = true
				break
		var path: String = loc.get("texture","")
		if not selected and not path.is_empty():
			assert(not ResourceLoader.has_cached(path), path)
	PerformanceTrace.record("scope_test",0,{"heroes": 2,"locations": 6})
	scene.queue_free()
	await process_frame
	print("RESOURCE_SCOPE_OK")
	quit()
