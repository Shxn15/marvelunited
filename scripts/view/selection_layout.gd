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


static func make_option(parent: Control, rect: Rect2, initial: String, items: Array) -> OptionButton:
	var option := OptionButton.new()
	option.add_item(initial)
	for item in items:
		option.add_item(str(item))
	style_option(option,16)
	option.fit_to_longest_item = false
	option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place(parent,option,rect)
	return option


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


static func style_check(check: CheckButton) -> void:
	check.add_theme_icon_override("checked",HudSkin.art("check_on_normal"))
	check.add_theme_icon_override("unchecked",HudSkin.art("check_off_normal"))
	check.add_theme_icon_override("checked_disabled",HudSkin.art("check_on_normal"))
	check.add_theme_icon_override("unchecked_disabled",HudSkin.art("check_off_normal"))


static func selected_filter_value(option: OptionButton) -> String:
	return "" if option.selected <= 0 else option.get_item_text(option.selected)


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


static func draw_rule(canvas: Control, y: int) -> void:
	make_line(canvas,Rect2(77,y,1444,2))
	make_line(canvas,Rect2(77,y-1,70,4),TableStyle.LILAC)


## Inclusive visible range, including the existing off-screen buffer.
static func hero_window(left: float, width: float, count: int, padding: float, step: float, rows: int, buffer: int) -> Vector2i:
	if count <= 0:
		return Vector2i(-1, -1)
	var first := clampi((floori((left - padding) / step) - buffer) * rows, 0, count - 1)
	var last := clampi((ceili((left + width - padding) / step) + buffer + 1) * rows - 1, first, count - 1)
	return Vector2i(first, last)


static func foe_window(left: float, width: float, count: int, step: float) -> Vector2i:
	if count <= 0:
		return Vector2i(-1, -1)
	var first := clampi(floori(left / step) - 1, 0, count - 1)
	var last := clampi(ceili((left + width) / step), first, count - 1)
	return Vector2i(first, last)
