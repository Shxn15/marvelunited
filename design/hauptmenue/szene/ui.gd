extends Control
## Concept: everything on the glass of the main menu, in the units of a 1600 x 900 picture.
const DIR := "res://design/hauptmenue/szene/"
const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const SKY := Color("#80e6ff")
const GOLD := Color("#ffd05a")
const HOT := Color("#ffbf2e")
const CORAL := Color("#ff6a70")
const INK := Color("#1d1300")
var _entry: Shader


func _init() -> void:
	size = Vector2(1600, 900)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = TableStyle.theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_entry = Shader.new()
	_entry.code = FileAccess.get_file_as_string(DIR + "sh/eintrag.gdshader")


## Darker where letters stand: on the left and at the foot.
func shade(left := 0.60, foot := 0.80, top := 0.30, right := 0.66) -> void:
	var rect := ColorRect.new()
	rect.size = size
	var s := Shader.new()
	s.code = "shader_type canvas_item;
uniform float left; uniform float foot; uniform float top; uniform float right;
void fragment() {
	float a = left * (1.0 - smoothstep(0.02, 0.40, UV.x + (UV.y - 0.5) * 0.10));
	a = max(a, foot * smoothstep(0.78, 1.0, UV.y));
	a = max(a, top * smoothstep(0.16, 0.0, UV.y));
	vec2 low = (UV - vec2(0.90, 0.80)) * vec2(2.6, 4.6);
	a = max(a, right * exp(-dot(low, low)));
	COLOR = vec4(0.003, 0.010, 0.028, a);
}"
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("left", left)
	m.set_shader_parameter("foot", foot)
	m.set_shader_parameter("top", top)
	m.set_shader_parameter("right", right)
	rect.material = m
	add_child(rect)


func pane(rect: Rect2, light := SKY, more := {}) -> GlassPane:
	var p := GlassPane.new(rect, {"corner": 15.0, "reach": 44.0, "light": light}.merged(more, true))
	add_child(p)
	return p


func text(words: String, at: Vector2, fs: int, color := Kit.PAPER, tracking := 0, room := 0.0, shaded := false) -> Label:
	var l := Kit.lettering(self, words, at, fs, color, tracking, room)
	if shaded:
		Kit.shade(l)
	return l


func right_text(words: String, right: float, y: float, fs: int, color := Kit.PAPER, tracking := 0, shaded := false) -> Label:
	var l := text(words, Vector2(0, y), fs, color, tracking, 0.0, shaded)
	l.position.x = right - l.size.x
	return l


func center_text(words: String, middle: float, y: float, fs: int, color := Kit.PAPER, tracking := 0, shaded := false) -> Label:
	var l := text(words, Vector2(0, y), fs, color, tracking, 0.0, shaded)
	l.position.x = middle - l.size.x * 0.5
	return l


func logo(rect: Rect2) -> void:
	var brand := preload("res://scripts/view/brand.gd").new()
	add_child(brand)
	brand.position = rect.position
	brand.size = rect.size


func entry(rect: Rect2, title: String, under: String, fs: int, picked := false, hot := SKY) -> void:
	var plate := ColorRect.new()
	plate.material = Kit.paint(_entry, {"dim": rect.size, "hot": HOT if picked else hot, "pick": 1.0 if picked else 0.0})
	plate.position = rect.position - Vector2.ONE * 24.0
	plate.size = rect.size + Vector2.ONE * 48.0
	add_child(plate)
	var x := rect.position.x + 50.0
	var font := Kit.Art._type(0)
	var high := font.get_height(fs)
	var both := high * 0.84 + 21.0
	var y := rect.position.y + (rect.size.y - both) * 0.5 - high * 0.10
	text(title, Vector2(x, y), fs, INK if picked else Kit.PAPER)
	text(under, Vector2(x + 2.0, y + high * 0.90), 17, Color(INK, 0.85) if picked else Kit.SOFT, 1, rect.size.x - 80.0)
	if picked:
		arrow(Vector2(rect.end.x - 50.0, rect.get_center().y), INK)


func arrow(middle: Vector2, color: Color, dim := 30.0) -> void:
	var sign := TextureRect.new()
	sign.texture = preload("res://assets/gui/glass/forward.png")
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.modulate = color
	add_child(sign)
	sign.size = Vector2.ONE * dim
	sign.position = middle - sign.size * 0.5


func key(words: String, rect: Rect2, fs := 16, hot := Color.TRANSPARENT) -> Button:
	var b := LobbyKit.key(self, words, rect, fs, null, hot)
	return b


func split(x: float, top: float, foot: float, color := Color(0.55, 0.80, 1.0, 0.28)) -> void:
	var line := Line2D.new()
	line.antialiased = true
	line.width = 1.4
	line.default_color = color
	var lean := (foot - top) * 0.14
	line.points = PackedVector2Array([Vector2(x + lean, top), Vector2(x - lean, foot)])
	add_child(line)


## The rail at the foot.
func rail(words: Array, last: String) -> void:
	pane(Rect2(12, 836, 1576, 52), SKY, {"corner": 16.0, "reach": 70.0, "solid": 0.88})
	var x := 56.0
	for i in words.size():
		var l := text(words[i], Vector2(x, 846), 20, Kit.PAPER, 1)
		x += l.size.x + 34.0
		if i < words.size() - 1:
			split(x, 849, 875)
			x += 34.0
	right_text(last, 1546, 846, 20, Kit.MUTED, 1)


## Level and rank of the player.
func badge(level: int, rank: String, into: int, needed: int) -> void:
	var box := Rect2(1274, 24, 302, 78)
	pane(box, GOLD, {"corner": 16.0, "reach": 40.0, "solid": 0.62})
	center_text(str(level), box.position.x + 43, box.position.y + 8, 46, GOLD)
	split(box.position.x + 84, box.position.y + 12, box.position.y + 66, Color(1.0, 0.82, 0.36, 0.45))
	text(rank, box.position + Vector2(106, 8), 25, Kit.PAPER)
	right_text("%d / %d" % [into, needed], box.end.x - 20, box.position.y + 44, 14, Kit.SOFT, 1)
	var from := box.position + Vector2(103, 50)
	var long := 104.0
	for part: Array in [[long, Color(0.55, 0.72, 0.88, 0.22)], [long * into / needed, GOLD]]:
		var bar := Polygon2D.new()
		bar.polygon = PackedVector2Array([from + Vector2(3, 0), from + Vector2(part[0] + 3, 0), from + Vector2(part[0], 9), from + Vector2(0, 9)])
		bar.color = part[1]
		bar.antialiased = true
		add_child(bar)


## The opponent of the day below its giant, or what else the chosen entry is about.
func daily(title: String, line: String, over := "GEGNER DES TAGES", todo := "HERAUSFORDERN", hot := CORAL) -> void:
	right_text(over, 1546, 612, 20, hot.lightened(0.12), 3, true)
	right_text(title, 1548, 632, 76, Kit.PAPER, 0, true)
	var about := Kit.body(self, line, 520.0, 17, Color("#ffd9d6") if hot == CORAL else Color("#d3ecff"))
	about.text = "[right]" + about.text + "[/right]"
	about.position = Vector2(1546 - 520, 728)
	about.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	about.add_theme_constant_override("shadow_offset_y", 2)
	about.add_theme_constant_override("shadow_outline_size", 5)
	if not todo.is_empty():
		key(todo, Rect2(1340, 764, 206, 48), 20, hot)
