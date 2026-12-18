extends SceneTree
## Repeated matches in the real scene release what they used: after the second match
## the object, resource and node counts stay where the first one left them.

const Bot := preload("res://tests/bot.gd")
const ROUNDS := 3


func _run() -> void:
	root.size = Vector2i(1600, 900)
	WipSettings.use_defaults()
	var counts: Array = []
	for round in ROUNDS:
		preload("res://tests/base_match.gd").prepare(root)
		var main: Node = load("res://scenes/main.tscn").instantiate()
		main.setup_seed = 16 + round
		root.add_child(main)
		for i in 10:
			await process_frame
		var game: GameController = main.game
		var rng := RandomNumberGenerator.new()
		rng.seed = round
		for i in 300:
			if game.game_over:
				break
			if game.waiting:
				game.resume_presentation()
				await process_frame
			elif not game.pending.is_empty():
				game.resolve_choice(0)
			elif game.get_actions().is_empty():
				await process_frame
			else:
				game.perform(Bot.choose(game, game.get_actions(), rng))
		main.queue_free()
		for i in 30:
			await process_frame
		await create_timer(1.5).timeout
		counts.append([int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])
		print("Partie %d: Objekte %d, Ressourcen %d, Knoten %d, verwaiste Knoten %d" % ([round] + counts.back()))
	var first: Array = counts[1]
	var last: Array = counts.back()
	assert(last[1] <= first[1] and last[2] <= first[2] and last[3] == 0, "resources or nodes grow per match")
	assert(last[0] - first[0] < 200, "objects grow per match: %d" % (last[0] - first[0]))
	print("REPEAT_MATCH_OK")
	quit()


func _initialize() -> void:
	_run.call_deferred()
