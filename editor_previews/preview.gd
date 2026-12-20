extends Node
## Separate read-only match fixture, never a Main session or a saved game.
enum Area { MENU, HEROES, VILLAINS, BOARD, CARD, IMPACT, BAM }
static var studio_profile := preload("res://design/studio.tres")
const Selection := preload("res://scripts/view/hero_selection.gd")
@export_enum("Hauptmenü", "Helden", "Schurken", "Tisch", "Kartenflug", "Angriff", "BAM!") var bereich: int
@export_range(1, 9999) var startwert := 26
@export var stadt := false
@export_range(1.0, 6.0, 0.1) var intervall := 2.2
@export var akzent := Color("#ffc848")
var board: BoardView
var selection: CanvasLayer
var flights: FlightLayer


func _ready() -> void:
	var db := ContentDB.new()
	db.load_all()
	if bereich <= Area.VILLAINS:
		selection = Selection.new()
		add_child(selection)
		selection.setup(db, _back)
		if bereich != Area.MENU:
			selection.get_node("MainMenu")._play()
		if bereich == Area.VILLAINS:
			selection._selected = db.scenario.heroes.duplicate()
			selection._set_count(selection._selected.size())
			selection._show_foe_page()
		return
	var game := GameController.new()
	game.setup(db, startwert)
	board = BoardView.new()
	add_child(board)
	board.setup(game)
	board.screen_margin_right = 0
	board.screen_margin_top = 0
	board.screen_margin_bottom = 0
	board.sync(false)
	if stadt:
		board.set_park(true)
	if bereich == Area.BOARD:
		return
	flights = FlightLayer.new()
	add_child(flights)
	var timer := Timer.new()
	timer.wait_time = intervall
	timer.autostart = true
	timer.timeout.connect(_repeat)
	add_child(timer)
	_repeat.call_deferred()


func _back(_team: Array) -> void:
	get_tree().reload_current_scene.call_deferred()


func _repeat() -> void:
	if bereich == Area.CARD:
		var flight := FlightLayer.Flight.new()
		var size := get_viewport().get_visible_rect().size
		var card := CardView.CARD_SIZE
		flight.from = Rect2(size * Vector2(0.3, 0.72) - card * 0.5, card)
		flight.to = Rect2(size * Vector2(0.62, 0.12) - card * 0.2, card * 0.4)
		flight.texture = ActionArt.front(board.game.heroes[0].hand[0])
		flight.duration = PlayAnimator.TIMING[WipSettings.PLAY_FULL].card * studio_profile.flugzeit_faktor
		flight.arc = studio_profile.flugbogen
		flights.add(flight)
	else:
		var kind := ComicImpact.Kind.BAM if bereich == Area.BAM else ComicImpact.Kind.STRIKE
		ComicImpact.play(flights, board.camera, Vector3.ZERO, kind, 3.5, akzent)
