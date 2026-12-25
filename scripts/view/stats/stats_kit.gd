extends RefCounted
## Building blocks of the statistics screen in the style of the main menu
## (hero_skin.gd): navy panels with a gold accent, count font numbers, card-shaped
## portraits. Numbers count up, bars fill and blocks slide in when a page opens.

const Draft := preload("res://scripts/view/hero_skin.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const GOLD := Draft.GOLD
const PALE := Draft.PALE
const WHITE := Draft.WHITE
const INK := Draft.INK
const RIM := Draft.RIM
const SCARLET := Draft.SCARLET
const PANEL := Color("#0b2140e8")
const EDGE := Color(0.259, 0.451, 0.612, 0.7)
const DEEP := Color("#06142ae6")
const WIN := Color("#ffd151")
const LOSS := Color("#ff5a4c")
## Existing artwork for each stat; "clock", "trophy" and "star" are drawn as vectors.
const TEXTURES := {
	"civilian": "res://assets/textures/tokens/civilian.svg",
	"thug": "res://assets/textures/tokens/thug.svg",
	"skull": "res://assets/textures/skull.svg",
	"mission": "res://assets/textures/tokens/threat.svg",
	"streak": "res://assets/textures/tokens/bam.svg",
	"hero": "res://assets/textures/actions/heroic.svg",
	"speed": "res://assets/textures/actions/move.svg",
	"team": "res://assets/textures/actions/wild.svg",
	"attack": "res://assets/textures/actions/attack.svg",
	"matches": "res://assets/gui/hud/masterplan.png",
	"rate": "res://assets/gui/hud/target.png",
	"life": "res://assets/gui/hud/life.png",
	"lock": "res://assets/gui/hud/lock.png",
	"check": "res://assets/textures/check.svg",
	"page": "res://assets/gui/glass/page.png",
}
const TIERS := [Color("#5d7898"), Color("#d08a52"), Color("#c9d9ea"), Color("#ffd151")]
const TIER_NAMES := ["Offen", "Bronze", "Silber", "Gold"]


static func box(parent: Control, rect: Rect2, color := PANEL, rim := EDGE, radius := 12) -> Panel:
	return Draft.box(parent, rect, color, rim, radius)


static func label(parent: Control, text: String, rect: Rect2, fs: int, color := WHITE, font: Font = null, centered := false) -> Label:
	var l := Draft.label(parent, text, rect, fs, color, font, centered)
	l.clip_text = false
	return l


static func body(parent: Control, text: String, rect: Rect2, fs := 14, color := PALE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Draft.body)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.place(parent, l, rect)
	return l


## Section heading with the gold slashes of the menu.
static func heading(parent: Control, text: String, pos: Vector2, width := 400.0, color := PALE) -> Label:
	var marks := TextureRect.new()
	marks.texture = HudSkin.art("mark")
	marks.modulate = GOLD
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	marks.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	Layout.place(parent, marks, Rect2(pos + Vector2(0, 9), Vector2(20, 9)))
	return label(parent, text, Rect2(pos + Vector2(28, 0), Vector2(width, 28)), 19, color)


static func button(parent: Control, text: String, rect: Rect2, fs := 17, style := "") -> Button:
	return Draft.button(parent, text, rect, fs, style)


static func icon(parent: Control, kind: String, rect: Rect2, tint := Color.WHITE) -> Control:
	var i := StatIcon.new()
	i.kind = kind
	i.tint = tint
	Layout.place(parent, i, rect)
	return i


## Number label that counts up from 0 when shown. fmt(value) -> text.
static func counter(parent: Control, value: float, rect: Rect2, fs: int, fmt: Callable, color := WHITE, delay := 0.0, centered := true) -> Label:
	var l := label(parent, fmt.call(0.0), rect, fs, color, Draft.title, centered)
	var t := l.create_tween()
	t.tween_interval(delay)
	t.tween_method(func(v: float): l.text = fmt.call(v), 0.0, value, 0.9).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	return l


static func int_text(v: float) -> String:
	var n := roundi(v)
	var s := str(n)
	if n >= 10000:
		s = "%d.%03d" % [int(n / 1000.0), n % 1000]
	return s


## Highlight tile: icon, caption and a counting number (like the stat highlights).
static func tile(parent: Control, rect: Rect2, kind: String, caption: String, value: float, fmt: Callable, delay := 0.0, accent := GOLD) -> Control:
	var t := box(parent, rect, DEEP, Color(RIM, 0.55), 10)
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	label(t, caption.to_upper(), Rect2(8, 10, rect.size.x - 16, 20), 14, PALE, null, true)
	var edge := minf(46.0, rect.size.y * 0.33)
	icon(t, kind, Rect2((rect.size.x - edge) * 0.5, 36, edge, edge), accent)
	counter(t, value, Rect2(4, rect.size.y - 50, rect.size.x - 8, 40), 34, fmt, WHITE, delay + 0.1)
	hover_lift(t)
	appear(t, delay)
	return t


## Slide up and fade in after `delay` seconds.
static func appear(node: Control, delay := 0.0, distance := 18.0) -> void:
	if node.get_parent() is Container:
		# The container owns the position: fade and grow instead of sliding.
		node.modulate.a = 0.0
		var grow := node.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		grow.tween_property(node, "modulate:a", 1.0, 0.3).set_delay(delay)
		return
	var target := node.position
	node.position = target + Vector2(0, distance)
	node.modulate.a = 0.0
	var t := node.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "position", target, 0.35).set_delay(delay)
	t.tween_property(node, "modulate:a", 1.0, 0.3).set_delay(delay)


