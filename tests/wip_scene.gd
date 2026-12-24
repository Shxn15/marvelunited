extends SceneTree
## Shared scene and helpers of the WIP tests (wip_features_test, wip_flow_test): start
## and stop a match, clicks and keys, waiting for the playback, and the check against
## broken kerning pairs of the bundled typeface.

const Fixture := preload("res://tests/base_match.gd")
const HudText := preload("res://scripts/view/hud_text.gd")

var main: Node
var hud: Hud
var board: BoardView
var g: GameController


func _initialize() -> void:
	run.call_deferred()


## Each test script runs its checks here.
func run() -> void:
	pass


func _click(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion, true)
	for pressed in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = pressed
		button.position = pos
		root.push_input(button, true)

func _start(seed_value := 16, solo_team: Array = []) -> void:
	Fixture.prepare(root)
	if not solo_team.is_empty():
		root.get_node("ReleaseSession").restart_ids = solo_team.duplicate()
		root.get_node("ReleaseSession").restart_solo = true
	main = load("res://scenes/main.tscn").instantiate()
	main.animate_turns = false
	main.setup_seed = seed_value
	root.add_child(main)
	hud = main.hud
	board = main.board
	g = main.game
	await process_frame
	await process_frame
	hud.banner.finish()

func _stop() -> void:
	main.queue_free()
	await process_frame

## The bundled HUD typeface carries broken kerning pairs (e.g. "Wä", "aß") that tear a line
## apart; no text of the game may show them (TableStyle switches them off).
func _readable(text: String) -> bool:
	var font: Font = TableStyle.body_font
	for i in text.length() - 1:
		var pair := font.get_string_size(text.substr(i, 2), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		var apart := font.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x \
			+ font.get_string_size(text[i + 1], HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		if absf(pair - apart) > 15.0:
			printerr("Broken kerning pair '%s' in: %s" % [text.substr(i, 2), text])
			return false
	return true

func _discard(hero: HeroState, amount: int) -> void:
	g.damage_hero(hero, amount)
	g.process()
	await process_frame

func _play_card(index: int) -> void:
	var card: CardView = hud.hand_view._cards[index]
	_click(card.get_global_rect().get_center() + Vector2(0, 40))
	await process_frame

func _hover(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion, true)
	await process_frame

## Turns the clock of all flights on. Their first two frames count little (FlightLayer.FIRST),
## so these pass before.
func _fly(seconds: float) -> void:
	for step: float in [0.0, 0.0, seconds]:
		hud.flights._process(step)

func _end_button() -> Button:
	return hud._end_actions.get_child(-1)

func _undo_button() -> Button:
	return hud._end_actions.get_node_or_null("UndoButton")

func _ctrl_z() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_Z
	key.ctrl_pressed = true
	key.pressed = true
	root.push_input(key, true)
	await process_frame

## A match with the real playback (paced), like the game; time runs faster.
func _start_paced(villain := "ultron") -> void:
	Fixture.prepare(root)
	root.get_node("ReleaseSession").restart_villain = villain
	main = load("res://scenes/main.tscn").instantiate()
	main.setup_seed = 16
	root.add_child(main)
	hud = main.hud
	board = main.board
	g = main.game
	await _settle()

## Until everything is shown, also what runs along with the game (ActionFlow).
func _settle() -> void:
	for frame in 900:
		if not g.waiting and not g.flow_open:
			break
		await process_frame
	assert(not g.waiting and not g.flow_open)
	hud.banner.finish()

func _callout() -> OverflowCallout:
	for child in hud._root.get_children():
		if child is OverflowCallout:
			return child
	return null
