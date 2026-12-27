class_name HandView
extends Control
## Faecher-Kartenhand am unteren Bildrand (wie am Tisch in der Hand gehalten).
## show_hand() baut die Karten neu auf; ein Klick ruft den uebergebenen Callback mit dem
## Kartenindex auf.

## The card under the pointer, -1 when it leaves.
signal card_hovered(index: int)
## The cards are about to change; a listener may take the old views out of the hand
## (HandSwoosh lets them fly off). Views still in here afterwards are freed.
signal replacing(old: Array, fresh: Array, color: Color)

const MAX_ANGLE_PER_CARD := 4.5   # Grad
const MAX_SPREAD := 34.0          # Grad gesamt
const VISIBLE_HEIGHT := 151.0     # so viel der Karte ragt ins Bild

var _cards: Array = []
var comic := false
## WIP card feel: paper cards, drawn ones fly in from the deck (DrawnCard).
var feel := false
## func(card: HeroCard) -> Rect2: the pile on the screen a card is drawn from.
var pile := Callable()
var _focus_index := -1
var _callback := Callable()
var _shown_cards: Array = []
var _shown_color := Color.WHITE
var _shown_hint := ""
var _shown_interactive := false
var _pending_draws: Array[CardView] = []
## WIP discard mode: the fan rises by LIFT and the cards show red captions.
const LIFT := 64.0
var danger := false
## The hand stands this much lower while pictures to choose from need the place (ChoiceTray).
var low := 0.0
## The cards of the comic fan reach up to here above the straight row.
const FAN_RISE := 22.0
## Below the picture altogether, while phones have the cards (tv/couch.gd).
const AWAY := 330.0
var _away := false
var _lift := 0.0:
	set(value):
		_lift = value
		_layout(false, true)
var _lift_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(func(): _layout(false, true))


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
	var origins := {}
	var arrivals := {}
	if _focus_index >= 0:
		card_hovered.emit(-1)
	_focus_index = -1
	if comic:
		for old: CardView in _cards:
			if not old.hovering:
				origins[old.card] = [old.position, old.rotation]
	for old: CardView in _cards:
		if old.arrival != null:
			arrivals[old.card] = old.arrival
	_pending_draws.clear()
	_shown_cards = cards.duplicate()
	_shown_color = color
	_shown_hint = hint
	_shown_interactive = interactive
	replacing.emit(_cards, cards, color)
	for c in _cards:
		if c.get_parent() == self:
			c.hide()
			c.queue_free()
	_cards.clear()
	for i in cards.size():
		var cv := CardView.new()
		add_child(cv)
		cv.setup(cards[i], color, hint, interactive)
		cv.comic = comic
		cv.danger = danger
		cv.set_feel(feel)
		cv.card_pressed.connect(_on_card_pressed)
		cv.hover_changed.connect(_on_card_hover)
		_cards.append(cv)
		if drawn.has(cards[i]) and not previous.has(cards[i]):
			_pending_draws.append(cv)
			cv.hide()
	_layout(false)
	for cv: CardView in _cards:
		if origins.has(cv.card):
			cv.position = origins[cv.card][0]
			cv.rotation = origins[cv.card][1]
			cv.apply_base(true)
		# A new hand around it (another card was played) does not stop a card in the air.
		if arrivals.has(cv.card) and cv.paper != null:
			cv.arrive(arrivals[cv.card])
	if not defer_draw:
		play_pending_draws()


## `now`: the drawn cards lie at their places at once instead of being dealt in.
## With card feel they lie there anyway and only their paper is still on its way.
func play_pending_draws(now := false) -> void:
	var order := 0
	for cv in _pending_draws:
		if not is_instance_valid(cv):
			continue
		if cv.paper != null and pile.is_valid():
			cv.arrive(DrawnCard.new(pile.call(cv.card), order))
			order += 1
		else:
			cv.show()
			cv.deal_in()
	_pending_draws.clear()
	if now:
		for cv: CardView in _cards:
			if cv.dealing:
				cv.apply_base(false)


## Every card lies still in the fan at once, also one that is still being drawn.
func settle() -> void:
	_pending_draws.clear()
	for cv: CardView in _cards:
		cv.rest()


## A drawn card is still on its way into the fan.
func dealing() -> bool:
	return _cards.any(func(cv: CardView) -> bool: return cv.dealing)


## Raises the card at `index` as below the pointer, -1 lowers it (the bot shows its choice).
func present(index: int) -> void:
	for i in _cards.size():
		(_cards[i] as CardView).raise(i == index)


func set_comic(on: bool) -> void:
	if comic == on:
		return
	comic = on
	for cv: CardView in _cards:
		cv.comic = on
		cv.queue_redraw()
	_layout(true, true)


func set_feel(on: bool) -> void:
	if feel == on:
		return
	feel = on
	for cv: CardView in _cards:
		cv.set_feel(on)


func set_danger(on: bool) -> void:
	if on == danger:
		return
	danger = on
	for cv in _cards:
		cv.danger = on
	_rise()


func set_low(depth: float) -> void:
	if depth != low:
		low = depth
		_rise()


func set_away(on: bool) -> void:
	if on != _away:
		_away = on
		_rise()


func _rise() -> void:
	if _lift_tween and _lift_tween.is_valid():
		_lift_tween.kill()
	_lift_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_lift_tween.tween_property(self, "_lift", _height(), 0.24)


func _height() -> float:
	return -AWAY if _away else LIFT if danger else -low


## Where the hand begins on the screen once it has come to rest.
func top_edge() -> float:
	var foot := global_position.y + size.y
	return minf(foot - 18.0, foot - VISIBLE_HEIGHT - _height() - (FAN_RISE if comic else 0.0))


## keep_hover: leave a raised card where it is (used while the fan slides).
func _layout(animate: bool, keep_hover := false) -> void:
	var n := _cards.size()
	var w := size.x
	var card_w := CardView.CARD_SIZE.x
	# Keep both corners clear for the draw piles, even after extra draws.
	var spacing := minf(card_w * 0.965, (w - card_w - 770.0) / maxf(1.0, n - 1))
	var spread := minf(MAX_SPREAD, MAX_ANGLE_PER_CARD * (n - 1))
	var base_y := size.y - VISIBLE_HEIGHT - _lift
	if comic:
		spacing = minf(card_w + 12.0, (w - card_w - 660.0) / maxi(1,n-1))
		spread = minf(24, 3.8 * (n - 1))
		base_y -= 22
	for i in n:
		var t := 0.0 if n == 1 else float(i) / float(n - 1) - 0.5  # -0.5 .. 0.5
		var cv: CardView = _cards[i]
		var x := w * 0.5 + t * spacing * (n - 1) - card_w * 0.5
		var y := base_y + absf(t) * absf(t) * 28.0  # leichter Bogen
		if comic:
			y += 16 * t * t
			if _focus_index >= 0 and i != _focus_index:
				var side := signf(i - _focus_index)
				x += side * (26.0 if absi(i - _focus_index) == 1 else 12.0)
				y += 5.0
		cv.base_position = Vector2(x, y)
		cv.base_rotation = deg_to_rad(t * spread)
		if not (keep_hover and cv.hovering):
			cv.apply_base(animate)


func _on_card_hover(cv: CardView, on: bool) -> void:
	var index := _cards.find(cv)
	if index < 0 or (not on and index != _focus_index):
		return
	_focus_index = index if on else -1
	if comic:
		_layout(true, true)
	card_hovered.emit(_focus_index)


func _on_card_pressed(cv: CardView) -> void:
	var i := _cards.find(cv)
	if i >= 0 and _callback.is_valid():
		_callback.call(i)
