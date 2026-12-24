class_name TapFeel
extends RefCounted
## WIP "Aktionsknöpfe mit Gefühl" for single buttons of the HUD (Zug beenden, Rückgängig,
## Protokoll): they come towards the pointer, give way when pressed and spring back, with the
## sounds and values of the ActionDock. Only looks: the place to click never moves.

static var studio_profile := preload("res://design/studio.tres")
## A button rebuilt below a resting pointer is entered again; that is not a new touch.
const SAME_TOUCH := 350
static var _touched := ""
static var _touched_at := 0


static func on() -> bool:
	return WipSettings.enabled(WipSettings.ACTION_BUTTONS)


## `way` is where the button goes below the pointer, `weight` how much it feels.
static func give(button: Button, way: Vector2, weight := 1.0) -> void:
	button.mouse_entered.connect(_enter.bind(button, way, weight))
	button.mouse_exited.connect(func() -> void: _to(button, Vector2.ZERO, 1.0, 0.13))
	button.button_down.connect(func() -> void:
		if not on():
			return
		_note(button)
		_to(button, way * 0.4, 1.0 - studio_profile.knopf_druck * weight, 0.05)
		_sound(button, "dock_press", studio_profile.knopf_klick + (weight - 1.0) * 4.0, 1.0 / weight))
	button.button_up.connect(func() -> void: _to(button, way if button.is_hovered() else Vector2.ZERO, 1.0, 0.2))


static func _enter(button: Button, way: Vector2, weight: float) -> void:
	if button.disabled or not on():
		return
	var again := button.text == _touched and Time.get_ticks_msec() - _touched_at < SAME_TOUCH
	_note(button)
	_to(button, way, 1.0 + 0.03 * weight, 0.14)
	if not again:
		_sound(button, "dock_tick", studio_profile.knopf_ticken, 1.0 / weight)


static func _note(button: Button) -> void:
	_touched = button.text
	_touched_at = Time.get_ticks_msec()


static func _to(button: Button, shift: Vector2, size: float, time: float) -> void:
	var old: Tween = button.get_meta("tap") if button.has_meta("tap") else null
	if old != null:
		old.kill()
	if not on() or not button.is_inside_tree():
		button.offset_transform_enabled = false
		return
	button.offset_transform_enabled = true
	button.offset_transform_visual_only = true
	button.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	var tween := button.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "offset_transform_position", shift, time)
	tween.tween_property(button, "offset_transform_scale", Vector2.ONE * size, time)
	button.set_meta("tap", tween)


## `node` comes in from `from` after `wait` seconds and springs into its place.
static func arrive(node: Control, from: Vector2, size_from: float, wait: float) -> void:
	node.modulate.a = 0.0
	node.offset_transform_enabled = true
	node.offset_transform_visual_only = true
	node.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	node.offset_transform_position = from
	node.offset_transform_scale = Vector2.ONE * size_from
	var tween := node.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "offset_transform_position", Vector2.ZERO, 0.26).set_delay(wait)
	tween.tween_property(node, "offset_transform_scale", Vector2.ONE, 0.26).set_delay(wait)
	# On its own, so that a button that is touched while it still arrives comes into view.
	node.create_tween().tween_property(node, "modulate:a", 1.0, 0.14).set_delay(wait)
	node.set_meta("tap", tween)


## The button has done its work: it lights up, bounces and shoots off the screen by `way`.
static func leave(button: Button, layer: Control, way: Vector2) -> void:
	if not on() or not is_instance_valid(button) or not button.is_inside_tree():
		return
	var at := button.global_position
	var size := button.size
	_sound(button, "dock_open", studio_profile.knopf_klick, 0.72)
	button.get_parent().remove_child(button)
	button.name = "Leaving"
	layer.add_child(button)
	button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	button.size = size
	button.global_position = at
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.tooltip_text = ""
	button.modulate = Color(1.7, 1.7, 1.7)
	_to(button, Vector2.ZERO, 1.1, 0.1)
	var tween := button.create_tween()
	tween.tween_property(button, "modulate", Color.WHITE, 0.1)
	tween.tween_property(button, "position", button.position + way, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(button, "modulate:a", 0.0, 0.12).set_delay(0.08)
	tween.tween_callback(button.queue_free)


static func _sound(button: Button, key: String, volume: float, pitch: float) -> void:
	var session: Node = button.get_node_or_null("/root/ReleaseSession") if button.is_inside_tree() else null
	if session != null:
		session.sound(key, volume, pitch)
