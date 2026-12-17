class_name HeroRoster
extends SelectionPanels
## Hero and villain rosters of the selection screen: filters, favorites, visibility,
## the virtualized portrait grids, menu previews and the chosen team.
## hero_selection.gd builds the screen, switches its pages and launches matches on top of this.


signal roster_changed
signal tv_requested


func _apply_hero_filters() -> void:
	if _launching:
		return
	var ids := _catalog.sorted_ids(_db.heroes,"hero",_hero_search.text,SelectionLayout.selected_filter_value(_team_filter),SelectionLayout.selected_filter_value(_pack_filter),_hero_favorites.button_pressed,_sort_filter.selected).filter(func(id): return not _hidden_heroes.has(id))
	if ids != _hero_ids:
		_hero_ids = ids
		_clear_tiles(_tiles,_hero_content)
		_hero_first = -1
		_hero_last = -1
		_hero_scroll.scroll_vertical = 0
		_hero_content.custom_minimum_size = _grid_size(ids.size())
		_refresh_visible_heroes()
	_hero_empty.visible = ids.is_empty()
	_refresh()


func _apply_foe_filters() -> void:
	if _launching:
		return
	var ids := _catalog.sorted_ids(_db.villains,"villain",_foe_search.text,"","",_foe_favorites.button_pressed,0)
	if ids.has("ultron"):
		ids.erase("ultron")
		ids.push_front("ultron")
	if ids != _foe_ids:
		_foe_ids = ids
		_clear_tiles(_foes,_foe_content)
		_foe_first = -1
		_foe_last = -1
		_foe_scroll.scroll_vertical = 0
		_foe_content.custom_minimum_size = _grid_size(ids.size())
		_refresh_visible_foes()
	_foe_empty.visible = ids.is_empty()
	_refresh()


func _reset_hero_filters() -> void:
	_hero_search.text = ""
	_team_filter.select(0)
	_pack_filter.select(0)
	_sort_filter.select(0)
	_hero_favorites.set_pressed_no_signal(false)
	_apply_hero_filters()


func _favorite(kind: String,id: String) -> void:
	if _launching:
		return
	_catalog.toggle_favorite(kind,id)
	if kind == "hero":
		_apply_hero_filters()
	else:
		_apply_foe_filters()


## Only visible cells and a small neighbor buffer exist as nodes.
func _refresh_visible_heroes() -> void:
	if _hero_scroll == null or _hero_ids.is_empty():
		return
	var window := _grid_window(_hero_scroll, _hero_ids.size())
	var first := window.x
	var last := window.y
	if first == _hero_first and last == _hero_last:
		return
	_hero_first = first
	_hero_last = last
	var wanted := {}
	for i in range(first,last + 1):
		wanted[_hero_ids[i]] = i
	for id in _tiles.keys():
		if not wanted.has(id):
			var old_tile: Portrait = _tiles[id]
			_hero_content.remove_child(old_tile)
			old_tile.queue_free()
			_tiles.erase(id)
	for id in wanted:
		if _tiles.has(id):
			continue
		var tile := Portrait.new()
		tile.setup(id,_db.heroes[id].name,HERO_TILE,false)
		if _portraits_reported:
			tile.portrait = _previews.texture("actor", str(id))
		tile.chosen = _selected.has(id)
		tile.order = _selected.find(id) + 1
		tile.pressed.connect(_toggle.bind(id))
		tile.inspect.connect(_open_gallery.bind(id))
		tile.favorite_requested.connect(_favorite.bind("hero",id))
		tile.enable_favorite(_catalog.is_favorite("hero",id))
		_hero_content.add_child(tile)
		var index: int = wanted[id]
		tile.position = _grid_position(index)
		_tiles[id] = tile


## Same bounded window for villains. The chosen villain stays selected even
## after its tile leaves the viewport.
func _refresh_visible_foes() -> void:
	if _foe_scroll == null or _foe_ids.is_empty():
		return
	var window := _grid_window(_foe_scroll, _foe_ids.size())
	var first := window.x
	var last := window.y
	if first == _foe_first and last == _foe_last:
		return
	_foe_first = first
	_foe_last = last
	var wanted := {}
	for i in range(first,last+1):
		wanted[_foe_ids[i]] = i
	for id in _foes.keys():
		if not wanted.has(id):
			var old_tile: Portrait = _foes[id]
			_foe_content.remove_child(old_tile)
			old_tile.queue_free()
			_foes.erase(id)
	for id in wanted:
		if _foes.has(id):
			continue
		var tile := Portrait.new()
		tile.setup(id,_db.villains[id].name,FOE_TILE,false)
		if _portraits_reported:
			tile.portrait = _previews.texture("actor", str(id))
		tile.chosen = id == _villain
		tile.pressed.connect(_choose_villain.bind(id))
		tile.inspect.connect(_open_gallery.bind(id))
		tile.favorite_requested.connect(_favorite.bind("villain",id))
		tile.enable_favorite(_catalog.is_favorite("villain",id))
		_foe_content.add_child(tile)
		tile.position = _grid_position(int(wanted[id]))
		_foes[id] = tile


## Prepare compact previews ahead of time, publishing complete groups together.
func _queue_menu_previews() -> void:
	var seen := {}
	var actors: Array = _tiles.keys() + _foes.keys() + _db.heroes.keys() + _db.villains.keys()
	for id in actors:
		if seen.has(id):
			continue
		seen[id] = true
		var path := TableStyle.selection_portrait_path(str(id))
		if not path.is_empty():
			_previews.enqueue("actor", str(id), path, path.begins_with("res://assets/previews/"))
	for id in _db.locations:
		var path := "res://assets/previews/locations/%s.webp" % id
		var compact := ResourceLoader.exists(path)
		if not compact:
			path = str(_db.locations[id].get("texture", ""))
		if not path.is_empty() and ResourceLoader.exists(path):
			_previews.enqueue("location", str(id), path, compact)


