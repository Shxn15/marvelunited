class_name ThreatPreview
extends PanelContainer
## The window of a threat while the pointer rests on its card: name, picture and text.
## ThreatGlass is the newer one.

var title := TableStyle.title("", 18, TableStyle.GOLD)
var art: Texture2D
var _picture := TextureRect.new()
var _details := Label.new()


func _init() -> void:
	add_theme_stylebox_override("panel", TableStyle.tooltip_panel())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Fixed text width: an autowrapped label without one measures itself one word
	# wide on the first frame and stretches the panel to the bottom of the screen.
	title.custom_minimum_size.x = 308
	column.add_child(title)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.custom_minimum_size = Vector2(308, 224)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_picture)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_details.custom_minimum_size.x = 308
	_details.add_theme_font_override("font", TableStyle.body_font)
	_details.add_theme_font_size_override("font_size", 18)
	_details.add_theme_constant_override("line_spacing", 3)
	column.add_child(_details)
	hide()


func present(card: ThreatCard) -> void:
	title.text = card.name
	art = load(card.art) as Texture2D if not card.art.is_empty() and ResourceLoader.exists(card.art) else null
	_picture.texture = art
	_picture.visible = art != null
	_details.text = "%s: %s\n%s" % [card.trigger_text(), card.text, card.progress_text()]
	var explained := preload("res://scripts/view/glossary.gd").lines(card.text, 2)
	if not explained.is_empty():
		_details.text += "\n\n" + explained


func open() -> void:
	pivot_offset = Vector2(size.x, 0)
	preload("res://scripts/view/match_ui.gd").reveal(self)
