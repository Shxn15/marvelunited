class_name HandView
extends Control
## Faecher-Kartenhand am unteren Bildrand (wie am Tisch in der Hand gehalten).
## show_hand() baut die Karten neu auf; ein Klick ruft den uebergebenen Callback mit dem
## Kartenindex auf.

## The card under the pointer, -1 when it leaves.
signal card_hovered(index: int)

const MAX_ANGLE_PER_CARD := 4.5   # Grad
const MAX_SPREAD := 34.0          # Grad gesamt
const VISIBLE_HEIGHT := 151.0     # so viel der Karte ragt ins Bild

var _cards: Array = []
var _callback := Callable()
var _shown_cards: Array = []
var _shown_color := Color.WHITE
var _shown_hint := ""
var _shown_interactive := false
var _pending_draws: Array[CardView] = []
## WIP discard mode: the fan rises by LIFT and the cards show red captions.
const LIFT := 64.0
var danger := false
var _lift := 0.0:
	set(value):
		_lift = value
		_layout(false, true)
var _lift_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(func(): _layout(false))


## cards: Array[HeroCard]; callback(index) oder leeres Callable fuer "nur ansehen".
func show_hand(cards: Array, color: Color, hint: String, callback: Callable, drawn: Array = [], defer_draw := false) -> void:
	# HUD refreshes on token movement, damage and other board changes.
	# Keep existing card nodes/textures and hover animations if the hand is unchanged.
	var interactive := callback.is_valid()
	_callback = callback
	if _shown_cards == cards and _shown_color == color and _shown_hint == hint and _shown_interactive == interactive:
		return
	if _shown_cards == cards and _shown_color == color:
		_shown_hint = hint
		_shown_interactive = interactive
		for cv in _cards:
			cv.update_interaction(hint, interactive)
		return
	var previous := _shown_cards.duplicate()
	_pending_draws.clear()
	_shown_cards = cards.duplicate()
	_shown_color = color
	_shown_hint = hint
	_shown_interactive = interactive
	for c in _cards:
		c.hide()
		c.queue_free()
	_cards.clear()
	for i in cards.size():
		var cv := CardView.new()
		add_child(cv)
		cv.setup(cards[i], color, hint, interactive)
		cv.danger = danger
		cv.card_pressed.connect(_on_card_pressed)
		cv.hover_changed.connect(_on_card_hover)
		_cards.append(cv)
		if drawn.has(cards[i]) and not previous.has(cards[i]):
			_pending_draws.append(cv)
			cv.hide()
	_layout(false)
	if not defer_draw:
		play_pending_draws()


func play_pending_draws() -> void:
	for cv in _pending_draws:
		if is_instance_valid(cv):
			cv.show()
			cv.deal_in()
	_pending_draws.clear()


func set_danger(on: bool) -> void:
	if on == danger:
		return
	danger = on
	for cv in _cards:
		cv.danger = on
	if _lift_tween and _lift_tween.is_valid():
		_lift_tween.kill()
	_lift_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_lift_tween.tween_property(self, "_lift", LIFT if on else 0.0, 0.24)


## keep_hover: leave a raised card where it is (used while the fan slides).
func _layout(animate: bool, keep_hover := false) -> void:
	var n := _cards.size()
	var w := size.x
	var card_w := CardView.CARD_SIZE.x
	var card_h := CardView.CARD_SIZE.y
	# Keep both corners clear for the draw piles, even after extra draws.
	var spacing := minf(card_w * 0.965, (w - card_w - 770.0) / maxf(1.0, n - 1))
	var spread := minf(MAX_SPREAD, MAX_ANGLE_PER_CARD * (n - 1))
	var base_y := size.y - VISIBLE_HEIGHT - _lift
	for i in n:
		var t := 0.0 if n == 1 else float(i) / float(n - 1) - 0.5  # -0.5 .. 0.5
		var cv: CardView = _cards[i]
		var x := w * 0.5 + t * spacing * (n - 1) - card_w * 0.5
		var y := base_y + absf(t) * absf(t) * 28.0  # leichter Bogen
		cv.base_position = Vector2(x, y)
		cv.base_rotation = deg_to_rad(t * spread)
		if not (keep_hover and cv.hovering):
			cv.apply_base(animate)


func _on_card_hover(cv: CardView, on: bool) -> void:
	card_hovered.emit(_cards.find(cv) if on else -1)


func _on_card_pressed(cv: CardView) -> void:
	var i := _cards.find(cv)
	if i >= 0 and _callback.is_valid():
		_callback.call(i)
