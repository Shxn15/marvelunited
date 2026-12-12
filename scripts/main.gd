extends Node
## Einstiegspunkt: verbindet Regel-Engine (GameController) mit Brett und HUD.
## Hot-Seat: Die Helden werden abwechselnd am selben Rechner gespielt.

@onready var board: BoardView = $Board
@onready var hud: Hud = $HUD

var game: GameController


func _ready() -> void:
	get_viewport().physics_object_picking = true
	var db := ContentDB.new()
	db.load_all()
	game = GameController.new()
	game.setup(db)  # mischt alle Decks, spielt den ersten Schurkenzug
	board.setup(game)
	hud.setup(game)
	game.changed.connect(_refresh)
	board.location_clicked.connect(_on_location_clicked)
	board.location_hovered.connect(hud.show_location)
	board.location_unhovered.connect(hud.hide_location)
	var m := hud.screen_margins()
	board.screen_margin_left = m["left"]
	board.screen_margin_right = m["right"]
	board.screen_margin_top = m["top"]
	board.screen_margin_bottom = m["bottom"]
	hud.restart_requested.connect(func(): get_tree().reload_current_scene())
	_refresh()


func _refresh() -> void:
	board.sync()
	hud.refresh()


func _on_location_clicked(index: int) -> void:
	# Offene Ortswahl?
	if game.pending.get("kind", "") == "location":
		var opts: Array = game.pending["options"]
		for i in opts.size():
			if int(opts[i]["value"]) == index:
				game.resolve_choice(i)
				return
		return
	# Bewegung per Klick
	for a in game.get_actions():
		if a["kind"] == "move" and int(a["to"]) == index:
			game.perform(a)
			return
