class_name WallPages
extends RefCounted
## What hangs on the wall of the gallery beside pictures: a page of a comic out of the drawings on the
## cards of a hero, and a page to read behind glass. Each is drawn once, twice as sharp as the canvas.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
## The drawing on a printed card.
const DRAWING := Rect2(0.082, 0.150, 0.838, 0.488)


static func sheet(host: Node, dim: Vector2) -> SubViewport:
	var view := SubViewport.new()
	view.transparent_bg = true
	view.disable_3d = true
	view.size = Vector2i(dim * 2.0)
	view.size_2d_override = Vector2i(dim)
	view.size_2d_override_stretch = true
	view.msaa_2d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	host.add_child(view)
	return view


## A page to read: a heading, the text, and at the foot what else is known. What does not fit is
## scrolled with scroll().
class ToRead extends RefCounted:
	var view: SubViewport
	var _body: RichTextLabel
	var _room := 0.0
	var _paper := Control.new()
	var _thumb := ColorRect.new()
	var _off := 0.0

	func _init(host: Node, dim: Vector2, heading: String, text: String, foot := "", light := LobbyKit.SKY) -> void:
		view = WallPages.sheet(host, dim)
		var glass := Control.new()
		view.add_child(glass)
		LobbyKit.pane(glass, Rect2(Vector2(3, 3), dim - Vector2(6, 6)), light, {"corner": 24.0, "reach": 90.0, "solid": 0.86})
		Kit.lettering(glass, heading, Vector2(38, 24), 56, Kit.PAPER, 0, dim.x - 76.0)
		var bar := Polygon2D.new()
		bar.polygon = PackedVector2Array([Vector2(41.5, 102), Vector2(115.5, 102), Vector2(114, 107), Vector2(40, 107)])
		bar.color = Kit.GOLD
		glass.add_child(bar)
		_room = dim.y - 126.0 - (78.0 if not foot.is_empty() else 34.0)
		_paper.clip_contents = true
		_paper.position = Vector2(40, 126)
		_paper.size = Vector2(dim.x - 80.0, _room)
		glass.add_child(_paper)
		# As large as it fits.
		for fs: int in [27, 26, 25, 24, 23, 22, 21]:
			if _body != null:
				_body.free()
			_body = Kit.body(_paper, text, dim.x - 80.0, fs)
			_body.add_theme_constant_override("line_separation", 0)
			if _body.get_content_height() <= _room:
				break
		_thumb.color = LobbyKit.SKY
		glass.add_child(_thumb)
		if not foot.is_empty():
			var line := ColorRect.new()
			line.color = Color(0.55, 0.85, 1.0, 0.25)
			line.position = Vector2(40, dim.y - 66)
			line.size = Vector2(dim.x - 80.0, 1.4)
			glass.add_child(line)
			Kit.lettering(glass, foot, Vector2(40, dim.y - 54), 20, Kit.SOFT, 1, dim.x - 80.0)
		scroll(0.0)

	## How far it can be scrolled.
	func rest() -> float:
		return maxf(0.0, _body.get_content_height() - _room)

	func scroll(by: float) -> void:
		_off = clampf(_off + by, 0.0, rest())
		_body.position.y = -_off
		_thumb.visible = rest() > 0.0
		var all := _room + rest()
		_thumb.position = Vector2(_paper.position.x + _paper.size.x + 16.0, _paper.position.y + _room * _off / all)
		_thumb.size = Vector2(3.0, _room * _room / all)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Four drawings laid out as a page of a comic, with slanted gutters.
class Comic extends Control:
	var arts: Array = []

	func _init(p_arts: Array, dim: Vector2) -> void:
		arts = p_arts
		size = dim
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#f3f7ff"))
		var g := 13.0
		var w := size.x
		var h := size.y
		var mid := h * 0.505
		var tilt := 13.0
		var a := w * 0.60
		var b := w * 0.42
		_panel(0, [Vector2(g, g), Vector2(a + 20, g), Vector2(a - 16, mid - g * 0.5 - tilt * 0.25), Vector2(g, mid - g * 0.5 + tilt)])
		_panel(1, [Vector2(a + 20 + g, g), Vector2(w - g, g), Vector2(w - g, mid - g * 0.5 - tilt), Vector2(a - 16 + g, mid - g * 0.5 - tilt * 0.35)])
		_panel(2, [Vector2(g, mid + g * 0.5 + tilt), Vector2(b - 6, mid + g * 0.5 + tilt * 0.22), Vector2(b + 26, h - g), Vector2(g, h - g)])
		_panel(3, [Vector2(b - 6 + g, mid + g * 0.5 + tilt * 0.12), Vector2(w - g, mid + g * 0.5 - tilt), Vector2(w - g, h - g), Vector2(b + 26 + g, h - g)])

	func _panel(index: int, corners: Array) -> void:
		var art: Texture2D = arts[index % arts.size()]
		var points := PackedVector2Array(corners)
		var box := Rect2(points[0], Vector2.ZERO)
		for point in points:
			box = box.expand(point)
		# As large as it fits, from the middle of the drawing and a little above it.
		var own := art.get_size() * DRAWING.size
		var k := maxf(box.size.x / own.x, box.size.y / own.y)
		var part := box.size / k / art.get_size()
		var from := DRAWING.position + (DRAWING.size - part) * Vector2(0.5, 0.18)
		var uv := PackedVector2Array()
		for point in points:
			uv.append(from + (point - box.position) / box.size * part)
		draw_polygon(points, PackedColorArray([Color.WHITE]), uv, art)
		points.append(points[0])
		draw_polyline(points, Color("#0a0c18"), 4.5, true)
