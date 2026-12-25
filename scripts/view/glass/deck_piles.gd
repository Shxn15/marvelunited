class_name DeckPiles
extends Control
## WIP "Kartenstapel in 3D" (WipSettings.SOLID_DECKS): the decks of a DeckTray as real stacks
## that lie on the table, as high as they have cards, with their number. The tray keeps its
## places, clicks and flights; it only leaves the painting to this.

const WIDTH := 77.0
## Units of the 3D picture: a card is this wide.
const CARD := Vector2(2.0, 2.0 * 96.0 / 68.0)
const DEEP := 0.046
const LEAN := 40.0
const FIELD := 16.0
const HIGH := 3.6
## Of one stack, in card widths.
const BOX := Vector2(1.7, 1.8)
const GOLD := Color("#ffcf4d")
## Frames after a change in which the picture is taken once more: one that is taken while the
## scene is still being set up (after a restart, for a guest of an online match) stays empty.
const AGAIN := [1, 5, 20, 80]

class Pile extends RefCounted:
	var view := SubViewport.new()
	var picture := TextureRect.new()
	var node: MeshInstance3D
	var stamp := ""
	## Frames since the last change.
	var age := 0
	## Kept until the picture itself is gone: a stack that is freed right after a change still
	## asks for them.
	var materials: Array[Material] = []

var _piles: Array[Pile] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _pile(index: int) -> Pile:
	while _piles.size() <= index:
		var pile := Pile.new()
		pile.view.transparent_bg = true
		pile.view.own_world_3d = true
		pile.view.msaa_3d = Viewport.MSAA_8X
		pile.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(pile.view)
		var camera := Camera3D.new()
		camera.fov = FIELD
		camera.position = Vector3(0, HIGH * 0.30, HIGH * 0.5 / tan(deg_to_rad(FIELD * 0.5)))
		pile.view.add_child(camera)
		pile.picture.texture = pile.view.get_texture()
		pile.picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pile.picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pile.picture.size = BOX * WIDTH
		add_child(pile.picture)
		_piles.append(pile)
	return _piles[index]


## One deck at `box`, the place the tray gives it. Returns the corner for its number.
func show_pile(index: int, box: Rect2, count: int, print_: Texture2D, tint: Color, active: bool, spin: float) -> void:
	var pile := _pile(index)
	var foot := Vector2(box.get_center().x, box.end.y)
	pile.picture.visible = count > 0
	pile.picture.position = foot - Vector2(pile.picture.size.x * 0.5, pile.picture.size.y * 0.80)
	var pixels := Vector2i((pile.picture.size * maxf(1.0, get_global_transform_with_canvas().get_scale().x) * 2.0).ceil())
	var stamp := "%d %s %s %s %v" % [count, print_.get_instance_id() if print_ != null else 0, tint, active, pixels]
	if stamp == pile.stamp:
		return
	pile.stamp = stamp
	if count == 0:
		return
	var values := {"rim": GOLD if active else tint, "lit": 1.0 if active else 0.0, "line": 0.052 if active else 0.030}
	if print_ != null:
		var used := CardPaper.cut(print_, CARD.aspect())
		# The upper part, where the face is.
		used.position.y = 0.0
		var sheet := print_
		var part := print_ as AtlasTexture
		if part != null:
			# A shader sees the whole sheet a back was cut from.
			sheet = part.atlas
			used.position += part.region.position
		var all := sheet.get_size()
		values.merge({"face": sheet, "crop": Vector4(used.position.x / all.x, used.position.y / all.y, used.size.x / all.x, used.size.y / all.y)})
	if pile.node == null:
		pile.node = CardSolid.stack(CARD, 0.15, DEEP, count, values)
		pile.materials = CardSolid.materials(pile.node)
		pile.view.add_child(pile.node)
	else:
		CardSolid.change(pile.node, CARD, 0.15, DEEP, count, values)
	pile.node.basis = Basis(Vector3.RIGHT, deg_to_rad(-LEAN)) * Basis(Vector3.BACK, deg_to_rad(spin))
	pile.node.position = Vector3(0, CARD.y * 0.5 * cos(deg_to_rad(LEAN)), 0) + pile.node.basis.z * DEEP * count
	pile.view.size = pixels
	pile.view.render_target_update_mode = SubViewport.UPDATE_ONCE
	pile.age = 0


func _process(_delta: float) -> void:
	for pile in _piles:
		if pile.age < AGAIN[-1]:
			pile.age += 1
			if pile.node != null and pile.age in AGAIN:
				pile.view.render_target_update_mode = SubViewport.UPDATE_ONCE


func hide_all() -> void:
	for pile in _piles:
		pile.picture.hide()


## The glow and the shadow below a stack; drawn by the tray, so that it lies under all of them.
static func ground(canvas: CanvasItem, box: Rect2, active: bool) -> void:
	var middle := Vector2(box.get_center().x, box.end.y - (34.0 if active else 6.0))
	for i in 7:
		var part := 1.0 - i / 7.0
		if active:
			canvas.draw_circle(middle, 34.0 + 34.0 * part, Color(1.0, 0.70, 0.18, 0.055))
		else:
			canvas.draw_set_transform(middle, 0.0, Vector2(1.0, 0.30))
			canvas.draw_circle(Vector2.ZERO, 30.0 + 24.0 * part, Color(0.0, 0.004, 0.015, 0.10))
			canvas.draw_set_transform(Vector2.ZERO)


## The number at the lower right corner.
static func number(canvas: CanvasItem, box: Rect2, count: int, active: bool) -> void:
	var font := GlassKit.Art._type(0)
	var text := str(count)
	var words := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	var plate := Rect2(0, 0, maxf(words.x + 13.0, 24.0), 21.0)
	plate.position = Vector2(box.get_center().x + WIDTH * 0.5 - plate.size.x * 0.62, box.end.y - 16.0)
	var points := GlassKey.outline(plate, 5.0)
	canvas.draw_colored_polygon(points, Color("#0a1424"))
	points.append(points[0])
	canvas.draw_polyline(points, GOLD if active else GlassKey.LINE, 1.4, true)
	canvas.draw_string(font, plate.position + Vector2((plate.size.x - words.x) * 0.5, 10.5 + (font.get_ascent(18) - font.get_descent(18)) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
