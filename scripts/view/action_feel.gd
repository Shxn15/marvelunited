class_name ActionFeel
extends RefCounted
## WIP "Aktionsknöpfe mit Gefühl" (WipSettings.ACTION_BUTTONS): the buttons of the ActionDock
## lift below the pointer, give way when pressed, spring back and stay pulled out while their
## targets are open; the list of targets unfolds from the button. Everything here is only
## looks: offsets are visual, so the place to click never moves, and nothing waits for it.
## The dock rebuilds its buttons after every action. The movement is therefore kept per
## symbol, and a new button goes on where the old one was.

static var studio_profile := preload("res://design/studio.tres")
const STEP := 1.0 / 240.0
const STIFFNESS := 620.0
## A button rebuilt below a resting pointer is entered again; that is not a new touch.
const SAME_TOUCH := 350


## The movement of one button; each value is 0 at rest.
class Knob extends RefCounted:
	static var values := preload("res://design/studio.tres")
	var out := 0.0
	var out_speed := 0.0
	var squash := 0.0
	var squash_speed := 0.0
	var flash := 0.0
	var bump := 0.0
	var refuse := 0.0
	var hovered := false
	## The button is new; whether the pointer already rests on it is still to be seen.
	var carried := false
	var held := false
	var latched := false

	func step(delta: float, damping: float) -> void:
		var goal := 0.0
		if latched:
			goal = values.knopf_ausfahren
		elif hovered:
			goal = values.knopf_anheben
		var left := minf(delta, 0.1)
		while left > 0.0:
			var t := minf(left, STEP)
			out_speed += ((goal - out) * STIFFNESS - out_speed * damping) * t
			out += out_speed * t
			squash_speed += (((1.0 if held else 0.0) - squash) * STIFFNESS * 2.0 - squash_speed * damping) * t
			squash += squash_speed * t
			left -= t
		flash = move_toward(flash, 0.0, delta / 0.24)
		bump = move_toward(bump, 0.0, delta / 0.3)
		refuse = move_toward(refuse, 0.0, delta / 0.28)


var active := false
var _dock: Control
var _echoes: Control
var _knobs := {}
var _counts := {}
var _labels := {}
var _icons := {}
var _turn := ""
## Frames until new buttons have their place.
var _fresh := 0
var _touched := ""
var _touched_at := 0


func _init(dock: Control) -> void:
	_dock = dock
	_echoes = Control.new()
	_echoes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock.add_child(_echoes)


## The dock builds its buttons anew. `turn` names whose symbols they are.
func begin(turn: String) -> void:
	active = WipSettings.enabled(WipSettings.ACTION_BUTTONS)
	_labels.clear()
	_icons.clear()
	if turn != _turn or not active:
		_turn = turn
		_knobs.clear()
		_counts.clear()
	_fresh = 3
	for sym: String in _knobs:
		_knobs[sym].held = false
		_knobs[sym].latched = false


## A new button for this symbol with its icon; `count` is its label, null while it is locked.
func add(sym: String, button: Button, icon: Control, left: int, count: Label) -> void:
	if not active:
		return
	if not _knobs.has(sym):
		_knobs[sym] = Knob.new()
	var knob: Knob = _knobs[sym]
	if left < int(_counts.get(sym, left)):
		knob.bump = 1.0
	_counts[sym] = left
	_icons[sym] = icon
	knob.carried = not button.disabled
	if count != null:
		_labels[sym] = count
	button.mouse_entered.connect(_enter.bind(sym, button))
	button.mouse_exited.connect(func() -> void: knob.hovered = false)
	button.button_down.connect(func() -> void:
		knob.held = true
		_sound("dock_press", studio_profile.knopf_klick, randf_range(0.97, 1.04)))
	button.button_up.connect(func() -> void: knob.held = false)
	if button.disabled:
		knob.hovered = false
		button.gui_input.connect(_refuse.bind(knob))
	else:
		button.pressed.connect(func() -> void: knob.flash = 1.0)
	_place(sym, button)


func _enter(sym: String, button: Button) -> void:
	if _fresh > 0:
		# New buttons pass below the pointer on the way to their place; step() looks again.
		return
	var now := Time.get_ticks_msec()
	var again := sym == _touched and now - _touched_at < SAME_TOUCH
	_touched = sym
	_touched_at = now
	if button.disabled or button.button_mask == 0:
		return
	_knobs[sym].hovered = true
	_knobs[sym].carried = false
	if not again:
		_sound("dock_tick", studio_profile.knopf_ticken, 1.0)


## A locked button shakes its head.
func _refuse(event: InputEvent, knob: Knob) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		knob.refuse = 1.0
		_sound("dock_press", studio_profile.knopf_klick - 5.0, 0.62)


## `pointer` is the place of the pointer in the coordinates of the canvas.
func step(delta: float, buttons: Dictionary, selected: String, pointer: Vector2) -> void:
	if not active:
		return
	_fresh = maxi(0, _fresh - 1)
	var damping := lerpf(50.0, 16.0, studio_profile.knopf_federung)
	for sym: String in buttons:
		var knob: Knob = _knobs.get(sym)
		if knob == null or not is_instance_valid(buttons[sym]):
			continue
		knob.latched = sym == selected
		if knob.carried and _fresh == 0:
			knob.hovered = buttons[sym].get_global_rect().has_point(pointer)
			knob.carried = knob.hovered
		knob.step(delta, damping)
		_place(sym, buttons[sym])


