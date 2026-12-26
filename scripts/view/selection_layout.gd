extends RefCounted
## Stateless layout and widget helpers shared by the selection view.

static func make_search_box(parent: Control, hint: String, rect: Rect2) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = hint
	field.clear_button_enabled = true
	field.add_theme_font_override("font",TableStyle.body_font)
	field.add_theme_font_size_override("font_size",16)
	var bg := TableStyle.panel(Color("#102b50"),8,5)
	bg.set_border_width_all(1)
	bg.border_color = TableStyle.LILAC
	field.add_theme_stylebox_override("normal",bg)
	field.add_theme_color_override("font_color",Color.WHITE)
	field.add_theme_color_override("font_placeholder_color",TableStyle.MUTED)
	place(parent,field,rect)
	return field


static func style_button(button: Button, skin: String, fs: int) -> void:
	var primary := skin != "ice"
	HudSkin.button(button,"btn_primary" if primary else "btn_paper",fs,HudSkin.PAPER if primary else HudSkin.INK)
	var focus := TableStyle.panel(Color.TRANSPARENT,0,4)
	focus.border_color = TableStyle.GOLD
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus",focus)


static func style_option(option: OptionButton, fs := 16) -> void:
	style_button(option,"ice",fs)
	HudSkin.menu(option.get_popup())


static func style_scroll(scroll: ScrollContainer) -> void:
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	HudSkin.scrollbar(scroll.get_v_scroll_bar())


static func style_dialog(dialog: AcceptDialog) -> void:
	dialog.theme = TableStyle.theme()
	HudSkin.dialog(dialog)


static func make_canvas(parent: Control) -> Control:
	var canvas := Control.new()
	parent.add_child(canvas)
	canvas.set_anchors_preset(Control.PRESET_CENTER)
	canvas.offset_left = -800
	canvas.offset_top = -450
	canvas.offset_right = 800
	canvas.offset_bottom = 450
	return canvas


static func place(parent: Control, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size


static func make_label(parent: Control, text: String, fs: int, rect: Rect2, tint := Color.WHITE, font: Font = null) -> Label:
	var label := TableStyle.title(text,fs,tint)
	if font:
		label.add_theme_font_override("font",font)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(parent,label,rect)
	return label


static func make_button(parent: Control, text: String, rect: Rect2, skin := "ice", fs := 23) -> Button:
	var button := Button.new()
	button.text = text
	style_button(button,skin,fs)
	place(parent,button,rect)
	return button


static func make_line(parent: Control, rect: Rect2, ink := Color("#ceecff55")) -> void:
	var line := ColorRect.new()
	line.color = ink
	place(parent,line,rect)
