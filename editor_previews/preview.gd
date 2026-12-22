extends Node
## Separate read-only match fixture, never a Main session or a saved game.
enum Area { MENU, HEROES, VILLAINS, BOARD, CARD, IMPACT, BAM, PLAN }
static var studio_profile := preload("res://design/studio.tres")
const Selection := preload("res://scripts/view/hero_selection.gd")
const HudText := preload("res://scripts/view/hud_text.gd")
@export_enum("Hauptmenü", "Helden", "Schurken", "Tisch", "Kartenflug", "Angriff", "BAM!", "Schurkenkarte") var bereich: int
@export_range(1, 9999) var startwert := 26
@export var stadt := false
@export_range(1.0, 6.0, 0.1) var intervall := 2.2
@export var akzent := Color("#ffc848")
var board: BoardView
var selection: CanvasLayer
var flights: FlightLayer
var storyline: StorylineBar
var deck: DeckTray
var plan: MasterPlanView
var _revealed := 0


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
	if bereich == Area.CARD:
		storyline = StorylineBar.new()
		add_child(storyline)
		storyline.build(game)
		storyline.refresh(HudText.villain_summary(game))
	if bereich == Area.PLAN:
		var table := Control.new()
		table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		table.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(table)
		deck = DeckTray.new()
		table.add_child(deck)
		deck.setup(game, true)
		plan = MasterPlanView.new()
		table.add_child(plan)
		plan.position = Vector2(22, Hud.TOP_H + 18)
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
	if bereich == Area.PLAN:
		_reveal()
	elif bereich == Area.CARD and WipSettings.enabled(WipSettings.STORY_PLAY):
		_play_card()
	elif bereich == Area.CARD:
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


## The next hand card of the first hero lands in the storyline, as in the match.
func _play_card() -> void:
	var game := board.game
	var hero: HeroState = game.heroes[0]
	var card: HeroCard = hero.hand[game.storyline.size() % hero.hand.size()]
	game.storyline.append({"type": "hero", "hero": hero, "card": card})
	var number := game.storyline.size()
	storyline.refresh(HudText.villain_summary(game))
	storyline.hold(number)
	var screen := get_viewport().get_visible_rect().size
	var flight := PlayedCard.flight(game.storyline.back(), game.villain, {"centre": screen * Vector2(0.5, 0.78),
		"rotation": 0.0, "zoom": 1.12, "unfolded": 1.0, "height": CardPaper.HAND.y, "lean": Vector2.ZERO, "rim": 1.0, "shine": 1.0}, storyline.strip_numbered(number))
	flight.duration = studio_profile.ausspielen_dauer * studio_profile.flugzeit_faktor
	flight.landed = func() -> void:
		storyline.land(number)
		storyline.jolt(number)
		board.lens.shake(studio_profile.ausspielen_wackeln)
		_sound("card_set", studio_profile.ausspielen_lautstaerke)
	_sound("card_swish", studio_profile.ausspielen_wusch)
	flights.add(flight)
	storyline.make_room()


## The next card of the villain comes to light, as in the match.
func _reveal() -> void:
	if plan.thrown:
		return
	var game := board.game
	plan.take(game.villain.deck.cards[_revealed % game.villain.deck.cards.size()], game.villain, deck)
	_revealed += 1
	var clock := create_tween()
	if not WipSettings.enabled(WipSettings.PLAN_SLAM):
		clock.tween_property(plan, "deal", 1.0, 0.78)
		return
	var slam := PlanSlam.new(plan)
	slam.struck.connect(func() -> void:
		board.lens.shake(studio_profile.aufdecken_wackeln)
		_sound("plan_slam", studio_profile.aufdecken_lautstaerke))
	_sound("card_swish", studio_profile.aufdecken_wusch, 1.12)
	clock.tween_method(slam.at, 0.0, slam.length(), slam.length())
	clock.tween_callback(slam.done)


func _sound(key: String, volume: float, pitch := 1.0) -> void:
	var session := ReleaseSessionService.lookup(self)
	if session != null:
		session.sound(key, volume, pitch)
