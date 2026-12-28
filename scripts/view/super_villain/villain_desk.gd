class_name VillainDesk
extends Control
## The secret decisions of the villain (Super Villain mode) at the PC: first everybody else is asked to
## look away, then his plans and cards lie open. If a phone leads him, the table only says so and shows
## the backs. He can look at the table in between; the cards are covered then.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
enum Page {VEIL, CARDS, TABLE}
const DESK := Rect2(95, 142, 1410, 640)
const PLAN := Vector2(238, 340)
const CARD := Vector2(150, 209)
## So long after an answer the next question comes without the veil.
const STILL := 1500

## Name of the phone that leads the villain, "" for the PC.
var phone := ""
var page := Page.VEIL
var choice: VillainChoice
var _game: GameController
var _asked := {}
var _answered := -STILL
var _plan := -1
var _card := ""
var _shade := ColorRect.new()
var _canvas: Control


func _init() -> void:
	name = "VillainDesk"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	_shade.color = Color(0.030, 0.006, 0.014, 0.93)
	_shade.set_anchors_preset(PRESET_FULL_RECT)
	_shade.mouse_filter = MOUSE_FILTER_STOP
	add_child(_shade)
	hide()


func _ready() -> void:
	_canvas = preload("res://scripts/view/selection_layout.gd").make_canvas(self)
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE


## True while his secret question is asked here (or on his phone).
func present(game: GameController) -> bool:
	_game = game
	var asked: bool = not game.waiting and SuperVillain.secret(game.pending)
	if asked and game.spectator:
		# A replay answers by itself.
		hide()
		return true
	if not asked:
		if visible:
			_clear()
			hide()
		_asked = {}
		return false
	if not is_same(_asked, game.pending):
		_asked = game.pending
		choice = VillainChoice.read(game)
		_plan = -1
		for i in choice.plans.size():
			if choice.open(i) and _plan < 0:
				_plan = i
		_card = ""
		page = Page.CARDS if Time.get_ticks_msec() - _answered < STILL else Page.VEIL
		if phone.is_empty():
			pivot_offset = size * 0.5
			GlassKit.UI.reveal(self)
	show()
	_draw_page()
	return true


func _clear() -> void:
	for child in _canvas.get_children():
		_canvas.remove_child(child)
		child.queue_free()


func _turn(to: Page) -> void:
	page = to
	_draw_page()


func _draw_page() -> void:
	_clear()
	_shade.visible = phone.is_empty() and page != Page.TABLE
	if not phone.is_empty():
		_show_backs()
		return
	match page:
		Page.VEIL:
			_show_veil()
		Page.CARDS:
			_show_cards()
		Page.TABLE:
			_go("KARTEN ZEIGEN", Rect2(610, 742, 380, 92)).pressed.connect(_turn.bind(Page.CARDS))
			Kit.shade(LobbyKit.centered(_canvas, "NUR DER SCHURKE SCHAUT DANN HIN", 800, 838, 18, LobbyKit.CORAL, 1))


func _go(words: String, rect: Rect2) -> GoButton:
	var button := GoButton.new(rect)
	button.name = "Go"
	_canvas.add_child(button)
	button.say(words, true)
	return button


# ---------------------------------------------------------------- a phone leads him

func _show_backs() -> void:
	var dim := Vector2(52, 74)
	var plans: int = _game.super_villain.hand.size()
	var wide := 330.0 + plans * 40.0
	var left := 800.0 - wide * 0.5
	LobbyKit.pane(_canvas, Rect2(left, 112, wide, 96), LobbyKit.CORAL, {"solid": 0.92})
	for i in plans:
		HudSkin.picture(_canvas, load(_back(_game)), Rect2(Vector2(left + 16 + i * 40, 123), dim))
	var x := left + 40.0 + plans * 40.0 + 12.0
	Kit.lettering(_canvas, "%s ÜBERLEGT" % _game.villain.name.to_upper(), Vector2(x, 126), 28, Kit.PAPER, 0, wide - (x - left) - 18.0)
	Kit.lettering(_canvas, phone, Vector2(x, 163), 19, LobbyKit.CORAL, 1)


static func _back(game: GameController) -> String:
	return str(game.db.villains[game.villain.id].get("back", ""))


# ---------------------------------------------------------------- at the PC