static func hover_lift(node: Control) -> void:
	node.pivot_offset = node.size * 0.5
	node.mouse_entered.connect(func():
		node.create_tween().tween_property(node, "scale", Vector2.ONE * 1.04, 0.12))
	node.mouse_exited.connect(func():
		node.create_tween().tween_property(node, "scale", Vector2.ONE, 0.12))


static func bar(parent: Control, rect: Rect2, ratio: float, color := GOLD, delay := 0.0) -> FillBar:
	var b := FillBar.new()
	b.color = color
	Layout.place(parent, b, rect)
	b.fill_to(ratio, delay)
	return b


static func portrait(parent: Control, id: String, rect: Rect2, state := "") -> Portrait:
	var p := Portrait.new()
	p.path = TableStyle.selection_portrait_path(id)
	p.state = state
	Layout.place(parent, p, rect)
	return p


static func scroll(parent: Control, rect: Rect2) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	HudSkin.scrollbar(s.get_v_scroll_bar())
	Layout.place(parent, s, rect)
	return s


## Click handler on any control (left button).
static func on_click(node: Control, action: Callable) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			action.call())


## Card-shaped portrait (main menu shape), loaded in the background.
## state: "" normal, "selected" gold frame, "dim" faded, "locked" dark with a lock.
class Portrait extends Control:
	var path := ""
	var state := ""
	var texture: Texture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if path.is_empty():
			return
		if ResourceLoader.has_cached(path) or path.ends_with(".tres"):
			texture = load(path) as Texture2D
		elif ResourceLoader.load_threaded_request(path) == OK:
			set_process(true)
			return
		set_process(false)

	func _process(_delta: float) -> void:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			texture = ResourceLoader.load_threaded_get(path) as Texture2D
			queue_redraw()
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			set_process(false)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var tint := Color.WHITE
		if state == "dim":
			tint = Color(0.42, 0.48, 0.6)
		elif state == "locked":
			tint = Color(0.13, 0.18, 0.28)
		Draft.photo(self, r, texture, tint)
		var rim := GOLD if state == "selected" else Color(RIM, 0.8)
		var outline := Draft.shape(r.grow(-1), 12)
		outline.append(outline[0])
		draw_polyline(outline, rim, 3.0 if state == "selected" else 1.5, true)
		if state == "locked":
			var lock: Texture2D = load(TEXTURES.lock)
			var edge := minf(size.x, size.y) * 0.34
			draw_texture_rect(lock, Rect2((size - Vector2.ONE * edge) * 0.5, Vector2.ONE * edge), false, Color(1, 1, 1, 0.55))


## Progress bar that fills smoothly.
class FillBar extends Control:
	var color := GOLD
	var ratio := 0.0:
		set(value):
			ratio = value
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func fill_to(target: float, delay := 0.0) -> void:
		var t := create_tween()
		t.tween_property(self, "ratio", clampf(target, 0.0, 1.0), 0.8).set_delay(delay).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0a1a33"))
		if ratio > 0.0:
			var w := maxf(h, size.x * ratio)
			draw_rect(Rect2(0, 0, w, h), color)
			draw_rect(Rect2(0, 0, w, h * 0.38), Color(1, 1, 1, 0.22))
		draw_rect(Rect2(Vector2.ZERO, size), Color(RIM, 0.9), false, 1.0)


## Stat icon: an existing texture, or a small vector drawing for clock, trophy and star.
class StatIcon extends Control:
	var kind := ""
	var tint := Color.WHITE
	var _texture: Texture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if TEXTURES.has(kind) and ResourceLoader.exists(TEXTURES[kind]):
			_texture = load(TEXTURES[kind])

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		if _texture != null:
			var tex := _texture.get_size()
			var s := minf(size.x / tex.x, size.y / tex.y)
			var d := tex * s
			draw_texture_rect(_texture, Rect2((size - d) * 0.5, d), false)
			return
		match kind:
			"clock":
				draw_circle(c, r * 0.92, Color(tint, 0.18))
				draw_arc(c, r * 0.86, 0, TAU, 40, tint, maxf(2.0, r * 0.14), true)
				draw_line(c, c + Vector2(0, -r * 0.55), tint, maxf(2.0, r * 0.13), true)
				draw_line(c, c + Vector2(r * 0.42, r * 0.12), tint, maxf(2.0, r * 0.13), true)
				draw_circle(c, r * 0.1, tint)
			"trophy":
				var cup := PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.8), c + Vector2(r * 0.62, -r * 0.8),
					c + Vector2(r * 0.46, -r * 0.05), c + Vector2(r * 0.14, r * 0.22), c + Vector2(-r * 0.14, r * 0.22),
					c + Vector2(-r * 0.46, -r * 0.05)])
				draw_colored_polygon(cup, tint)
				draw_arc(c + Vector2(-r * 0.6, -r * 0.42), r * 0.3, PI * 0.5, PI * 1.5, 12, tint, maxf(2.0, r * 0.12), true)
				draw_arc(c + Vector2(r * 0.6, -r * 0.42), r * 0.3, -PI * 0.5, PI * 0.5, 12, tint, maxf(2.0, r * 0.12), true)
				draw_rect(Rect2(c + Vector2(-r * 0.1, r * 0.2), Vector2(r * 0.2, r * 0.38)), tint)
				draw_rect(Rect2(c + Vector2(-r * 0.46, r * 0.58), Vector2(r * 0.92, r * 0.24)), tint)
				draw_rect(Rect2(c + Vector2(-r * 0.32, -r * 0.66), Vector2(r * 0.16, r * 0.5)), Color(1, 1, 1, 0.35))
			_:
				var star := PackedVector2Array()
				for i in 10:
					var radius := r * (0.92 if i % 2 == 0 else 0.42)
					star.append(c + Vector2.UP.rotated(TAU * i / 10.0) * radius)
				draw_colored_polygon(star, tint)
