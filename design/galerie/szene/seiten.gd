extends RefCounted
## What hangs on the wall instead of cards: a page of a comic, and a page to read behind glass.
const DIR := "res://design/galerie/szene/"
## The drawing on a printed card.
const DRAWING := Rect2(0.082, 0.150, 0.838, 0.488)


static func sheet(host: Node, dim: Vector2) -> SubViewport:
	var view := SubViewport.new()
	view.transparent_bg = true
	view.size = Vector2i(dim * 2.0)
	view.size_2d_override = Vector2i(dim)
	view.size_2d_override_stretch = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_2d = Viewport.MSAA_4X
	host.add_child(view)
	return view


## Behind glass: a heading, the text, and below it what else is known.
static func to_read(host: Node, dim: Vector2, heading: String, text: String, foot: String, light: Color) -> Texture2D:
	var view := sheet(host, dim)
	var ui: Control = load(DIR + "ui.gd").new()
	view.add_child(ui)
	ui.pane(Rect2(Vector2(3, 3), dim - Vector2(6, 6)), light, {"corner": 24.0, "reach": 90.0, "solid": 0.86})
	ui.text(heading, Vector2(38, 24), 56, GlassKit.PAPER, 0, dim.x - 76.0)
	ui.slant_bar(Vector2(40, 102), 74.0, 5.0, ui.GOLD)
	# As large as it fits; what is longer than that is scrolled.
	var room := dim.y - 126.0 - (78.0 if not foot.is_empty() else 34.0)
	var l: RichTextLabel
	for fs: int in [27, 26, 25, 24, 23, 22, 21]:
		if l != null: l.free()
		l = ui.words(text, Vector2(40, 126), dim.x - 80.0, fs)
		l.add_theme_constant_override("line_separation", 0)
		if l.get_content_height() <= room: break
	if not foot.is_empty():
		ui.line([Vector2(40, dim.y - 66), Vector2(dim.x - 40, dim.y - 66)], Color(0.55, 0.85, 1.0, 0.25), 1.4)
		ui.text(foot, Vector2(40, dim.y - 54), 20, GlassKit.SOFT, 1, dim.x - 80.0)
	return view.get_texture()


## Four drawings of his cards, laid out as a page of a comic.
static func comic(host: Node, dim: Vector2, arts: Array) -> Texture2D:
	var view := sheet(host, dim)
	var page := Page.new()
	page.arts = arts
	page.size = dim
	view.add_child(page)
	return view.get_texture()


class Page extends Control:
	var arts: Array = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#f3f7ff"))
		var g := 13.0
		var w := size.x
		var h := size.y
		# Slanted gutters: wide and narrow, then narrow and wide.
		var mid := h * 0.505
		var tilt := 13.0
		var a := w * 0.60
		var b := w * 0.42
		_panel(0, [Vector2(g, g), Vector2(a + 20, g), Vector2(a - 16, mid - g * 0.5 - tilt * 0.25), Vector2(g, mid - g * 0.5 + tilt)])
		_panel(1, [Vector2(a + 20 + g, g), Vector2(w - g, g), Vector2(w - g, mid - g * 0.5 - tilt), Vector2(a - 16 + g, mid - g * 0.5 - tilt * 0.35)])
		_panel(2, [Vector2(g, mid + g * 0.5 + tilt), Vector2(b - 6, mid + g * 0.5 + tilt * 0.22), Vector2(b + 26, h - g), Vector2(g, h - g)])
		_panel(3, [Vector2(b - 6 + g, mid + g * 0.5 + tilt * 0.12), Vector2(w - g, mid + g * 0.5 - tilt), Vector2(w - g, h - g), Vector2(b + 26 + g, h - g)])

	func _panel(i: int, corners: Array) -> void:
		var art: Texture2D = arts[i % arts.size()]
		var points := PackedVector2Array(corners)
		var box := Rect2(points[0], Vector2.ZERO)
		for p in points: box = box.expand(p)
		# As large as fits, from the middle of the drawing and a little above it.
		var own := art.get_size() * DRAWING.size
		var k := maxf(box.size.x / own.x, box.size.y / own.y)
		var part := box.size / k / art.get_size()
		var from := DRAWING.position + (DRAWING.size - part) * Vector2(0.5, 0.18)
		var uv := PackedVector2Array()
		for p in points: uv.append(from + (p - box.position) / box.size * part)
		draw_polygon(points, PackedColorArray([Color.WHITE]), uv, art)
		points.append(points[0])
		draw_polyline(points, Color("#0a0c18"), 4.5, true)
