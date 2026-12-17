extends RefCounted
## Modal windows of the training room: a dimmed backdrop with a window_dark frame,
## and a searchable picture grid for heroes, villains and locations.

const Kit := preload("res://scripts/view/training/training_kit.gd")


## Opens a window over `host`. Returns {"root", "body", "head"}; free "root" to close.
static func window(host: Control, title: String, wanted: Vector2) -> Dictionary:
	var root := Control.new()
	root.name = "TrainingOverlay"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_to_group("camera_wheel_block")
	host.add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.04, 0.1, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	shade.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			root.queue_free())
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Kit.style("window_dark", "", Vector4(34, 22, 34, 30)))
	root.add_child(frame)
	var view := host.get_viewport_rect().size
	var edge := Vector2(minf(wanted.x, view.x - 40), minf(wanted.y, view.y - 40))
	frame.position = ((view - edge) * 0.5).floor()
	frame.size = edge
	frame.custom_minimum_size = edge
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	frame.add_child(column)
	var head := Kit.row(column, 12)
	var caption := Kit.label(title, 26, Kit.PAPER)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(caption)
	var close := Kit.button("SCHLIESSEN", "paper", 16)
	close.pressed.connect(root.queue_free)
	head.add_child(close)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	root.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			root.accept_event()
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			root.queue_free())
	return {"root": root, "body": body, "head": head}


static func search_box(parent: Control, hint: String) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = hint
	field.clear_button_enabled = true
	field.add_theme_font_override("font", TableStyle.body_font)
	field.add_theme_font_size_override("font_size", 17)
	var bg := TableStyle.panel(Color("#102b50"), 9, 5)
	bg.set_border_width_all(1)
	bg.border_color = TableStyle.LILAC
	field.add_theme_stylebox_override("normal", bg)
	field.add_theme_stylebox_override("focus", bg)
	field.add_theme_color_override("font_color", Color.WHITE)
	field.add_theme_color_override("font_placeholder_color", TableStyle.MUTED)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(field)
	return field


## entries: [{"id", "name", "image" (path or texture), "state", "badge", "group"}].
## on_pick(id) runs for a free tile; the window closes afterwards.
static func picker(host: Control, title: String, hint: String, entries: Array, tile_size: Vector2, on_pick: Callable) -> Dictionary:
	var w := window(host, title, Vector2(1240, 820))
	var body: VBoxContainer = w.body
	var bar := Kit.row(body, 10)
	var search := search_box(bar, "Suchen …")
	var info := Kit.note(hint)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(info)
	var scroll := Kit.scroll(body)
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	var tiles: Array = []
	for entry in entries:
		var t := Kit.tile(entry.get("image", ""), str(entry.name), tile_size, str(entry.get("state", "")), str(entry.get("badge", "")))
		t.tooltip_text = str(entry.get("tooltip", entry.name))
		grid.add_child(t)
		tiles.append([t, (str(entry.name) + " " + str(entry.get("group", ""))).to_lower()])
		if str(entry.get("state", "")) != "locked":
			var id := str(entry.id)
			t.pressed.connect(func():
				w.root.queue_free()
				on_pick.call(id))
	search.text_changed.connect(func(text: String):
		var query := text.strip_edges().to_lower()
		for pair in tiles:
			(pair[0] as Control).visible = query.is_empty() or query in str(pair[1]))
	search.grab_focus.call_deferred()
	return w
