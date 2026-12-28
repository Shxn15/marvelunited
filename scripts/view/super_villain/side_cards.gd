class_name SideCards
extends Control
## Super Villain mode on the table: at the left edge what every hero holds against the villain, face
## down, as he sits at the same table. Whoever keeps a card pressed sees its front. Below it how much
## the villain has in his hand.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const CARD := Vector2(50, 70)
const FRONT := Vector2(256, 356)

var _game: GameController
var _plate := Control.new()
var _front: TextureRect
var _shown := []


func _init() -> void:
	name = "SideCards"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_plate)
	_front = HudSkin.picture(self, null, Rect2(Vector2.ZERO, FRONT))
	_front.hide()


## All that is left of the Super Hero cards, as [index of the hero, id].
static func held(game: GameController) -> Array:
	var found := []
	for hero: HeroState in game.heroes:
		for id: String in game.super_villain.hero_cards.get(hero.index, []):
			found.append([hero.index, id])
	return found


func refresh(game: GameController) -> void:
	_game = game
	var s := game.super_villain
	var now := [held(game), s.hand.size(), s.cards.size(), s.tokens_frozen, game.pending.get("side", "") == "villain"]
	if now == _shown:
		return
	_shown = now
	_front.hide()
	for child in _plate.get_children():
		_plate.remove_child(child)
		child.queue_free()
	var cards: Array = now[0]
	var wide := maxf(218.0, 32.0 + cards.size() * 58.0)
	var high := 176.0 if not cards.is_empty() else 66.0
	if s.tokens_frozen:
		high += 24.0
	_plate.position = Vector2(14, 780 - high)
	_plate.add_child(GlassPane.new(Rect2(Vector2.ZERO, Vector2(wide, high)), {"corner": 13.0, "reach": 34.0, "solid": 0.86}))
	var y := 10.0
	if not cards.is_empty():
		Kit.lettering(_plate, "HELDENKARTEN", Vector2(16, 8), 20)
		for i in cards.size():
			_back(game.heroes[cards[i][0]], cards[i][1], Vector2(16 + i * 58, 38))
		y = 116.0
	Kit.lettering(_plate, "SCHURKE HÄLT", Vector2(16, y), 15, LobbyKit.CORAL, 1)
	Kit.lettering(_plate, "%s · %s" % [_many(s.hand.size(), "PLAN", "PLÄNE"), _many(s.cards.size(), "KARTE", "KARTEN")], Vector2(16, y + 20), 19, Kit.PAPER, 0, wide - 32.0)
	if s.tokens_frozen:
		Kit.lettering(_plate, "AKTIONSMARKER GESPERRT", Vector2(16, y + 50), 15, LobbyKit.GOLD, 1, wide - 32.0)


static func _many(count: int, one: String, more: String) -> String:
	return "%d %s" % [count, one if count == 1 else more]


func _back(hero: HeroState, id: String, at: Vector2) -> void:
	var card := Control.new()
	card.name = "%s_%d" % [id, hero.index]
	card.position = at
	card.size = CARD
	card.tooltip_text = "Karte von %s: gedrückt halten zeigt sie (der Schurke schaut weg)" % hero.name
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var face := TableStyle.hud_portrait(hero.id)
	card.draw.connect(func() -> void: DeckTray.draw_back(card, Rect2(Vector2.ZERO, CARD), face, hero.color, hero.name))
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			look(id if event.pressed else ""))
	card.mouse_exited.connect(look.bind(""))
	_plate.add_child(card)


## The front of this card, "" puts it away.
func look(id: String) -> void:
	_front.visible = not id.is_empty()
	if not id.is_empty():
		_front.texture = load(SuperVillain.card(id).art)
		_front.position = _plate.position + Vector2(16, -FRONT.y - 10)
