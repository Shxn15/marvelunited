extends RefCounted
## Animated pieces of the end-of-match screen: the ray burst behind the title,
## stamps ("NEUER REKORD!", "BESIEGT") and the slam of the big title.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")


## Big comic title that slams in from a large scale and shakes `shake` afterwards.
static func slam(parent: Control, text: String, rect: Rect2, fs: int, color: Color, delay: float, shake: Control) -> Label:
	var l := Kit.label(parent, text, rect, fs, color, Kit.Draft.title, true)
	l.add_theme_color_override("font_outline_color", Kit.INK)
	l.add_theme_constant_override("outline_size", 18)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 8)
	l.add_theme_constant_override("shadow_offset_y", 9)
	l.pivot_offset = rect.size * 0.5
	l.scale = Vector2.ONE * 2.8
	l.modulate.a = 0.0
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "modulate:a", 1.0, 0.12).set_delay(delay)
	t.tween_property(l, "scale", Vector2.ONE, 0.34).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(func() -> void: quake(shake, 14.0))
	return l


## Short shake of a control around its position.
static func quake(node: Control, strength: float) -> void:
	if not is_instance_valid(node):
		return
	var home := node.position
	var t := node.create_tween()
	for i in 6:
		var f := strength * (1.0 - i / 6.0)
		t.tween_property(node, "position", home + Vector2(randf_range(-f, f), randf_range(-f, f)), 0.035)
	t.tween_property(node, "position", home, 0.05)


## A rotated rubber stamp that pops in.
static func stamp(parent: Control, text: String, center: Vector2, fs: int, color: Color, angle: float, delay: float) -> Label:
	var l := Kit.label(parent, text, Rect2(center - Vector2(200, fs * 0.75), Vector2(400, fs * 1.5)), fs, color, Kit.Draft.title, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(Kit.INK, 0.55)
	frame.border_color = color
	frame.set_border_width_all(4)
	frame.set_corner_radius_all(6)
	frame.content_margin_left = 14
	frame.content_margin_right = 14
	l.add_theme_stylebox_override("normal", frame)
	l.size = Vector2(l.get_minimum_size().x + 6, fs * 1.5)
	l.position = center - l.size * 0.5
	l.pivot_offset = l.size * 0.5
	l.rotation = angle
	l.scale = Vector2.ONE * 2.2
	l.modulate.a = 0.0
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "modulate:a", 1.0, 0.1).set_delay(delay)
	t.tween_property(l, "scale", Vector2.ONE, 0.22).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return l


## Rays turning slowly behind the title, with a soft glow in the middle.
class Burst extends Control:
	var color := Color.WHITE
	var rays := 18
	var _turn := 0.0
	var power := 0.0:
		set(value):
			power = value
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_turn = fmod(_turn + delta * 0.12, TAU)
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := size.length() * 0.62
		for i in rays:
			var a := _turn + TAU * i / rays
			var w := PI / rays * 0.55
			var pts := PackedVector2Array([c, c + Vector2.RIGHT.rotated(a - w) * r, c + Vector2.RIGHT.rotated(a + w) * r])
			draw_colored_polygon(pts, Color(color, 0.13 * power))
		for i in 8:
			draw_circle(c, r * 0.26 * (1.0 - i / 8.0), Color(color, 0.035 * power))


## Confetti for a win, embers for a loss: small pieces falling or rising.
class Particles extends Control:
	var colors: Array = [Color.WHITE]
	var rising := false
	var _bits: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i in 70:
			_bits.append({"p": Vector2(rng.randf() * 1600.0, rng.randf() * 900.0), "v": rng.randf_range(40, 120),
				"s": rng.randf_range(4, 10), "a": rng.randf() * TAU, "w": rng.randf_range(-3, 3),
				"c": colors[rng.randi() % colors.size()]})

	func _process(delta: float) -> void:
		for b in _bits:
			b.p.y += (-1.0 if rising else 1.0) * b.v * delta
			b.p.x += sin(b.a) * 18.0 * delta
			b.a += b.w * delta
			if b.p.y > size.y + 20:
				b.p.y = -20
			elif b.p.y < -20:
				b.p.y = size.y + 20
		queue_redraw()

	func _draw() -> void:
		for b in _bits:
			if rising:
				draw_circle(b.p, b.s * 0.4, Color(b.c, 0.5))
			else:
				draw_set_transform(b.p, b.a, Vector2.ONE)
				draw_rect(Rect2(-b.s * 0.5, -b.s * 0.25, b.s, b.s * 0.5), b.c)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
