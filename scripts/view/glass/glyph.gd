class_name Glyph
extends Control
## The small drawn signs on glass buttons: back, search, favourite, dice, filter, up, down, forward.

const PALE := Color("#d9f1ff")
var kind := ""
var tint := PALE


func _init(p_kind: String, middle: Vector2) -> void:
	kind = p_kind
	position = middle
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A quiet button that carries only a sign.
static func key(parent: Control, p_kind: String, rect: Rect2, hint := "") -> Button:
	var button := LobbyKit.key(parent, "", rect)
	button.name = p_kind.capitalize()
	button.tooltip_text = hint
	button.add_child(Glyph.new(p_kind, rect.size * 0.5))
	return button


## Lights the sign of a button that is switched on.
static func light(button: Button, on: bool) -> void:
	for child in button.get_children():
		if child is Glyph:
			child.tint = GlassKit.GOLD if on else PALE
			child.queue_redraw()


func _draw() -> void:
	match kind:
		"back":
			_line([Vector2(4, -9), Vector2(-5, 0), Vector2(4, 9)], 3.2)
		"forward":
			_line([Vector2(-4, -9), Vector2(5, 0), Vector2(-4, 9)], 3.2)
		"up":
			_line([Vector2(-9, 4), Vector2(0, -5), Vector2(9, 4)], 3.2)
		"down":
			_line([Vector2(-9, -4), Vector2(0, 5), Vector2(9, -4)], 3.2)
		"search":
			draw_arc(Vector2(-2.5, -2.5), 7.0, 0.0, TAU, 28, tint, 2.6, true)
			_line([Vector2(2.8, 2.8), Vector2(9.5, 9.5)], 3.2)
		"star":
			_line(star(Vector2.ZERO, 10.5), 2.0)
		"dice":
			_line([Vector2(-9, -9), Vector2(9, -9), Vector2(9, 9), Vector2(-9, 9), Vector2(-9, -9)], 2.4)
			for at in [Vector2(-4, -4), Vector2.ZERO, Vector2(4, 4)]:
				draw_circle(at, 1.9, tint, true, -1.0, true)
		"filter":
			for i in 3:
				var y := -7.0 + i * 7.0
				_line([Vector2(-10, y), Vector2(10, y)], 2.0)
				draw_circle(Vector2([4.0, -5.0, 1.0][i], y), 3.3, tint, true, -1.0, true)


static func star(at: Vector2, radius: float) -> Array:
	var points := []
	for i in 11:
		points.append(at + Vector2.UP.rotated(TAU * i / 10.0) * (radius if i % 2 == 0 else radius * 0.44))
	return points


func _line(points: Array, wide: float) -> void:
	draw_polyline(PackedVector2Array(points), tint, wide, true)
	for at: Vector2 in [points[0], points[-1]]:
		draw_circle(at, wide * 0.5, tint, true, -1.0, true)
