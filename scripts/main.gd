extends Node
## Einstiegspunkt: verbindet Regel-Engine (GameController) mit Brett und HUD.
## Hot-Seat: Die Helden werden abwechselnd am selben Rechner gespielt.

@onready var board: BoardView = $Board
@onready var hud: Hud = $HUD

var game: GameController
var animate_turns := true
var playback: BoardPlayback
var setup_seed := 0  # 0 = zufällig, feste Werte für reproduzierbare Screenshots
var _selection: CanvasLayer


func _ready() -> void:
	var start_ms := Time.get_ticks_msec()
	var db := ContentDB.new()
	db.load_all()
	print("CONTENT_DB_MS ", Time.get_ticks_msec() - start_ms)
	if animate_turns and setup_seed == 0:
		var music = get_node_or_null("/root/MusicManager")
		if music != null:
			music.stop_map()
		_selection = preload("res://scripts/view/hero_selection.gd").new()
		add_child(_selection)
		_selection.setup(db, _start_game.bind(db))
	else:
		_start_game(db.scenario.get("heroes", []), db)


func _start_game(ids: Array, db: ContentDB) -> void:
	var start_ms := Time.get_ticks_msec()
	if _selection != null:
		_selection.queue_free()
		_selection = null
	db.scenario["heroes"] = ids.duplicate()
	game = GameController.new()
	playback = BoardPlayback.new()
	add_child(playback)
	playback.game = game
	playback.board = board
	playback.hud = hud
	game.paced = animate_turns
	game.presentation.connect(playback.enqueue)
	game.turn_started.connect(playback.on_turn)
	hud.listen(game)
	game.setup(db, setup_seed)  # mischt alle Decks, spielt den ersten Schurkenzug
	board.setup(game)
	hud.setup()
	var music = get_node_or_null("/root/MusicManager")
	if music != null and DisplayServer.get_name() != "headless":
		music.set_map(str(db.scenario.get("map", "Standard")))
	game.changed.connect(_refresh)
	board.location_clicked.connect(_on_location_clicked)
	board.location_hovered.connect(hud.hover_location)
	board.location_unhovered.connect(hud.hide_location)
	var m := hud.screen_margins()
	board.screen_margin_left = m["left"]
	board.screen_margin_right = m["right"]
	board.screen_margin_top = m["top"]
	board.screen_margin_bottom = m["bottom"]
	hud.camera_mode_changed.connect(board.set_camera_mode)
	board.set_camera_mode(hud.calm_camera)
	hud.dock.move_requested.connect(board.select_move)
	board.move_mode_changed.connect(hud.dock.set_moving)
	board.threat_clicked.connect(hud.dock.show_choices)
	hud.inspect_requested.connect(board.inspect_location)
	hud.restart_requested.connect(func(): get_tree().reload_current_scene())
	_refresh()
	print("BOARD_SETUP_MS ", Time.get_ticks_msec() - start_ms)


func _refresh() -> void:
	board.sync()
	hud.refresh()
	playback.prepare()


func _on_location_clicked(index: int) -> void:
	# Offene Ortswahl?
	if game.pending.get("kind", "") == "location":
		var opts: Array = game.pending["options"]
		for i in opts.size():
			if int(opts[i]["value"]) == index:
				game.resolve_choice(i)
				return
		return
	# Aktivierte Bewegung oder abgelegte Figur
	for a in game.get_actions():
		if a["kind"] == "move" and int(a["to"]) == index:
			a.use_wild = board.move_with_wild
			game.perform(a)
			return


func _exit_tree() -> void:
	if game:
		game.abandon()