func _show_veil() -> void:
	var foe := _game.villain
	var face := TableStyle.portrait(foe.id)
	var frame := Vector2(230, 230)
	var pane := LobbyKit.pane(_canvas, Rect2(Vector2(685, 140), frame), LobbyKit.CORAL, {"solid": 1.0})
	pane.show_art(face, VillainFaces.place(foe.id, face, frame * 0.5, frame))
	Kit.shade(LobbyKit.centered(_canvas, "WEGSCHAUEN!", 800, 386, 118))
	Kit.shade(LobbyKit.centered(_canvas, "NUR WER %s SPIELT, SIEHT JETZT AUF DEN BILDSCHIRM" % foe.name.to_upper(), 800, 536, 26, LobbyKit.CORAL, 1))
	_go("KARTEN ZEIGEN", Rect2(590, 610, 420, 104)).pressed.connect(_turn.bind(Page.CARDS))
	if choice.skip >= 0:
		var skip := LobbyKit.key(_canvas, choice.skip_words, Rect2(660, 740, 280, 50), 21)
		skip.name = "Skip"
		skip.pressed.connect(_answer.bind(choice.skip))


func _show_cards() -> void:
	LobbyKit.pane(_canvas, DESK, LobbyKit.CORAL, {"solid": 0.95, "body": Color("#1d0810")})
	var x := DESK.position.x + 40.0
	var title := Kit.lettering(_canvas, choice.title, Vector2(x, 164), 40, Kit.PAPER, 0, 520.0)
	Kit.lettering(_canvas, choice.words, Vector2(x + title.size.x + 24, 178), 23, LobbyKit.GOLD, 1)
	var plans := choice.plans.size()
	var gap := minf(PLAN.x + 22.0, (800.0 - PLAN.x) / maxf(1.0, plans - 1.0))
	for i in plans:
		var button := PickCard.make(_canvas, "Plan%d" % i, load(choice.plans[i].art), Rect2(Vector2(x + i * gap, 240), PLAN), i == _plan, choice.open(i))
		button.pressed.connect(_pick_plan.bind(i))
	if plans > 0:
		Kit.lettering(_canvas, "NOCH %d IM STAPEL" % choice.left, Vector2(x, 602), 20, LobbyKit.CORAL, 1)
	if not choice.cards.is_empty():
		_show_extra(x + maxf(1.0, plans) * gap + 34.0 if plans > 0 else x, plans > 0)
	var go := _go(choice.go, Rect2(DESK.end.x - 390, 660, 350, 92))
	var way := choice.way(_plan if choice.wants_plan else -1, _card)
	go.say(choice.go, way >= 0)
	go.pressed.connect(_answer.bind(way))
	LobbyKit.key(_canvas, "TISCH ANSEHEN", Rect2(x, 682, 200, 50), 20).pressed.connect(_turn.bind(Page.TABLE))
	if choice.skip >= 0:
		var skip := LobbyKit.key(_canvas, choice.skip_words, Rect2(DESK.end.x - 660, 682, 250, 50), 20)
		skip.name = "Skip"
		skip.pressed.connect(_answer.bind(choice.skip))


## His Super Villain cards, beside the plans or alone.
func _show_extra(x: float, beside: bool) -> void:
	var dim := CARD if beside else PLAN
	var room := DESK.end.x - 36.0 - x
	if beside:
		var line := ColorRect.new()
		line.color = Color(LobbyKit.CORAL, 0.55)
		line.position = Vector2(x - 26, 176)
		line.size = Vector2(1.5, 440)
		line.mouse_filter = MOUSE_FILTER_IGNORE
		_canvas.add_child(line)
		Kit.lettering(_canvas, "DAZU? HÖCHSTENS 1", Vector2(x, 178), 26, LobbyKit.CORAL, 0, room)
	var many := choice.cards.size()
	var step := minf(dim.x + 16.0, (room - dim.x) / maxf(1.0, many - 1.0))
	for i in many:
		var card: Dictionary = choice.cards[i]
		var button := PickCard.make(_canvas, str(card.id), load(card.art), Rect2(Vector2(x + i * step, 240), dim), card.id == _card, choice.open(_plan, card.id))
		button.tooltip_text = str(card.text)
		button.pressed.connect(_pick_card.bind(str(card.id)))
	var told := choice.cards.filter(func(card: Dictionary) -> bool: return card.id == _card)
	var text := "[b]%s[/b] · %s" % [told[0].name, told[0].text] if not told.is_empty() else "Dunkle Karten passen gerade nicht. Ausgespielt ist eine Karte weg."
	Kit.body(_canvas, text, room if beside else 640.0, 17, Kit.PAPER if not told.is_empty() else Kit.SOFT).position = Vector2(x if beside else x + many * step + 14.0, 240 + dim.y + 18.0 if beside else 250.0)


func _pick_plan(index: int) -> void:
	_plan = index
	if not choice.open(index, _card):
		_card = ""
	_draw_page()


func _pick_card(id: String) -> void:
	_card = "" if _card == id else id
	_draw_page()


func _answer(option: int) -> void:
	if option >= 0 and is_same(_asked, _game.pending):
		_answered = Time.get_ticks_msec()
		_game.resolve_choice(option)
