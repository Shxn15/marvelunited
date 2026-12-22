class_name CardPaper
extends Control
## One card as a real sheet of paper (card_paper.gdshaderinc): rounded corners, a soft
## shadow, front and back, true perspective while it leans or turns over, a bright rim
## when it is chosen and an exchangeable shimmer (CardFoil). Only a picture: it never
## takes input. place() puts the middle of the card, everything else is a property.
## Hand cards, cards in flight and the storyline use the same sheet; the values are in
## design/studio.tres.

static var studio_profile := preload("res://design/studio.tres")
## Room around the card for shadow, glow and the edge that comes closer while it turns.
const MARGIN := 48.0
const CREAM := Color("#fff3c9")
## Size of a hand card; the values for corners and rim are meant for this width.
const HAND := Vector2(192, 272)
## Distance of the eye from a card as wide as it is high in the hand (HAND.y).
const EYE := 2.6
## Points per rounded corner in outline().
const CORNER_STEPS := 5

## The complete print; null shows the back on both sides.
var front: Texture2D
## Size of the complete card in this node's pixels.
var whole := Vector2.ZERO
## Radians around the upright axis; beyond a quarter turn the back shows.
var turn := 0.0:
	set(value):
		turn = value
		_look.set_shader_parameter("turn", value)
## Radians: x around the upright axis, y around the level one.
var lean := Vector2.ZERO:
	set(value):
		lean = value
		_look.set_shader_parameter("lean", value)
## 0 lies on the others, 1 is held up. Only changes the shadow.
var lift := 0.0:
	set(value):
		lift = value
		_look.set_shader_parameter("lift", value)
## Strength of the shadow: 1 in the air or on other cards, 0 pressed onto the table.
var shade := 1.0:
	set(value):
		shade = value
		_look.set_shader_parameter("shadow", value * studio_profile.karten_schatten)
var rim := 0.0:
	set(value):
		rim = value
		_look.set_shader_parameter("rim", value)
var rim_color := CREAM:
	set(value):
		rim_color = value
		_look.set_shader_parameter("rim_color", value)
## Strength of the shimmer.
var shine := 0.0:
	set(value):
		shine = value
		_look.set_shader_parameter("shine", value * studio_profile.karten_schimmer)
## Light of the lamp on a card that turns over.
var gleam := 0.0:
	set(value):
		gleam = value
		_look.set_shader_parameter("gleam", value)
## 1 is the complete print, 0 the picture above the action strip (fold()).
var unfolded := 1.0
var _look := ShaderMaterial.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material = _look
	studio_profile.changed.connect(_tune)


## The print and the size of the complete card.
func dress(p_front: Texture2D, p_whole: Vector2) -> void:
	front = p_front
	whole = p_whole
	size = whole + Vector2.ONE * MARGIN * 2.0
	pivot_offset = size * 0.5
	_look.set_shader_parameter("quad", size)
	_look.set_shader_parameter("whole", whole.y)
	_look.set_shader_parameter("eye", EYE * maxf(whole.y, whole.x / HAND.aspect()))
	_look.set_shader_parameter("has_front", front != null)
	_tune()
	fold(1.0, whole.y)
	queue_redraw()


## The values from design/studio.tres, also while MU Studio moves a slider.
func _tune() -> void:
	_look.shader = CardFoil.shader()
	_look.set_shader_parameter("radius", corner(whole.x))
	_look.set_shader_parameter("rim_width", studio_profile.karten_leuchtrand * whole.x / HAND.x)
	_look.set_shader_parameter("glow", studio_profile.karten_leuchten)
	shade = shade
	shine = shine


## The print is a picture with its own outline (its alpha) instead of round corners.
func cut_out(on: bool) -> void:
	_look.set_shader_parameter("cut_out", on)


## The other side: the picture of its owner, or plain paper in `color`.
func cover(texture: Texture2D, color: Color) -> void:
	_look.set_shader_parameter("has_back", texture != null)
	_look.set_shader_parameter("back", texture)
	_look.set_shader_parameter("back_color", color.darkened(0.55))
	_look.set_shader_parameter("back_edge", color.lightened(0.25))
	if texture != null:
		var used := cut(texture, whole.aspect())
		var all := texture.get_size()
		_look.set_shader_parameter("back_crop", Vector4(used.position.x / all.x, used.position.y / all.y,
			used.size.x / all.x, used.size.y / all.y))


## A card at rest in the hand is only `height` high and shows a part of its picture.
func fold(amount: float, height: float) -> void:
	unfolded = amount
	_look.set_shader_parameter("unfolded", amount)
	_look.set_shader_parameter("card", Vector2(whole.x, height))


## The middle of the card, in the parent's coordinates.
func place(centre: Vector2, angle := 0.0, zoom := 1.0) -> void:
	position = centre - pivot_offset
	rotation = angle
	scale = Vector2.ONE * zoom


func _draw() -> void:
	if front != null:
		draw_texture_rect(front, Rect2(Vector2.ZERO, size), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


## The rounding of a card of this width, everywhere the same in proportion; without
## "Karten-Feeling" cards are square, also in the flights of other improvements.
static func corner(width: float) -> float:
	return studio_profile.karten_ecken * width / HAND.x if WipSettings.enabled(WipSettings.CARD_FEEL) else 0.0


## The middle part of a picture that fills a card of this aspect.
static func cut(texture: Texture2D, aspect: float) -> Rect2:
	var all := texture.get_size()
	var used := Vector2(minf(all.x, all.y * aspect), minf(all.y, all.x / aspect))
	return Rect2((all - used) * 0.5, used)


## The sheet of a hero card in the size of the hand, with that hero's back.
static func of(card: HeroCard, color: Color) -> CardPaper:
	var paper := CardPaper.new()
	paper.dress(ActionArt.front(card), HAND)
	paper.cover(TableStyle.hud_portrait(card.owner_id), color)
	return paper


## The back for plain drawing code (decks); the same print as cover() gives the sheet.
static func draw_back(canvas: CanvasItem, box: Rect2, texture: Texture2D, color: Color) -> void:
	canvas.draw_colored_polygon(outline(box, corner(box.size.x)), color.darkened(0.55))
	if texture != null:
		draw_print(canvas, box, texture, cut(texture, box.size.aspect()))
	var line := box.size.x * 0.022
	var edge := outline(box.grow(-line * 0.5), corner(box.size.x) - line * 0.5)
	edge.append(edge[0])
	canvas.draw_polyline(edge, color.lightened(0.25), line, true)


## A part of a picture with the rounded corners of a card.
static func draw_print(canvas: CanvasItem, box: Rect2, texture: Texture2D, part: Rect2) -> void:
	var points := outline(box, corner(box.size.x))
	var uv := PackedVector2Array()
	for point in points:
		uv.append((part.position + (point - box.position) / box.size * part.size) / texture.get_size())
	canvas.draw_colored_polygon(points, Color.WHITE, uv, texture)


## A rounded rect for plain drawing code, clockwise and not closed.
static func outline(box: Rect2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var r := minf(radius, minf(box.size.x, box.size.y) * 0.5)
	var inner := box.grow(-r)
	var middles: Array[Vector2] = [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	for i in 4:
		for step in CORNER_STEPS + 1:
			var angle := PI + i * PI * 0.5 + float(step) / CORNER_STEPS * PI * 0.5
			points.append(middles[i] + Vector2.from_angle(angle) * r)
	return points
