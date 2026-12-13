extends CanvasLayer

var _db: ContentDB
var _start: Callable
var _count := 2
var _selected: Array = []
var _tiles: Dictionary = {}
var _status: Label
var _play: Button

func setup(db: ContentDB, start: Callable) -> void:
	_db = db
	_start = start
	layer = 50
	var background := ColorRect.new()
	background.color = Color("#091420")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 32)
	margin.theme = TableStyle.theme()
	background.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)
	column.add_child(TableStyle.title("MARVEL UNITED  /  TEAM ZUSAMMENSTELLEN", 36))
	column.add_child(TableStyle.title("Wie viele Helden spielen mit?", 25))
	var row := HBoxContainer.new()
	column.add_child(row)
	var group := ButtonGroup.new()
	for n in [2,3,4]:
		var button := Button.new()
		button.text = "%d Helden" % n
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = n == _count
		button.pressed.connect(_set_count.bind(n))
		row.add_child(button)
	_status = TableStyle.title("", 21, TableStyle.GOLD)
	column.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	var ids := db.heroes.keys()
	ids.sort()
	for id in ids:
		var data: Dictionary = db.heroes[id]
		var tile := Button.new()
		tile.toggle_mode = true
		tile.custom_minimum_size = Vector2(125, 205)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.tooltip_text = str(data.name)
		tile.pressed.connect(_toggle.bind(id))
		grid.add_child(tile)
		var content := VBoxContainer.new()
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(content)
		var picture := TableStyle.icon(TableStyle.portrait(id), 135)
		picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(picture)
		var name_label := TableStyle.title(str(data.name), 23, Color(str(data.color)).lightened(0.35))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(name_label)
		_tiles[id] = tile
	_play = Button.new()
	_play.text = "PARTIE STARTEN  ›"
	_play.custom_minimum_size.y = 58
	_play.pressed.connect(_launch)
	column.add_child(_play)
	_refresh()

func _set_count(n: int) -> void:
	_count = n
	while _selected.size() > _count:
		_selected.pop_back()
	_refresh()

func _toggle(id: String) -> void:
	if _selected.has(id):
		_selected.erase(id)
	elif _selected.size() < _count:
		_selected.append(id)
	_refresh()

func _refresh() -> void:
	for id in _tiles:
		var button: Button = _tiles[id]
		button.set_pressed_no_signal(_selected.has(id))
		button.disabled = not _selected.has(id) and _selected.size() >= _count
	_status.text = "%d / %d ausgewählt · Reihenfolge entspricht der Zugfolge" % [_selected.size(), _count]
	_play.disabled = _selected.size() != _count

func _launch() -> void:
	if _selected.size() == _count:
		_play.disabled = true
		_start.call(_selected.duplicate())
