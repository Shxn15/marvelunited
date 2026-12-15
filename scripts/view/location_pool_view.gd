extends RefCounted
## Builds the location-pool dialog. Selection owns persistence and texture requests.

const SelectionLayout := preload("res://scripts/view/selection_layout.gd")
const LocationPool := preload("res://scripts/core/location_pool.gd")

static func build(parent: Node, db: ContentDB, on_all: Callable, on_toggle: Callable, on_hover: Callable, on_leave: Callable, on_filter: Callable, on_close: Callable) -> Dictionary:
	var dialog := AcceptDialog.new()
	dialog.title = "ORTE · ZUFALLSPOOL"
	dialog.ok_button_text = "Fertig"
	SelectionLayout.style_dialog(dialog)
	parent.add_child(dialog)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(1180, 610)
	column.add_theme_constant_override("separation", 10)
	dialog.add_child(column)
	var info := Label.new()
	info.text = "Nur aktivierte Orte können zufällig gezogen werden. Mindestens %d Orte müssen aktiv bleiben." % LocationPool.required_count(db)
	column.add_child(info)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	column.add_child(bar)
	var search := LineEdit.new()
	search.placeholder_text = "Ort suchen …"
	search.clear_button_enabled = true
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(search)
	var expansion := OptionButton.new()
	expansion.add_item("Alle Sets")
	var expansions: Array = []
	for entry in db.locations.values():
		if entry.get("expansion") == "Gauntlet Thanos":
			continue
		var pack := str(entry.get("expansion", "Grundspiel"))
		if not expansions.has(pack):
			expansions.append(pack)
	expansions.sort()
	for pack in expansions:
		expansion.add_item(str(pack))
	SelectionLayout.style_option(expansion)
	bar.add_child(expansion)
	var state_filter := OptionButton.new()
	for label in ["Alle Orte", "Aktiv", "Inaktiv"]:
		state_filter.add_item(label)
	SelectionLayout.style_option(state_filter)
	bar.add_child(state_filter)
	var count_label := Label.new()
	bar.add_child(count_label)
	var all_button := Button.new()
	all_button.text = "Alle aktivieren"
	SelectionLayout.style_button(all_button,"ice",16)
	bar.add_child(all_button)
	all_button.pressed.connect(on_all)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	column.add_child(body)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 744
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 490
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	SelectionLayout.style_scroll(scroll)
	left.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	var empty_label := Label.new()
	empty_label.text = "Keine passenden Orte"
	left.add_child(empty_label)
	var detail := VBoxContainer.new()
	detail.custom_minimum_size.x = 420
	detail.add_theme_constant_override("separation", 8)
	body.add_child(detail)
	var preview_title := Label.new()
	preview_title.add_theme_font_size_override("font_size", 24)
	preview_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(preview_title)
	var preview_image := TextureRect.new()
	preview_image.custom_minimum_size = Vector2(420, 350)
	preview_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(preview_image)
	var preview_text := Label.new()
	preview_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(preview_text)
	var ids := LocationPool.enabled_ids(db, [])
	ids.sort_custom(func(a, b): return str(db.locations[a].get("name", a)).nocasecmp_to(str(db.locations[b].get("name", b))) < 0)
	var checks: Dictionary = {}
	var images: Dictionary = {}
	var statuses: Dictionary = {}
	for id in ids:
		var entry: Dictionary = db.locations[id]
		var check := Button.new()
		check.toggle_mode = true
		check.custom_minimum_size = Vector2(174, 162)
		check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		check.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		SelectionLayout.style_button(check,"ice",16)
		grid.add_child(check)
		var tile := VBoxContainer.new()
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		check.add_child(tile)
		tile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tile.offset_left = 7
		tile.offset_right = -7
		tile.offset_top = 6
		tile.offset_bottom = -6
		tile.add_theme_constant_override("separation", 2)
		var image := TextureRect.new()
		image.custom_minimum_size.y = 104
		image.size_flags_vertical = Control.SIZE_EXPAND_FILL
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(image)
		var title := Label.new()
		title.text = str(entry.get("name", id))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.add_theme_color_override("font_color", TableStyle.NAVY)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(title)
		var status := Label.new()
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status.add_theme_font_size_override("font_size", 14)
		status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(status)
		check.toggled.connect(on_toggle.bind(str(id)))
		check.mouse_entered.connect(on_hover.bind(str(id)))
		check.mouse_exited.connect(on_leave.bind(str(id)))
		check.focus_entered.connect(on_hover.bind(str(id)))
		check.focus_exited.connect(on_leave.bind(str(id)))
		checks[id] = check
		images[id] = image
		statuses[id] = status
	search.text_changed.connect(func(_query): on_filter.call())
	expansion.item_selected.connect(func(_index): on_filter.call())
	state_filter.item_selected.connect(func(_index): on_filter.call())
	dialog.confirmed.connect(on_close)
	dialog.canceled.connect(on_close)
	return {
		"dialog": dialog,
		"search": search,
		"expansion": expansion,
		"state_filter": state_filter,
		"count_label": count_label,
		"empty_label": empty_label,
		"preview_title": preview_title,
		"preview_image": preview_image,
		"preview_text": preview_text,
		"checks": checks,
		"images": images,
		"statuses": statuses,
	}


## Search/filter predicate, independent of dialog nodes.
static func matches_filter(entry: Dictionary, id: String, query: String, expansion: String, expansion_index: int, state_index: int, enabled: bool) -> bool:
	var pack := str(entry.get("expansion", "Grundspiel"))
	var matches := (query.is_empty() or str(entry.get("name", id)).to_lower().contains(query) or pack.to_lower().contains(query))
	matches = matches and (expansion_index == 0 or expansion == pack)
	matches = matches and (state_index == 0 or (state_index == 1 and enabled) or (state_index == 2 and not enabled))
	return matches
