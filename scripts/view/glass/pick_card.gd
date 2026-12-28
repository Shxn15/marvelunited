class_name PickCard
extends RefCounted
## A printed card to click: golden around it when chosen, dark when it cannot be.

const DARK := Color(0.42, 0.45, 0.50)


static func make(parent: Control, name_of: String, art: Texture2D, rect: Rect2, on: bool, open: bool) -> Button:
	var button := Button.new()
	button.name = name_of
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = not open and not on
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if open or on else Control.CURSOR_ARROW
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.position = rect.position
	button.size = rect.size
	button.pivot_offset = rect.size * 0.5
	parent.add_child(button)
	if on:
		rim(button, rect.size)
	HudSkin.picture(button, art, Rect2(Vector2.ZERO, rect.size)).modulate = Color.WHITE if open or on else DARK
	if open or on:
		TapFeel.give(button, Vector2(0, -4))
	return button


static func rim(parent: Control, dim: Vector2) -> Panel:
	var glow := Panel.new()
	glow.name = "Rim"
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(TableStyle.GOLD, 0.9)
	style.set_corner_radius_all(9)
	style.shadow_color = Color(1.0, 0.69, 0.12, 0.5)
	style.shadow_size = 12
	glow.add_theme_stylebox_override("panel", style)
	glow.position = -Vector2.ONE * 3.0
	glow.size = dim + Vector2.ONE * 6.0
	parent.add_child(glow)
	return glow


## Whoever looks at a small card sees it large.
static func grow(card: Control, factor: float) -> void:
	var turn := func(on: bool) -> void:
		card.z_index = 30 if on else 0
		if card.has_meta("motion"):
			card.get_meta("motion").kill()
		var motion := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		card.set_meta("motion", motion)
		motion.tween_property(card, "scale", Vector2.ONE * (factor if on else 1.0), 0.16)
	card.mouse_entered.connect(turn.bind(true))
	card.mouse_exited.connect(turn.bind(false))
