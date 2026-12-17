extends RefCounted
## Yes/no question in the menu style (instead of Godot's ConfirmationDialog).

const Kit := preload("res://scripts/view/stats/stats_kit.gd")


static func ask(host: Control, title: String, text: String, yes: String, on_yes: Callable, no := "ABBRECHEN") -> Control:
	var root := Control.new()
	root.name = "MenuConfirm"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.03, 0.08, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var view := host.get_viewport_rect().size
	var size := Vector2(620, 270)
	var box := Kit.box(root, Rect2((view - size) * 0.5, size), Kit.PANEL, Color(Kit.GOLD, 0.7), 16)
	Kit.label(box, title, Rect2(30, 22, 560, 44), 34, Kit.WHITE, Kit.Draft.title)
	Kit.body(box, text, Rect2(32, 74, 556, 100), 16, Kit.WHITE)
	var cancel := Kit.button(box, no, Rect2(30, 194, 220, 52), 18)
	var accept := Kit.button(box, yes, Rect2(270, 194, 320, 52), 18, "ruby")
	var close := func():
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := root.create_tween()
		t.tween_property(root, "modulate:a", 0.0, 0.12)
		t.tween_callback(root.queue_free)
	cancel.pressed.connect(close)
	accept.pressed.connect(func():
		close.call()
		on_yes.call())
	root.gui_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			close.call())
	box.pivot_offset = size * 0.5
	box.scale = Vector2.ONE * 0.92
	root.modulate.a = 0.0
	var t := root.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(root, "modulate:a", 1.0, 0.15)
	t.tween_property(box, "scale", Vector2.ONE, 0.25)
	accept.grab_focus.call_deferred()
	return root
