class_name DiscardStage
extends Control
## WIP "Abwurf-Modus" (WipSettings.DISCARD): while a hero discards for damage the
## board darkens and a large notice above the hand names the hero (portrait, name and
## colour), counts the discards ("ABWURF 1 VON 2"), names the heroes hit next in order
## and warns when the discards end in a K.O. Purely presentation: the outlook comes
## from HeroDamage.discard_outlook().

const RED := Color("#ff4a3d")
const DIM := Color(0.01, 0.02, 0.06, 0.58)
## Keep the notice above a hovered, fully raised hand card and its caption.
const ABOVE_HAND := 362.0

var dim: ColorRect
var hero: HeroState
var _panel: PanelContainer
var _stripe: ColorRect
var _portrait_slot: Control
var _name: Label
var _counter: Label
var _detail: Label
var _next: Label
var _warning: PanelContainer
var _warning_text: Label
var _fade: Tween


func build(root: Control) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim = ColorRect.new()
	dim.name = "DiscardDim"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.color = Color(DIM, 0.0)
	dim.hide()
	# Behind every HUD widget: only the 3D board gets darker.
	root.add_child(dim)
	root.move_child(dim, 0)
	_panel = PanelContainer.new()
	var style := HudSkin.panel("panel_dark")
	style.set_content_margin_all(16)
	style.content_margin_left = 20
	_panel.add_theme_stylebox_override("panel", style)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	_stripe = ColorRect.new()
	_stripe.custom_minimum_size = Vector2(8, 0)
	_stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_stripe)
	_portrait_slot = Control.new()
	_portrait_slot.custom_minimum_size = Vector2(78, 78)
	_portrait_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_portrait_slot)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.custom_minimum_size.x = 470
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(heading)
	_name = TableStyle.title("", 34)
	_name.add_theme_font_override("font", HudSkin.italic)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_name)
	_counter = TableStyle.title("", 24, TableStyle.GOLD)
	_counter.add_theme_font_override("font", HudSkin.heading)
	heading.add_child(_counter)
	_detail = TableStyle.title("", 19)
	_detail.add_theme_font_override("font", TableStyle.body_font)
	text.add_child(_detail)
	_next = TableStyle.title("", 18, TableStyle.MUTED)
	_next.add_theme_font_override("font", TableStyle.body_font)
	text.add_child(_next)
	_warning = PanelContainer.new()
	_warning.add_theme_stylebox_override("panel", TableStyle.skin("ruby", 12))
	_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_warning)
	_warning_text = TableStyle.title("", 19, Color.WHITE)
	_warning_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warning_text.custom_minimum_size.x = 560
	_warning.add_child(_warning_text)
	column.minimum_size_changed.connect(_place.call_deferred)
	resized.connect(_place)
	hide()


## outlook: HeroDamage.discard_outlook(); empty hides the stage.
func show_outlook(outlook: Dictionary, villain: VillainState, on_phone := false) -> void:
	if outlook.is_empty():
		hide_stage()
		return
	var h: HeroState = outlook.hero
	if h != hero:
		hero = h
		for child in _portrait_slot.get_children():
			child.queue_free()
		_portrait_slot.add_child(HudSkin.Portrait.new(h.id, h.warm_frame))
	_stripe.color = h.color
	_name.text = h.name.to_upper()
	_name.add_theme_color_override("font_color", h.color.lightened(0.25))
	var steps := int(outlook.steps)
	_counter.text = "ABWURF %d VON %d" % [int(outlook.step), steps] if steps > 1 else "1 SCHADEN"
	_detail.text = "erleidet Schaden. Zieh am Handy eine Karte hoch: Sie kommt unter dein Deck." if on_phone \
		else "erleidet Schaden. Klicke eine Handkarte an: Sie kommt unter dein Deck."
	var later: Array = outlook.get("later", [])
	_next.text = "Danach: " + ", dann ".join(later.map(func(other: HeroState) -> String: return other.name)) if not later.is_empty() else ""
	_next.visible = not later.is_empty()
	_warning.visible = bool(outlook.get("knock_out", false))
	if _warning.visible:
		var text := "LETZTE KARTE! %s WIRD K.O.  %s" % [h.name.to_upper(), villain.ko_text]
		if villain.ko_limit > 0:
			text += "  K.O.-Marker %d/%d." % [villain.ko_count + 1, villain.ko_limit]
		_warning_text.text = text
	if not visible:
		show()
		dim.show()
		_fade_to(1.0)
	_place()


func hide_stage() -> void:
	if not visible:
		return
	hero = null
	hide()
	_fade_to(0.0)


func _fade_to(target: float) -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	_fade = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fade.tween_property(dim, "color:a", DIM.a * target, 0.22)
	if target <= 0.0:
		_fade.tween_callback(dim.hide)


func _place() -> void:
	_panel.reset_size()
	_panel.position = Vector2(roundf((size.x - _panel.size.x) * 0.5), roundf(size.y - ABOVE_HAND - _panel.size.y))
