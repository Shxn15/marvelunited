class_name HeroRoster
extends SelectionPanels
## Hero and villain rosters of the selection screen: filters, favorites, visibility,
## the virtualized portrait grids, menu previews and the chosen team.
## hero_selection.gd builds the screen, switches its pages and launches matches on top of this.


signal roster_changed
signal tv_requested

const Draft := preload("res://scripts/view/hero_skin.gd")
const Breakdown := preload("res://scripts/view/hero_breakdown.gd")
const HeroTile := preload("res://scripts/view/hero_tile.gd")
const TeamSlot := preload("res://scripts/view/hero_slot.gd")
const Profile := preload("res://scripts/view/hero_profile.gd")
var _profile: Profile
var _slots: Array[TeamSlot] = []
var _summaries := {}
var _shown_id := ""
var _team_total: Label
var _team_status: Label
var _team_hint: Label
var _next_hint: Label
var _filter_panel: Panel
var _filter_button: Button
var _filter_all: Button
var _team_chips := {}
var _no_profile: Label

const FoeProfile := preload("res://scripts/view/villain_profile.gd")
var _foe_profile: FoeProfile
var _review_slots: Array[TeamSlot] = []
var _preview_id := ""
var _foe_filter: Button
var _foe_panel: Panel
var _foe_all: Button
var _foe_pack: OptionButton
var _foe_sort: OptionButton
var _foe_chips := {}
var _foe_random: Button
var _six: Button
var _play_title: Label
var _play_target: Label


func _apply_hero_filters() -> void:
	if _launching:
		return
	var ids := _catalog.sorted_ids(_db.heroes,"hero",_hero_search.text,SelectionLayout.selected_filter_value(_team_filter),SelectionLayout.selected_filter_value(_pack_filter),_hero_favorites.button_pressed,_sort_filter.selected).filter(func(id): return not _unavailable(id))
	if ids != _hero_ids:
		_hero_ids = ids
		_clear_tiles(_tiles,_hero_content)
		_hero_first = -1
		_hero_last = -1
		_hero_scroll.scroll_vertical = 0
		_hero_content.custom_minimum_size = _grid_size(ids.size())
		_refresh_visible_heroes()
	_hero_empty.visible = ids.is_empty()
	if _shown_id not in ids:
		_shown_id = str(ids.front()) if not ids.is_empty() else ""
	_refresh()


## Hidden by the player or not yet allowed by the running campaign.
func _unavailable(id: String) -> bool:
	return _hidden_heroes.has(id) or _banned_heroes.has(id)


func set_banned(ids: Array) -> void:
	if ids == _banned_heroes:
		return
	_banned_heroes = ids.duplicate()
	for id: String in ids:
		_selected.erase(id)
	_apply_hero_filters()


func _filtered_foes() -> Array:
	var pack := SelectionLayout.selected_filter_value(_foe_pack)
	var ids := _catalog.sorted_ids(_db.villains,"villain",_foe_search.text,"",pack,
		_foe_favorites.button_pressed,maxi(0,_foe_sort.selected-1))
	var first := str(_db.scenario.villain)
	if _foe_sort.selected == 0 and ids.has(first):
		ids.erase(first)
		ids.push_front(first)
	return ids


func _reset_foe_filters() -> void:
	_foe_search.text = ""
	_foe_pack.select(0)
	_foe_sort.select(0)
	_foe_favorites.set_pressed_no_signal(false)
	_apply_foe_filters()


