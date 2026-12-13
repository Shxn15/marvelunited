class_name TableStyle
extends RefCounted
## Gemeinsame Typografie und Spielfarben für Karten, Storyline und Tableau.

# Als Originaldateien laden. Das vermeidet einen sporadischen Konflikt
# im parallelen Font-Import bei einer frischen Godot-Installation.
static var display_font := _font("BarlowCondensed-Bold")
static var body_font := _font("Manrope-Regular")
const PORTRAITS := {
	"iron_man": preload("res://assets/heroes/iron_man/portrait.png"),
	"black_widow": preload("res://assets/heroes/black_widow/portrait.png"),
	"ultron": preload("res://assets/textures/portraits/ultron.png")
}
const PAPER := Color("#edf6ff")
const MUTED := Color("#a2bfd5")
const GOLD := Color("#ffcf52")
const INK := Color("#091420")
const RULE := Color("#28415a")


static var _custom_textures: Dictionary = {}

static func hero_art(relative: String) -> Texture2D:
	var packaged := "res://assets/textures/" + relative
	if ResourceLoader.exists(packaged):
		return load(packaged) as Texture2D
	if _custom_textures.has(relative):
		return _custom_textures[relative]
	var base := OS.get_data_dir()
	if OS.get_name() == "Windows" and not OS.get_environment("APPDATA").is_empty():
		base = OS.get_environment("APPDATA")
	var path := base.path_join("Marvel United").path_join("Hero Art").path_join(relative)
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_custom_textures[relative] = tex
	return tex


## Canonical per-hero layout, with compatibility for the previously supplied local art pack.
static func hero_texture(id: String, relative: String) -> Texture2D:
	var root := "res://assets/heroes/" + id + "/"
	var stems: Array[String] = [relative.get_basename()]
	var title := id.capitalize().replace(" ", "_")
	var dashed := title.replace("_", "-")
	var legacy_stems: Array[String] = []
	if relative.get_file().get_basename() == "portrait":
		stems.append_array([title + "_Back", dashed + "_Back", title + "_Hero", dashed + "_Hero"])
		legacy_stems.append("portraits/" + id)
	elif relative.begins_with("cards/"):
		var number := relative.get_file().get_basename().to_int()
		if number > 0:
			stems.append_array(["cards/%d" % number, "cards/%s_%d" % [title, number],
				"cards/%s_%d" % [dashed, number], "cards/%s_%d" % [id, number]])
			legacy_stems.append("cards/%s_%d" % [id, number])
	# Godot's imported textures work in both the editor and exported EXE.
	for stem in stems:
		for ext in ["webp", "png", "jpg", "jpeg", "PNG", "JPG", "WEBP"]:
			var packaged: String = root + stem + "." + str(ext)
			if ResourceLoader.exists(packaged):
				return load(packaged) as Texture2D
	for stem in legacy_stems:
		for ext in ["webp", "png", "jpg", "jpeg", "PNG", "JPG", "WEBP"]:
			var texture: Texture2D = hero_art(stem + "." + str(ext))
			if texture != null:
				return texture
	return null


static func portrait(id: String) -> Texture2D:
	if PORTRAITS.has(id):
		return PORTRAITS[id]
	return hero_texture(id, "portrait.webp")


static func _font(file_name: String) -> FontFile:
	var font := FontFile.new()
	font.data = FileAccess.get_file_as_bytes("res://assets/fonts/%s.ttf" % file_name)
	return font


static func panel(color: Color, padding := 0, radius := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_content_margin_all(padding)
	style.set_corner_radius_all(radius)
	return style


static func title(text: String, size: int, color := PAPER) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", display_font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


static func icon(texture: Texture2D, width: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(width,width)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font
	t.default_font_size = 14
	t.set_font("bold_font", "RichTextLabel", display_font)
	t.set_color("default_color", "RichTextLabel", PAPER)
	t.set_color("font_color", "Button", PAPER)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_font("font","Button",display_font)
	t.set_font_size("font_size","Button",18)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var st := panel(Color("#1b354c"), 8, 5)
		st.content_margin_left = 12
		st.content_margin_right = 12
		st.border_color = Color("#33516d")
		st.set_border_width_all(1)
		if state == "hover" or state == "pressed":
			st.bg_color = Color("#245177")
			st.border_color = Color("#75d4ff")
		if state == "focus":
			st.bg_color = Color.TRANSPARENT
			st.border_color = GOLD
		t.set_stylebox(state, "Button", st)
	return t
