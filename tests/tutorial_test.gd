extends SceneTree
## The interactive tutorial from the main menu: every step stages its situation,
## waits for the explained action and the match ends with the win over Ultron.

const Setup := preload("res://scripts/core/tutorial_setup.gd")
const Coach := preload("res://scripts/view/tutorial/tutorial_coach.gd")

var main: Node


func _frames(n := 3) -> void:
	for i in n:
		await process_frame


## Waits until the match and the coach are idle (animations included).
func _idle(coach: Control, seconds := 90.0) -> void:
	var until := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < until:
		# A finished match always counts as busy; only its animations matter then.
		if (main.game.game_over and not main.game.waiting) or (not main.game.is_busy() and coach._pending.is_empty() and coach._advance_at < 0.0):
			return
		if not main.game.pending.is_empty() and not main.game.waiting:
			main.game.resolve_choice(0)
		main.hud.banner.finish()
		await process_frame


func _act(kind: String) -> bool:
	for a in main.game.get_actions():
		if a.kind == kind:
			main.game.perform(a)
			return true
	return false


func _run() -> void:
	root.size = Vector2i(1600, 900)
	WipSettings.use_defaults()
	# Animations run in real time; the walk through only needs them to finish.
	Engine.time_scale = 6.0
	var data := Setup.data()
	var steps: Array = data.steps
	assert(steps.size() >= 10 and Coach.load_steps().size() == steps.size())
	for step in steps:
		assert(str(step.wait) in ["next", "play", "move", "attack_thug", "end_turn", "rescue", "win"])
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames()
	main._selection.get_node("MainMenu").start_tutorial()
	await _frames(8)
	var game: GameController = main.game
	assert(game != null and game.tutorial_mode() and game.training_mode())
	assert(game.villain.id == "ultron" and game.heroes.map(func(h: HeroState) -> String: return h.id) == data.heroes)
	assert(main.hud.training_room == null and main.hud.tutorial != null)
	var coach: Control = main.hud.tutorial
	var seen := []
	while not coach._done:
		await _idle(coach)
		if coach._done:
			break
		var step: Dictionary = steps[coach.index]
		seen.append(step.id)
		assert(coach._panel.visible and coach._title.text == step.title)
		match str(step.wait):
			"next":
				assert(coach._next.visible)
				coach._next.pressed.emit()
			"play":
				var hand: Array = game.active_hero().hand
				var pick := 0
				for i in hand.size():
					if hand[i].id in ["captain_america_02", "iron_man_07"]:
						pick = i
				game.perform({"kind": "play", "index": pick})
			"win":
				if not (game.villain.health == 1 and game.can_damage_villain()):
					print("FEHLT win ", game.villain.health, " ", game.log_lines.slice(-8))
					quit(1)
					return
				assert(_act("attack_villain"))
			_:
				if not _act(str(step.wait)):
					print("FEHLT ", step.id, " ", game.log_lines.slice(-8))
					quit(1)
					return
		await _frames(2)
	await _idle(coach)
	assert(seen.size() == steps.size(), str(seen))
	assert(game.game_over and game.won and main.hud._overlay.visible)
	assert(game.missions_completed >= 2)
	main.queue_free()
	await _frames()
	print("TUTORIAL_OK")
	quit()


func _initialize() -> void:
	_run.call_deferred()
