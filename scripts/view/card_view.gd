class_name CardView
extends Control
## Darstellung einer Heldenkarte (Platzhalter-Layout, spaeter durch Kartenbild ersetzbar:
## HeroCard.art -> wird als Hintergrundbild verwendet, falls vorhanden).

signal card_pressed(card_view: CardView)
signal hover_changed(card_view: CardView, hovering: bool)

const CARD_SIZE := Vector2(170, 240)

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

	var bg := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = hero_color.darkened(0.55)
	sb.border_color = hero_color.lightened(0.25)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 6
	bg.add_theme_stylebox_override("panel", sb)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	if card.art != "" and ResourceLoader.exists(card.art):
		var art := TextureRect.new()
		art.texture = load(card.art)
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(art)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 10
	box.offset_right = -10
	box.offset_top = 8
	box.offset_bottom = -10
	box.add_theme_constant_override("separation", 6)
	add_child(box)

	var title := Label.new()
	title.text = card.name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 4)
	box.add_child(title)

	# Symbolleiste oben (sichtbar, auch wenn die Karte im Faecher halb verdeckt ist).
	# Diese Symbole darf auch der naechste Held nutzen.
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)
	if card.symbols.is_empty():
		var none := Label.new()
		none.text = "keine Symbole"
		none.add_theme_font_size_override("font_size", 12)
		none.modulate = Color(1, 1, 1, 0.6)
		row.add_child(none)
	for s in card.symbols:
		row.add_child(_symbol_chip(s))

	if card.has_special():
		var sp := PanelContainer.new()
		var ssb := StyleBoxFlat.new()
		ssb.bg_color = Color(0, 0, 0, 0.35)
		ssb.set_corner_radius_all(6)
		ssb.set_content_margin_all(6)
		sp.add_theme_stylebox_override("panel", ssb)
		var st := Label.new()
		st.text = card.special_text
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st.add_theme_font_size_override("font_size", 13)
		st.custom_minimum_size = Vector2(CARD_SIZE.x - 32, 0)
		sp.add_child(st)
		box.add_child(sp)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)

	_hint = Label.new()
	_hint.text = hint_text
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_color_override("font_color", Color("#ffd54f"))
	_hint.visible = false
	box.add_child(_hint)

	_ignore_mouse_recursive(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	if not interactive:
		modulate = Color(0.85, 0.85, 0.85)


func _symbol_chip(s: String) -> Control:
	var chip := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Sym.color(s)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	chip.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = Sym.label(s)
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color.BLACK if s == Sym.HEROIC else Color.WHITE)
	chip.add_child(l)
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
	z_index = 50
	_hint.visible = interactive
	_animate_to(base_position + Vector2(0, -115).rotated(base_rotation * 0.3), 0.0, 1.18, true)
	hover_changed.emit(self, true)


func _on_exit() -> void:
	hovering = false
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