func _apply_foe_filters() -> void:
	if _launching:
		return
	var ids := _filtered_foes()
	if ids != _foe_ids:
		_foe_ids = ids
		_clear_tiles(_foes,_foe_content)
		_foe_first = -1
		_foe_last = -1
		_foe_scroll.scroll_vertical = 0
		_foe_content.custom_minimum_size = _grid_size(ids.size())
		_refresh_visible_foes()
	_foe_empty.visible = ids.is_empty()
	if _preview_id not in ids:
		_preview_id = str(ids.front()) if not ids.is_empty() else _villain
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
		var tile := HeroTile.new()
		tile.setup(id,_db.heroes[id].name,HERO_TILE,false)
		tile.portrait = _previews.texture("actor", str(id))
		tile.showing = _shown_id == id
		tile.mouse_entered.connect(_preview_hero.bind(id))
		tile.focus_entered.connect(_preview_hero.bind(id))
		tile.chosen = _selected.has(id)
		tile.order = _selected.find(id) + 1
		tile.pressed.connect(_toggle.bind(id))
		tile.inspect.connect(_open_gallery.bind(id,1))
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
		var tile := HeroTile.new()
		tile.foe = true
		tile.setup(id,_db.villains[id].name,HERO_TILE,false)
		tile.portrait = _previews.texture("actor", str(id))
		tile.showing = id == _preview_id
		tile.mouse_entered.connect(_preview_villain.bind(id))
		tile.focus_entered.connect(_preview_villain.bind(id))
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
	var actors: Array = [_shown_id] + _tiles.keys() + _foes.keys() + _db.heroes.keys() + _db.villains.keys()
	for id in actors:
		if str(id).is_empty() or seen.has(id):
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
	_profile.piece.pump(_previews, not _choosing_foe and not _gallery and not _shown_id.is_empty())
	_foe_profile.piece.pump(_previews, _choosing_foe and not _gallery)
	if not _portraits_reported:
		# Publish ready thumbnails on the visible page without waiting for
		# the entire library. Avoid repeatedly redrawing populated tiles.
		for grid: Dictionary in [_tiles,_foes]:
			for id in grid:
				var tile: HeroTile = grid[id]
				if not tile.portrait:
					tile.portrait = _previews.texture("actor", str(id))
					if tile.portrait:
						tile.queue_redraw()
		if _profile.current:
			_profile.piece.offer_preview(_previews.texture("actor",_shown_id))
		if _choosing_foe:
			_foe_profile.piece.offer_preview(_previews.texture("actor",_preview_id))
		for slot in _slots + _review_slots:
			if slot.hero and not slot.portrait:
				slot.portrait = _previews.texture("actor", slot.hero.hero_id)
				if slot.portrait:
					slot.queue_redraw()
	if not _portraits_reported and _previews.group_ready("actor"):
		_portraits_reported = true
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
	for key in _sizes:
		_sizes[key].set_pressed_no_signal(n == key)
	while _selected.size() > _count:
		_selected.pop_back()
	_refresh()


func _toggle(id: String) -> void:
	if _launching or _gallery or not _db.heroes.has(id):
		return
	var added := not _selected.has(id)
	if added and (_selected.size() >= _count or _unavailable(id)):
		return
	if _session != null:
		_session.sound("click")
	if added:
		_selected.append(id)
	else:
		_selected.erase(id)
	_shown_id = id
	_refresh()
	if added:
		_slots[_selected.size()-1].punch()
		_profile.piece.punch()


func _summary(id: String) -> Breakdown:
	if id.is_empty():
		return null
	if not _summaries.has(id):
		_summaries[id] = Breakdown.new(_db.heroes[id])
	return _summaries[id]


func _preview_hero(id: String) -> void:
	if _launching or _gallery or _choosing_foe or id == _shown_id or _unavailable(id):
		return
	# Keep the preview while crossing the gap to the profile controls.
	var previous := _shown_id
	_shown_id = id
	for key in [previous, id]:
		if _tiles.has(key):
			_tiles[key].showing = key == id
			_tiles[key].queue_redraw()
	_set_profile()
	if _selected.size() < _count:
		_set_slot(_selected.size())


func _set_profile() -> void:
	var order := _selected.find(_shown_id) + 1
	var next := _selected.size()+1 if _selected.size() < _count else 0
	_no_profile.visible = _shown_id.is_empty()
	_profile.present(_summary(_shown_id), _previews.texture("actor",_shown_id),
		order, next, _catalog.is_favorite("hero",_shown_id))


func _set_slot(i: int) -> void:
	var preview := i == _selected.size() and i < _count and not _shown_id.is_empty() and not _selected.has(_shown_id)
	var id: String = _selected[i] if i < _selected.size() else _shown_id if preview else ""
	_slots[i].assign(_summary(id), _previews.texture("actor",id), preview, i >= _count)


func _refresh_draft() -> void:
	_status.text = "%d / %d" % [_hero_ids.size(), _db.heroes.size()]
	_team_total.text = "%d / %d" % [_selected.size(), _count]
	var missing := _count - _selected.size()
	var caption := "NOCH 1 HELD" if missing == 1 else "NOCH %d HELDEN" % missing
	_next_hint.text = "02   /   SCHURKE WÄHLEN" if missing == 0 else caption
	if _mode == "days_of_future_past" and missing == 0:
		_next_hint.text = "SENTINELS STARTEN"
	if _mode == "score" and missing == 0:
		_next_hint.text = "DEADPOOL STARTEN"
	if _mode in ["prelude","survival"] and missing == 0:
		_next_hint.text = "VORSPIEL STARTEN" if _mode == "prelude" else "APOCALYPSE STARTEN"
	_team_status.text = "TEAM BEREIT" if missing == 0 else "%d / %d HELDEN" % [_selected.size(),_count]
	_team_status.add_theme_color_override("font_color", Draft.GOLD if missing == 0 else Draft.WHITE)
	var names := PackedStringArray()
	for id in _selected:
		names.append(str(_db.heroes[id].name))
	_team_hint.text = "   ·   ".join(names) if missing == 0 else ("Noch 1 Held fehlt" if missing == 1 else "Noch %d Helden fehlen" % missing)
	_filter_all.set_pressed_no_signal(_team_filter.selected == 0 and not _hero_favorites.button_pressed and _pack_filter.selected == 0)
	for name_key in _team_chips:
		_team_chips[name_key].set_pressed_no_signal(SelectionLayout.selected_filter_value(_team_filter) == name_key)
	_filter_button.text = "FILTER +" if _team_filter.selected + _pack_filter.selected + _sort_filter.selected > 0 else "FILTER"
	_set_profile()
	for i in _slots.size():
		_set_slot(i)


