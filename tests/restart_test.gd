extends SceneTree
## Restarting (pause menu "NEU STARTEN", end screen "NOCHMAL SPIELEN") or returning to
## the main menu while the villain turn is still animating: the old table's playback
## must end quietly (no script error from an animation resuming outside the scene) and
## the new match must start and reach a hero turn. Several restarts in a row.

const ROUNDS := 3


func _main() -> Node:
	for child in root.get_children():
		if child.has_method("_restart_same"):
			return child
	return null


## Waits until the new table is up and plays until the villain's animation runs.
func _into_villain_animation(main: Node) -> bool:
	var game: GameController = main.game
	for i in 4000:
		if main.playback.running and game.waiting:
			return true
		if game.game_over:
			return false
		if main.hud.banner.visible:
			main.hud.banner.finish()
		if not game.is_busy():
			var actions := game.get_actions()
			var end := actions.filter(func(a: Dictionary) -> bool: return a.kind == "end_turn")
			game.perform(end[0] if not end.is_empty() else actions[0])
		elif not game.pending.is_empty():
			game.resolve_choice(0)
		await process_frame
	return false


func _run() -> void:
	root.size = Vector2i(1600, 900)
	WipSettings.use_defaults()
	preload("res://tests/base_match.gd").prepare(root)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10:
		await process_frame
	for round in ROUNDS:
		var main := _main()
		assert(main != null and main.game != null, "round %d: no match" % round)
		assert(await _into_villain_animation(main), "round %d: no villain animation" % round)
		# Mid-animation: restart (twice), then back to the menu.
		if round < ROUNDS - 1:
			main.hud.restart_requested.emit()
		else:
			main.hud.menu_requested.emit()
		for i in 30:
			await process_frame
	var menu := _main()
	assert(menu != null and menu._selection != null, "main menu did not come back")
	await create_timer(1.0).timeout
	print("RESTART_OK")
	quit()


func _initialize() -> void:
	_run.call_deferred()
