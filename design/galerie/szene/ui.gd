extends "res://design/hauptmenue/szene/ui.gd"
## Concept of the selection: what it needs beside the glass of the main menu.
const Face := preload("res://design/auswahl/szene/gesicht.gd")
const PALE := Color("#d9f1ff")


func picture(texture: Texture2D, rect: Rect2, tint := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = texture
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate = tint
	add_child(r)
	r.position = rect.position
	r.size = rect.size
	return r


## A soft dark place behind letters. `half_of`: where it ends, in parts of the picture.
func calm(middle: Vector2, half_of: Vector2, most: float) -> void:
	var rect := ColorRect.new()
	rect.size = size
	var s := Shader.new()
	s.code = "shader_type canvas_item;
uniform vec2 middle; uniform vec2 half_of; uniform float most;
void fragment() {
	vec2 d = (UV - middle) / half_of;
	COLOR = vec4(0.010, 0.004, 0.020, most * exp(-dot(d, d) * 1.5));
}"
	rect.material = Kit.paint(s, {"middle": middle, "half_of": half_of, "most": most})
	add_child(rect)


func line(points: Array, color: Color, wide: float) -> void:
	var l := Line2D.new()
	l.points = PackedVector2Array(points)
	l.width = wide
	l.default_color = color
	l.antialiased = true
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(l)


func slant_bar(at: Vector2, long: float, high: float, color: Color) -> void:
	var bar := Polygon2D.new()
	var lean := high * 0.30
	bar.polygon = PackedVector2Array([at + Vector2(lean, 0), at + Vector2(long + lean, 0), at + Vector2(long, high), at + Vector2(0, high)])
	bar.color = color
	bar.antialiased = true
	add_child(bar)


func sign_key(kind: String, rect: Rect2) -> void:
	key("", rect)
	var c := rect.get_center()
	match kind:
		"back":
			line([c + Vector2(4, -9), c + Vector2(-5, 0), c + Vector2(4, 9)], PALE, 3.2)
		"search":
			var ring := []
			for i in 25: ring.append(c + Vector2(-2.5, -2.5) + Vector2.from_angle(TAU * i / 24.0) * 7.0)
			line(ring, PALE, 2.6)
			line([c + Vector2(2.8, 2.8), c + Vector2(9.5, 9.5)], PALE, 3.2)
		"star":
			var star := []
			for i in 11: star.append(c + Vector2.UP.rotated(TAU * i / 10.0) * (10.5 if i % 2 == 0 else 4.6))
			line(star, PALE, 2.0)
		"dice":
			line([c + Vector2(-9, -9), c + Vector2(9, -9), c + Vector2(9, 9), c + Vector2(-9, 9), c + Vector2(-9, -9)], PALE, 2.4)
			for d: Vector2 in [Vector2(-4, -4), Vector2.ZERO, Vector2(4, 4)]:
				dot(c + d, 1.9, PALE)
		"filter": sliders(c)
		"up", "down":
			var way := 1.0 if kind == "up" else -1.0
			line([c + Vector2(-9, 4 * way), c + Vector2(0, -5 * way), c + Vector2(9, 4 * way)], PALE, 3.2)


## Three sliders.
func sliders(c: Vector2) -> void:
	for i in 3:
		var y := c.y - 7.0 + i * 7.0
		line([Vector2(c.x - 10, y), Vector2(c.x + 10, y)], PALE, 2.0)
		dot(Vector2(c.x + [4.0, -5.0, 1.0][i], y), 3.3, PALE)


func dot(at: Vector2, radius: float, color: Color) -> void:
	var round_of := Polygon2D.new()
	var pts := PackedVector2Array()
	for j in 32: pts.append(at + Vector2.from_angle(TAU * j / 32.0) * radius)
	round_of.polygon = pts
	round_of.color = color
	round_of.antialiased = true
	add_child(round_of)


func face(texture: Texture2D, rect: Rect2, more := {}) -> Control:
	var f := Face.new(texture, rect)
	for k: String in more:
		f.set(k, more[k])
	add_child(f)
	return f


## A plate as in the main menu, golden where it is the chosen one.
func plate(rect: Rect2, picked := false, hot := SKY) -> void:
	var p := ColorRect.new()
	p.material = Kit.paint(_entry, {"dim": rect.size, "hot": HOT if picked else hot, "pick": 1.0 if picked else 0.0})
	p.position = rect.position - Vector2.ONE * 24.0
	p.size = rect.size + Vector2.ONE * 48.0
	add_child(p)


## The one golden button.
func go(rect: Rect2, title: String) -> void:
	plate(rect, true)
	var l := text(title, Vector2.ZERO, 66, INK)
	l.position = Vector2(rect.position.x + 34.0, rect.get_center().y - l.size.y * 0.5 - 2.0)
	arrow(Vector2(rect.end.x - 40.0, rect.get_center().y), INK, 34.0)


## Two, three or four heroes.
func sizes(at: Vector2, chosen: int) -> void:
	for i in 3:
		var rect := Rect2(at + Vector2(i * 54, 0), Vector2(48, 44))
		var on := i + 2 == chosen
		var key_of := key("", rect)
		if on:
			var look := GlassKey.make(Color("#ffe9a8"), Color("#ffc22e"))
			for state: String in ["normal", "hover"]:
				key_of.add_theme_stylebox_override(state, look)
		center_text(str(i + 2), rect.get_center().x, rect.position.y + 4.0, 29, INK if on else Kit.SOFT)


## Text to read, with a soft shadow.
func words(line_of: String, at: Vector2, wide: float, fs := 19, color := Kit.PAPER) -> RichTextLabel:
	var l := Kit.body(self, line_of, wide, fs, color)
	l.position = at
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 5)
	return l