func _pump_portraits() -> void:
	_previews.pump(_launching, _hover_request_path)
	if _launching:
		return
	if not _portraits_reported and _previews.group_ready("actor"):
		_portraits_reported = true
		for id in _tiles:
			_tiles[id].portrait = _previews.texture("actor", str(id))
			_tiles[id].queue_redraw()
		for id in _foes:
			_foes[id].portrait = _previews.texture("actor", str(id))
			_foes[id].queue_redraw()
		for id in _gallery_index_tiles:
			_gallery_index_tiles[id].portrait = _previews.texture("actor", str(id))
			_gallery_index_tiles[id].queue_redraw()
		PerformanceTrace.record("menu_visible_portraits", Time.get_ticks_msec()-_menu_started_ms,
			{"hero_tiles": _tiles.size(), "villain_tiles": _foes.size(), "cached_previews": _previews.cached_count()})
	if not _location_previews_ready and _previews.group_ready("location"):
		_location_previews_ready = true
		_publish_location_previews()
		PerformanceTrace.record("menu_location_previews", Time.get_ticks_msec()-_menu_started_ms,
			{"locations": _db.locations.size(), "cached_previews": _previews.cached_count()})


func _set_count(n: int) -> void:
	if _launching:
		return
	_count = n
	while _selected.size() > _count:
		_selected.pop_back()
	_refresh()


func _toggle(id: String) -> void:
	if _launching:
		return
	if _session != null:
		_session.sound("click")
	if _selected.has(id):
		_selected.erase(id)
	elif _selected.size() < _count:
		_selected.append(id)
	_refresh()


func _choose_random() -> void:
	if _selected.size() >= _count:
		return
	var available := _hero_ids.filter(func(id): return not _selected.has(id))
	if not available.is_empty():
		_toggle(str(available.pick_random()))


func _choose_villain(id: String) -> void:
	if _launching or _db.villains[id].get("campaign_only", false):
		return
	if _session != null:
		_session.sound("click")
	_villain = id
	_refresh()


func _refresh() -> void:
	for id in _tiles:
		var tile: Portrait = _tiles[id]
		tile.chosen = _selected.has(id)
		tile.order = _selected.find(id) + 1
		tile.set_favorite(_catalog.is_favorite("hero",id))
		tile.queue_redraw()
	for id in _foes:
		_foes[id].chosen = id == _villain
		_foes[id].set_favorite(_catalog.is_favorite("villain",id))
		_foes[id].queue_redraw()
	_status.text = "%d/%d · %d/%d" % [_hero_ids.size(),_db.heroes.size(),_selected.size(),_count]
	_foe_status.text = "%d / %d Schurken  •  Gewählt: %s" % [_foe_ids.size(),_db.villains.values().filter(func(v): return not v.get("campaign_only", false)).size(),_db.villains[_villain].name]
	for child in _selected_strip.get_children():
		_selected_strip.remove_child(child)
		child.queue_free()
	for i in _selected.size():
		var id: String = _selected[i]
		var chip := Button.new()
		chip.text = "%d. %s ×" % [i+1,_db.heroes[id].name]
		chip.tooltip_text = "Aus Team entfernen"
		SelectionLayout.style_button(chip,"ice",13)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		chip.pressed.connect(_toggle.bind(id))
		_selected_strip.add_child(chip)
	var v: Dictionary = _db.villains[_villain]
	_foe_name.text = str(v.name).to_upper()
	_foe_info.text = v.description
	_foe_bam.text = v.bam.text
	if v.has("members"):
		_foe_health.text = "6 GEGNER  /  JE %d LP" % _count
		_foe_status.text = "Modus gewählt   •   Sinister Six   /   Für eine Einzelpartie einen Schurken anklicken"
	else:
		_foe_health.text = "%d LP  /  %d HELDEN" % [v.health[str(_count)],_count]
	if v.get("invulnerable", false):
		_foe_health.text = "%d MASTERPLÄNE" % (8 + _count)
	_foe_info.add_theme_font_size_override("font_size", 16 if v.description.length() > 137 else 19)
	_foe_info.tooltip_text = v.description + "\n" + str(v.get("setup_text", ""))
	_random.disabled = _selected.size() >= _count or _hero_ids.all(func(id): return _selected.has(id))
	_random.tooltip_text = "Zufälliger Held aus den aktuellen Suchergebnissen"
	var pool_ready := LocationPool.enabled_ids(_db, _excluded_locations).size() >= LocationPool.required_count(_db)
	_next.disabled = _selected.size() != _count
	_play.disabled = _selected.size() != _count or not pool_ready
	_training.disabled = _play.disabled
	_refresh_location_pool()
	roster_changed.emit()
	_play.tooltip_text = "Zu wenige spielbare Orte." if not pool_ready else ("Wähle %d Helden." % _count if _play.disabled else "Partie gegen " + v.name)


func _set_hero_visible(on: bool, id: String) -> void:
	if on:
		_hidden_heroes.erase(id)
	elif not _hidden_heroes.has(id):
		_hidden_heroes.append(id)
		_selected.erase(id)
	_save_hero_visibility()
	_apply_hero_filters()


func _save_hero_visibility() -> void:
	if not HeroVisibility.save_hidden(hero_visibility_path, _hidden_heroes):
		push_warning("Heldenauswahl konnte nicht gespeichert werden.")
