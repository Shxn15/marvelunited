class_name HandView
extends Control
## Faecher-Kartenhand am unteren Bildrand (wie am Tisch in der Hand gehalten).
## show_hand() baut die Karten neu auf; ein Klick ruft den uebergebenen Callback mit dem
## Kartenindex auf.

const MAX_ANGLE_PER_CARD := 6.0   # Grad
const MAX_SPREAD := 34.0          # Grad gesamt
const VISIBLE_HEIGHT := 175.0     # so viel der Karte ragt ins Bild

var _cards: Array = []
var _callback := Callable()
var _title: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 16)
	_title.add_theme_color_override("font_color", Color("#ffd54f"))
	_title.add_theme_color_override("font_outline_color", Color.BLACK)
	_title.add_theme_constant_override("outline_size", 5)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	resized.connect(func(): _layout(false))


## cards: Array[HeroCard]; callback(index) oder leeres Callable fuer "nur ansehen".
func show_hand(cards: Array, color: Color, title: String, hint: String, callback: Callable) -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	_callback = callback
	_title.text = title
	for i in cards.size():
		var cv := CardView.new()
		add_child(cv)
		cv.setup(cards[i], color, hint, callback.is_valid())
		cv.card_pressed.connect(_on_card_pressed)
		_cards.append(cv)
	_layout(false)


func _layout(animate: bool) -> void:
	var n := _cards.size()
	var w := size.x
	var card_w := CardView.CARD_SIZE.x
	var card_h := CardView.CARD_SIZE.y
	var spacing := minf(card_w * 0.78, (w - card_w - 40.0) / maxf(1.0, n - 1))
	var spread := minf(MAX_SPREAD, MAX_ANGLE_PER_CARD * (n - 1))
	var base_y := size.y - VISIBLE_HEIGHT
	_title.size = Vector2(w, 24)
	_title.position = Vector2(0, base_y - 40)
	for i in n:
		var t := 0.0 if n == 1 else float(i) / float(n - 1) - 0.5  # -0.5 .. 0.5
		var cv: CardView = _cards[i]
		var x := w * 0.5 + t * spacing * (n - 1) - card_w * 0.5
		var y := base_y + absf(t) * absf(t) * 60.0  # leichter Bogen
		cv.base_position = Vector2(x, y)
		cv.base_rotation = deg_to_rad(t * spread)
		cv.apply_base(animate)


func _on_card_pressed(cv: CardView) -> void:
	var i := _cards.find(cv)
	if i >= 0 and _callback.is_valid():
		_callback.call(i)
