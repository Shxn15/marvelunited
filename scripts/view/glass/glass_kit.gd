class_name GlassKit
extends RefCounted
## WIP: building blocks of the glass windows: the window itself, heading strips, the slanted
## lettering of the turn banner for headings and plain upright text for reading.

const Art := preload("res://scripts/view/turn/turn_art.gd")
const UI := preload("res://scripts/view/match_ui.gd")
const WINDOW := preload("res://scripts/view/glass/glass_window.gdshader")
const STRIP := preload("res://scripts/view/glass/glass_strip.gdshader")
const PAPER := Color("#f4fbff")
const SOFT := Color("#a9d4ee")
const MUTED := Color("#7f9cbb")
const CORAL := Color("#ff998c")
const GOLD := Color("#ffd05a")
## Colours of a strip: ground and light.
const THREAT := [Color("#3a1c66"), Color("#a24dff")]
const LOCKED := [Color("#17304f"), Color("#5d86ad")]
const FREE := [Color("#0c5a3c"), Color("#3dffa8")]
static var _counts := RegEx.create_from_string("\\d+ [A-ZÄÖÜ][\\wäöüß-]*")


static func paint(shader: Shader, values: Dictionary) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = shader
	for key: String in values:
		var value: Variant = values[key]
		result.set_shader_parameter(key, Vector3(value.r, value.g, value.b) if value is Color else value)
	return result


static func strip(parent: Control, rect: Rect2, colors: Array) -> ColorRect:
	var node := ColorRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.material = paint(STRIP, {"dim": rect.size, "deep": colors[0], "hot": colors[1]})
	node.position = rect.position
	node.size = rect.size
	parent.add_child(node)
	return node


## One line; longer than `room` it gets smaller.
static func lettering(parent: Control, text: String, at: Vector2, fs: int, color := PAPER, tracking := 0, room := 0.0) -> Label:
	var font := Art._type(tracking)
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", fs if room <= 0.0 else TableStyle.fit(text, font, fs, room))
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	label.reset_size()
	if not label.is_inside_tree():
		# Only the tree gives a label its real size.
		var used := label.get_theme_font_size("font_size")
		label.size = Vector2(ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, used).x), font.get_height(used))
	label.position = at + Vector2(0, (font.get_height(fs) - label.size.y) * 0.5)
	return label


## The soft shadow lettering needs on a picture.
static func shade(label: Label) -> void:
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.02, 0.06, 0.55))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 5)


## Text to read; amounts such as "1 Karte" are bold.
static func body(parent: Control, text: String, width: float, fs := 16, color := PAPER) -> RichTextLabel:
	var label := RichTextLabel.new()
	var bold := FontVariation.new()
	bold.base_font = UI.body
	bold.variation_embolden = 0.7
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("normal_font", UI.body)
	label.add_theme_font_override("bold_font", bold)
	label.add_theme_font_size_override("normal_font_size", fs)
	label.add_theme_font_size_override("bold_font_size", fs)
	label.add_theme_color_override("default_color", color)
	label.add_theme_constant_override("line_separation", 3)
	label.custom_minimum_size.x = width
	label.size.x = width
	label.text = _counts.sub(text, "[b]$0[/b]", true)
	parent.add_child(label)
	return label


## The glass behind the content of a window. It grows and shrinks softly with it.
class Backing extends Control:
	const PAD := 40.0
	## From the content to the edge of the window.
	var margin := Vector4.ZERO
	var _glass := ColorRect.new()
	var _copy := BackBufferCopy.new()
	var _height := -1.0

	func _init(room: Vector4, picture: Texture2D = null, head := 0.0) -> void:
		margin = room
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glass.material = GlassKit.paint(WINDOW, {})
		add_child(_copy)
		add_child(_glass)
		show_picture(picture, head)

	func show_picture(picture: Texture2D, head: float) -> void:
		var glass := _glass.material as ShaderMaterial
		glass.set_shader_parameter("art", picture)
		glass.set_shader_parameter("head", head if picture != null else 0.0)

	## Takes the height of the content at once, for a window that opens.
	func settle() -> void:
		_height = -1.0

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var dim := size + Vector2(margin.x + margin.z, margin.y + margin.w)
		_height = dim.y if _height < 0.0 else lerpf(_height, dim.y, 1.0 - exp(-delta * 11.0))
		dim.y = _height
		_glass.position = -Vector2(margin.x, margin.y) - Vector2.ONE * PAD
		_glass.size = dim + Vector2.ONE * PAD * 2.0
		_copy.rect = Rect2(_glass.position, _glass.size).grow(30.0)
		(_glass.material as ShaderMaterial).set_shader_parameter("dim", dim)
