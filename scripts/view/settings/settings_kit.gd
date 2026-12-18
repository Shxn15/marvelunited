extends RefCounted
## Controls of the settings screen in the menu style: rows with title and hint,
## on/off switches, segmented choices and sliders with a value label.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const ROW_H := 74.0


## Title and hint on the left of a row; returns the row so a control can sit on its right.
static func row(parent: Control, y: float, title: String, hint: String, width := 760.0) -> Control:
	var r := Control.new()
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	Layout.place(parent, r, Rect2(0, y, width, ROW_H))
	Kit.label(r, title.to_upper(), Rect2(24, 8, 400, 30), 20, Kit.WHITE)
	if not hint.is_empty():
		Kit.body(r, hint, Rect2(25, 36, 400, 36), 13)
	Layout.make_line(r, Rect2(20, ROW_H - 1, width - 40, 1), Color(Kit.RIM, 0.35))
	return r


static func switch(parent: Control, rect: Rect2, on: bool, changed: Callable) -> Switch:
	var s := Switch.new()
	s.toggle_mode = true
	s.set_pressed_no_signal(on)
	s.knob = 1.0 if on else 0.0
	Layout.place(parent, s, rect)
	s.toggled.connect(func(value: bool) -> void:
		s.animate(value)
		changed.call(value))
	return s


## Buttons side by side, one of them chosen. picked(index) on change.
static func segments(parent: Control, rect: Rect2, captions: Array, chosen: int, picked: Callable) -> Array[Button]:
	var group := ButtonGroup.new()
	var buttons: Array[Button] = []
	var w := (rect.size.x - 6.0 * (captions.size() - 1)) / captions.size()
	for i in captions.size():
		var b := Kit.button(parent, str(captions[i]), Rect2(rect.position + Vector2(i * (w + 6.0), 0), Vector2(w, rect.size.y)), 16, "gold" if i == chosen else "flat")
		b.toggle_mode = true
		b.button_group = group
		b.set_pressed_no_signal(i == chosen)
		buttons.append(b)
	for i in buttons.size():
		var index := i
		buttons[i].pressed.connect(func() -> void:
			for j in buttons.size():
				Kit.Draft.style(buttons[j], 16, "gold" if j == index else "flat")
			picked.call(index))
	return buttons


## Slider with the HUD artwork and a value label on its right. fmt(value) -> text.
static func slider(parent: Control, rect: Rect2, value: float, low: float, high: float, step: float, fmt: Callable, changed: Callable) -> HSlider:
	var s := HSlider.new()
	HudSkin.slider(s)
	s.min_value = low
	s.max_value = high
	s.step = step
	s.set_value_no_signal(value)
	s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Layout.place(parent, s, Rect2(rect.position + Vector2(0, (rect.size.y - 24) * 0.5), Vector2(rect.size.x - 84, 24)))
	var text := Kit.label(parent, fmt.call(value), Rect2(rect.end.x - 74, rect.position.y, 74, rect.size.y), 22, Kit.GOLD)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	s.value_changed.connect(func(v: float) -> void:
		text.text = fmt.call(v)
		changed.call(v))
	return s


static func option(parent: Control, rect: Rect2) -> OptionButton:
	var o := OptionButton.new()
	Kit.Draft.style(o, 17)
	HudSkin.menu(o.get_popup())
	o.fit_to_longest_item = false
	o.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Layout.place(parent, o, rect)
	return o


static func percent(v: float) -> String:
	return "%d %%" % roundi(v)


static func factor(v: float) -> String:
	return "%.2f×" % v


## On/off switch: a gold track with a sliding knob, "AN" or "AUS" beside it.
class Switch extends Button:
	var knob := 0.0:
		set(value):
			knob = value
			queue_redraw()

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	func animate(on: bool) -> void:
		create_tween().tween_property(self, "knob", 1.0 if on else 0.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var h := minf(size.y, 34.0)
		var track := Rect2(0, (size.y - h) * 0.5, h * 1.9, h)
		var off := Color("#14365a")
		var bg := off.lerp(Kit.GOLD, knob)
		var style := StyleBoxFlat.new()
		style.bg_color = bg
		style.set_corner_radius_all(int(h * 0.5))
		style.border_color = Kit.GOLD if has_focus() or is_hovered() else Color(Kit.RIM, 0.9)
		style.set_border_width_all(2)
		draw_style_box(style, track)
		var r := h * 0.5 - 5.0
		var x := lerpf(track.position.x + h * 0.5, track.end.x - h * 0.5, knob)
		draw_circle(Vector2(x, track.get_center().y), r, Kit.WHITE.lerp(Kit.INK, knob * 0.15))
		var caption := "AN" if button_pressed else "AUS"
		draw_string(Kit.Draft.bold, Vector2(track.end.x + 14, track.get_center().y + 8), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Kit.GOLD if button_pressed else Kit.PALE)
