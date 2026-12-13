extends SceneTree
## Startet die Hauptszene, spielt optional ein paar Bot-Zuege und speichert einen Screenshot.
## Aufruf: godot --script res://tests/screenshot.gd -- <ausgabe.png> [zuege] [camera|log|board|heroes|villain|dashboard] [seed]

var _frames := 0
var _out := "user://screenshot.png"
var _turns := 0
var _main: Node
var _camera_test := false
var _log_test := false
var _inspect := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_turns = int(args[1])
	if args.size() > 2:
		_camera_test = args[2] == "camera"
		_log_test = args[2] == "log"
		_inspect = args[2]
	_main = load("res://scenes/main.tscn").instantiate()
	_main.animate_turns = false
	if args.size() > 3:
		_main.setup_seed = int(args[3])
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 4:
		_main.hud.banner.finish()
	if _frames == 5 and _turns > 0:
		var game: GameController = _main.game
		var steps := 0
		while steps < _turns * 6 and not game.game_over:
			steps += 1
			if not game.pending.is_empty():
				game.resolve_choice(0)
				continue
			var acts := game.get_actions()
			var pick: Dictionary = acts[0]
			for a in acts:
				if a["kind"] in ["attack_thug", "rescue", "threat", "attack_villain"]:
					pick = a
					break
			game.perform(pick)
	if _frames == 6:
		_main.hud.banner.finish()
	if _frames == 6 and _camera_test:
		var board = _main.board
		board._yaw = 0.7
		board._pitch = 50.0
		board._target_distance = 9.0
	if _frames == 6 and _log_test:
		_main.hud._summary.button_pressed = true
		_main.hud._log_button.button_pressed = true
	if _frames == 6 and _inspect in ["heroes", "villain"]:
		var actor = _main.game.villain if _inspect == "villain" else _main.game.active_hero()
		_main.board.inspect_location(actor.location)
	if _frames == 6 and _inspect == "dashboard":
		_main.board.inspect_location(BoardView.DASHBOARD)
	if _frames == 70:
		var img := root.get_texture().get_image()
		img.save_png(_out)
		print("Screenshot gespeichert: ", _out)
		return true
	return false
