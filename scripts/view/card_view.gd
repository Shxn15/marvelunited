class_name CardView
extends Control
## Handkarte mit zugehörigem Figurenporträt und eigenen Aktionsfarben.
signal card_pressed(card_view: CardView)
signal hover_changed(card_view: CardView, hovering: bool)

const CARD_SIZE := Vector2(185, 242)

var card: HeroCard
var hero_color := Color("#2f7bff")
var interactive := true
## Grundlage im Faecher (wird von HandView gesetzt)
var base_position := Vector2.ZERO
var base_rotation := 0.0
var hovering := false

var _tween: Tween
var _hint: Label


func setup(p_card: HeroCard, p_color: Color, hint_text: String, p_interactive: bool) -> void:
	card = p_card
	hero_color = p_color
	interactive = p_interactive
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	pivot_offset = Vector2(CARD_SIZE.x * 0.5, CARD_SIZE.y)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if interactive else Control.CURSOR_ARROW

	var title := TableStyle.title(card.name.to_upper(), 22, TableStyle.INK)
	title.position = Vector2(6,7)
	title.size = Vector2(CARD_SIZE.x - 12, 31)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if title.get_minimum_size().x > CARD_SIZE.x-16:
		title.add_theme_font_size_override("font_size", 18)
	add_child(title)

	var row := VBoxContainer.new()
	row.position = Vector2(10,48)
	row.size = Vector2(79,67)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 3)
	add_child(row)
	for s in card.symbols:
		row.add_child(_symbol_chip(s))
	if card.has_special():
		row.add_child(_symbol_chip("special"))

	var source: Texture2D = TableStyle.PORTRAITS.get(card.owner_id)
	if card.art != "" and ResourceLoader.exists(card.art):
		source = load(card.art)
	if source:
		var art := TableStyle.icon(source,86)
		art.position = Vector2(92,43)
		add_child(art)

	var footer := PanelContainer.new()
	footer.position = Vector2(6,129)
	footer.size = Vector2(CARD_SIZE.x-12, 81)
	var plate := TableStyle.panel(Color("#081522f0"),4,4)
	footer.add_theme_stylebox_override("panel", plate)
	add_child(footer)
	if card.has_special():
		var st := Label.new()
		st.text = card.special_text
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st.add_theme_font_size_override("font_size", 12)
		footer.add_child(st)
	else:
		var repeat := TableStyle.title("SYMBOLE TEILEN",16,hero_color)
		repeat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		repeat.tooltip_text = "Die nächste Heldenkarte übernimmt die Symbole."
		footer.add_child(repeat)
	_hint = TableStyle.title(hint_text.to_upper(), 15, TableStyle.GOLD)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.position = Vector2(3,213)
	_hint.size = Vector2(CARD_SIZE.x-6,19)
	_hint.visible = false
	add_child(_hint)

	_ignore_mouse_recursive(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	if not interactive:
		modulate = Color(0.85, 0.85, 0.85)


func _draw() -> void:
	var shadow := TableStyle.panel(TableStyle.INK,0,10)
	shadow.shadow_size = 8
	shadow.shadow_color = Color(0,0,0,0.52)
	shadow.set_border_width_all(3)
	shadow.border_color = TableStyle.GOLD if hovering and interactive else hero_color
	draw_style_box(shadow,Rect2(Vector2.ZERO,CARD_SIZE))
	var paper := TableStyle.panel(TableStyle.PAPER,0,5)
	draw_style_box(paper,Rect2(6,6,CARD_SIZE.x-12,33))
	var backdrop := Rect2(6,42,CARD_SIZE.x-12,167)
	draw_rect(backdrop, hero_color.darkened(0.65))
	draw_colored_polygon(PackedVector2Array([Vector2(6,168),Vector2(179,53),Vector2(179,110),Vector2(6,208)]),hero_color.darkened(0.44))
	for x in range(10,177,9):
		for y in range(53,208,9):
			draw_circle(Vector2(x,y),1.25,Color(1,1,1,0.14))


func _symbol_chip(s: String) -> Control:
	var chip := PanelContainer.new()
	var tint := Color("#eaf5fc") if s == "special" else Sym.color(s)
	var sb := TableStyle.panel(tint,1,4)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	chip.add_theme_stylebox_override("panel", sb)
	var text := "SPEZIAL" if s == "special" else Sym.label(s).to_upper()
	var label := TableStyle.title(text, 15, TableStyle.INK if s in [Sym.HEROIC,"special"] else Color.WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.add_child(label)
	return chip


func _ignore_mouse_recursive(node: Node) -> void:
	for c in node.get_children():
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse_recursive(c)


func _gui_input(event: InputEvent) -> void:
	if interactive and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		card_pressed.emit(self)


func apply_base(animate: bool) -> void:
	_animate_to(base_position, base_rotation, 1.0, animate)


func _on_enter() -> void:
	hovering = true
	queue_redraw()
	z_index = 50
	_hint.visible = interactive
	_animate_to(base_position + Vector2(0, -128).rotated(base_rotation * 0.3), 0.0, 1.18, true)
	hover_changed.emit(self, true)


func _on_exit() -> void:
	hovering = false
	queue_redraw()
	z_index = 0
	_hint.visible = false
	_animate_to(base_position, base_rotation, 1.0, true)
	hover_changed.emit(self, false)


func _animate_to(pos: Vector2, rot: float, sc: float, animate: bool) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if not animate:
		position = pos
		rotation = rot
		scale = Vector2(sc, sc)
		return
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", pos, 0.15)
	_tween.tween_property(self, "rotation", rot, 0.15)
	_tween.tween_property(self, "scale", Vector2(sc, sc), 0.15)