func _choose_random() -> void:
	if _selected.size() >= _count:
		return
	var available := _hero_ids.filter(func(id): return not _selected.has(id))
	if not available.is_empty():
		_toggle(str(available.pick_random()))


func _preview_villain(id: String) -> void:
	if not _choosing_foe or _launching or _gallery or _preview_id == id:
		return
	var previous := _preview_id
	_preview_id = id
	for key in [previous,id]:
		if _foes.has(key):
			_foes[key].showing = key == id
			_foes[key].queue_redraw()
	_set_foe_profile()


func _set_foe_profile() -> void:
	_foe_profile.present(_db.villains[_preview_id],_count,_previews.texture("actor",_preview_id),
		_preview_id == _villain,_catalog.is_favorite("villain",_preview_id))


func _choose_random_foe() -> void:
	if _foe_ids.is_empty():
		return
	var candidates := _foe_ids.duplicate()
	if candidates.size() > 1:
		candidates.erase(_villain)
	_choose_villain(str(candidates.pick_random()))


func _choose_villain(id: String) -> void:
	if _launching or _gallery or not _db.villains.has(id):
		return
	var actor: Dictionary = _db.villains[id]
	if actor.get("campaign_only", false) and not actor.has("members"):
		return
	if _session != null:
		_session.sound("click")
	_villain = id
	_preview_id = id
	var index := _foe_ids.find(id)
	if index >= 0:
		var y := _grid_position(index).y
		var top := _foe_scroll.scroll_vertical
		if y < top or y + HERO_TILE.y > top + _foe_scroll.size.y:
			_foe_scroll.scroll_vertical = maxi(0,int(y-6))
			_refresh_visible_foes()
	_refresh()
	_foe_profile.piece.punch()


func _refresh_foe_draft(actor: Dictionary) -> void:
	_foe_health.text = FoeProfile.health_text(actor,_count)
	var total := _db.villains.values().filter(func(v): return not v.get("campaign_only",false)).size()
	Draft.fit(_foe_status,"%d / %d" % [_foe_ids.size(),total],17)
	_foe_random.disabled = _foe_ids.is_empty()
	_foe_all.set_pressed_no_signal(_foe_pack.selected == 0 and not _foe_favorites.button_pressed)
	_foe_filter.text = "FILTER +" if _foe_pack.selected + _foe_sort.selected > 0 else "FILTER"
	for pack in _foe_chips:
		_foe_chips[pack].set_pressed_no_signal(SelectionLayout.selected_filter_value(_foe_pack) == pack)
	_six.set_pressed_no_signal(actor.has("members"))
	if not _choosing_foe:
		return
	if _preview_id.is_empty():
		_preview_id = _villain
	var title := str(actor.name).to_upper()
	Draft.fit(_foe_name,"GEGEN  " + title,26)
	_play_target.text = "SECHS GEGNER" if actor.has("members") else "EINZELPARTIE"
	for i in _review_slots.size():
		var id := str(_selected[i]) if i < _selected.size() else ""
		_review_slots[i].assign(_summary(id),_previews.texture("actor",id),false,i >= _count)
	_set_foe_profile()


func _refresh() -> void:
	for id in _tiles:
		var tile: HeroTile = _tiles[id]
		tile.showing = id == _shown_id
		tile.chosen = _selected.has(id)
		tile.order = _selected.find(id) + 1
		tile.set_favorite(_catalog.is_favorite("hero",id))
		tile.queue_redraw()
	for id in _foes:
		_foes[id].showing = id == _preview_id
		_foes[id].chosen = id == _villain
		_foes[id].set_favorite(_catalog.is_favorite("villain",id))
		_foes[id].queue_redraw()
	_refresh_draft()
	var v: Dictionary = _db.villains[_villain]
	_refresh_foe_draft(v)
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