func _place(sym: String, button: Button) -> void:
	var knob: Knob = _knobs[sym]
	var shake := sin(knob.refuse * TAU * 3.0) * 5.0 * knob.refuse
	_offset(button, Vector2(knob.out + shake, 0.0), Vector2.ONE * (1.0 - studio_profile.knopf_druck * knob.squash))
	button.offset_transform_pivot_ratio = Vector2(0.3, 0.5)
	var icon: Control = _icons.get(sym)
	if is_instance_valid(icon):
		var share: float = clampf(knob.out / maxf(1.0, studio_profile.knopf_ausfahren), -0.5, 1.5)
		_offset(icon, Vector2.ZERO, Vector2.ONE * (1.0 + studio_profile.knopf_symbol * (share + knob.flash * 0.8)))
	var light := 1.0 + 0.6 * knob.flash * knob.flash
	button.modulate = Color(light, light, light)
	var count: Label = _labels.get(sym)
	if is_instance_valid(count):
		_offset(count, Vector2.ZERO, Vector2.ONE * (1.0 + 0.55 * knob.bump * knob.bump))


## Moves only the picture of a control, not the place to click.
static func _offset(node: Control, shift: Vector2, size: Vector2) -> void:
	node.offset_transform_enabled = not shift.is_zero_approx() or not size.is_equal_approx(Vector2.ONE)
	node.offset_transform_visual_only = true
	node.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	node.offset_transform_position = shift
	node.offset_transform_scale = size


## The symbol of a used button comes off it, grows and is gone.
func echo(icon: TextureRect) -> void:
	var strength: float = studio_profile.knopf_echo
	if not active or strength <= 0.0 or not is_instance_valid(icon):
		return
	var at := _echoes.get_global_transform().affine_inverse() * icon.global_position
	var copy := HudSkin.picture(_echoes, icon.texture, Rect2(at, icon.size))
	copy.pivot_offset = icon.size * 0.5
	copy.modulate.a = 0.75
	var tween := copy.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(copy, "scale", Vector2.ONE * (1.0 + 0.9 * strength), 0.34)
	tween.tween_property(copy, "modulate:a", 0.0, 0.34)
	tween.chain().tween_callback(copy.queue_free)


## The list of targets shoots out of its button, then the targets follow one by one.
func unfold(panel: Control, connector: Control, choices: Array[Node]) -> void:
	var time: float = studio_profile.auswahl_dauer
	panel.show()
	panel.modulate.a = 0.0
	_offset(panel, Vector2(-26.0, 0.0), Vector2(0.55, 0.86))
	panel.offset_transform_pivot_ratio = Vector2(0.0, connector.position.y / maxf(1.0, panel.size.y))
	var tween := panel.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "modulate:a", 1.0, time * 0.4).set_trans(Tween.TRANS_LINEAR)
	tween.tween_property(panel, "offset_transform_scale", Vector2.ONE, time)
	tween.tween_property(panel, "offset_transform_position", Vector2.ZERO, time)
	for i in choices.size():
		var choice := choices[i] as Control
		_offset(choice, Vector2(-34.0, 0.0), Vector2.ONE)
		choice.modulate.a = 0.0
		var wait: float = time * 0.35 + minf(i * studio_profile.auswahl_staffel, 0.25)
		_slide(choice, 0.0, time, wait)
		choice.create_tween().tween_property(choice, "modulate:a", 1.0, time * 0.5).set_delay(wait)
	_sound("dock_open", studio_profile.knopf_klick - 3.0, 1.0)


func add_choice(choice: Button) -> void:
	if not active:
		return
	choice.mouse_entered.connect(func() -> void:
		_slide(choice, studio_profile.knopf_anheben, 0.13)
		_sound("dock_tick", studio_profile.knopf_ticken, 1.12))
	choice.mouse_exited.connect(func() -> void: _slide(choice, 0.0, 0.13))
	choice.button_down.connect(func() -> void: _sound("dock_press", studio_profile.knopf_klick, 1.12))
	# Connected before the dock's own answer, which clears the list.
	choice.pressed.connect(_take.bind(choice))


static func _slide(choice: Control, to: float, time: float, wait := 0.0) -> void:
	var old: Tween = choice.get_meta("slide") if choice.has_meta("slide") else null
	if old != null:
		old.kill()
	choice.offset_transform_enabled = true
	choice.offset_transform_visual_only = true
	var tween := choice.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(choice, "offset_transform_position:x", to, time).set_delay(wait)
	choice.set_meta("slide", tween)


## The chosen target lights up and leaves while the rest of the list is already gone.
func _take(choice: Button) -> void:
	var at := _echoes.get_global_transform().affine_inverse() * choice.global_position
	choice.get_parent().remove_child(choice)
	_echoes.add_child(choice)
	choice.position = at
	choice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	choice.modulate = Color(1.6, 1.6, 1.6)
	_slide(choice, 46.0, 0.26)
	var tween := choice.create_tween()
	tween.tween_property(choice, "modulate", Color(1, 1, 1, 0), 0.26).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(choice.queue_free)


func _sound(key: String, volume: float, pitch: float) -> void:
	var session: Node = _dock.get_node_or_null("/root/ReleaseSession") if _dock.is_inside_tree() else null
	if session != null:
		session.sound(key, volume, pitch)
