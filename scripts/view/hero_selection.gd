extends CanvasLayer
## Auswahlreihenfolge = Zugreihenfolge. Alle Profile zeigen das echte Deck.

const HeroVisibility := preload("res://scripts/view/hero_visibility.gd")
const LocationPoolView := preload("res://scripts/view/location_pool_view.gd")
const GalleryPages := preload("res://scripts/view/gallery_pages.gd")
const SelectionLayout := preload("res://scripts/view/selection_layout.gd")
const Backdrop := preload("res://scripts/view/selection_backdrop.gd")
const Portrait := preload("res://scripts/view/portrait_button.gd")
const Brand := preload("res://scripts/view/brand.gd")
const LocationPool := preload("res://scripts/core/location_pool.gd")
const Campaign := preload("res://scripts/core/gauntlet.gd")
var _sizes := {}
var _db: ContentDB
var _start: Callable
var _count := 2
var _selected: Array = []
var _villain := "ultron"
var _tiles: Dictionary = {}
var _foes: Dictionary = {}
var _status: Label
var _play: Button
var _random: Button
var _hero_page: Control
var _foe_page: Control
var _next: Button
var _back: Button
var _heading: Label
var _choosing_foe := false
var _training: Button
var _session: ReleaseSessionService
var _foe_name: Label
var _foe_health: Label
var _foe_info: Label
var _foe_bam: Label
var _gallery: Control
var _gallery_index := false
var _gallery_from_index := false
var _gallery_index_tiles: Dictionary = {}
var _wiki_profiles: Dictionary = {}
var _page: Control
var _return_focus: Control

const HERO_TILE := Vector2(112,145)
const HERO_STEP := 119.0
const HERO_ROW_STEP := 152.0
const HERO_COLS := 12
const HERO_PADDING := 10.0
const HERO_BUFFER := 1
var _hero_ids: Array = []
var _hero_scroll: ScrollContainer
var _hero_content: Control
var _hero_first := -1
var _hero_last := -1
const MenuPreviewCache := preload("res://scripts/view/menu_preview_cache.gd")
var _previews := MenuPreviewCache.new()
var _location_previews_ready := false
var _location_images: Dictionary = {}
var _location_statuses: Dictionary = {}
var _location_search: LineEdit
var _location_expansion: OptionButton
var _location_state_filter: OptionButton
var _location_preview: TextureRect
var _location_preview_title: Label
var _location_preview_text: Label
var _location_empty: Label
var _hover_id := ""
var _hover_deadline := 0
var _hover_request_path := ""
var _hover_request_id := ""
var _menu_started_ms := 0
var _menu_reported := false
var _portraits_reported := false
var _foe_ids: Array = []
var _foe_scroll: ScrollContainer
var _foe_content: Control
var _foe_first := -1
var _foe_last := -1
var _gallery_pending: Array[Dictionary] = []
var _launching := false
var _catalog := RosterCatalog.new()
var _hidden_heroes: Array = []
var hero_visibility_path := "user://hero_visibility.cfg"
var _hero_search: LineEdit
var _foe_search: LineEdit
var _team_filter: OptionButton
var _pack_filter: OptionButton
var _sort_filter: OptionButton
var _hero_favorites: Button
var _foe_favorites: Button
var _hero_empty: Label
var _foe_empty: Label
var _selected_strip: HBoxContainer
var _foe_status: Label
var _locations_button: Button
var _location_dialog: AcceptDialog
var _location_count_label: Label
var _location_checks: Dictionary = {}
var _excluded_locations: Array = []
const FOE_TILE := HERO_TILE


func setup(db: ContentDB, start: Callable) -> void:
	_session = ReleaseSessionService.lookup(self)
	_menu_started_ms = Time.get_ticks_msec()
	_db = db
	var profile_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/hero_profiles.json"))
	if profile_data is Dictionary:
		_wiki_profiles = profile_data
	_excluded_locations = LocationPool.load_excluded(db)
	_catalog.load_favorites()
	_hidden_heroes = HeroVisibility.load_hidden(hero_visibility_path)
	_start = start
	layer = 50
	var background := Backdrop.new()
	add_child(background)
	background.setup()
	background.theme = TableStyle.theme()
	var canvas := SelectionLayout.make_canvas(background)
	SelectionLayout.place(canvas, Brand.new(), Rect2(76,20,131,84))
	SelectionLayout.make_line(canvas,Rect2(231,31,2,63))
	_heading = SelectionLayout.make_label(canvas,"1 / 2 · HELDEN",40,Rect2(258,18,406,80))
	var campaign := SelectionLayout.make_button(canvas,"INFINITY GAUNTLET",Rect2(676,31,239,57),"blue",20)
	campaign.tooltip_text = "Kampagne · Drei Infinity Battles und das Finale gegen Thanos"
	campaign.pressed.connect(_open_gauntlet)
	var options := SelectionLayout.make_button(canvas,"OPTIONEN",Rect2(925,31,155,57),"ice",19)
	options.pressed.connect(func():
		if not _gallery and not _launching:
			preload("res://scripts/view/game_options.gd").show_settings(self))
	_hero_page = Control.new()
	_foe_page = Control.new()
	for page in [_hero_page, _foe_page]:
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		SelectionLayout.place(canvas, page, Rect2(0,0,1600,900))
	_foe_page.hide()
	SelectionLayout.make_label(_hero_page,"TEAMGRÖSSE",21,Rect2(1096,33,160,50),TableStyle.PAPER,TableStyle.name_font)
	var group := ButtonGroup.new()
	for n in [2,3,4]:
		var button := SelectionLayout.make_button(_hero_page,str(n),Rect2(1241+98*(n-2),31,86,57))
		button.toggle_mode = true
		button.button_group = group
		_sizes[n] = button
		button.button_pressed = n == _count
		button.pressed.connect(_set_count.bind(n))
	SelectionLayout.draw_rule(canvas,115)
	SelectionLayout.make_label(_hero_page,"HELDEN",24,Rect2(77,124,104,40))
	_hero_search = SelectionLayout.make_search_box(_hero_page,"Helden suchen …",Rect2(183,125,228,35))
	_team_filter = SelectionLayout.make_option(_hero_page,Rect2(419,125,210,35),"Alle Teams",_categories(true))
	_pack_filter = SelectionLayout.make_option(_hero_page,Rect2(637,125,190,35),"Alle Sets",_categories(false))
	_sort_filter = SelectionLayout.make_option(_hero_page,Rect2(835,125,145,35),"A–Z",["Z–A","Favoriten zuerst"])
	_hero_favorites = SelectionLayout.make_button(_hero_page,"Favoriten",Rect2(988,125,150,35),"ice",16)
	_hero_favorites.toggle_mode = true
	var reset := SelectionLayout.make_button(_hero_page,"Reset",Rect2(1146,125,92,35),"ice",16)
	reset.pressed.connect(_reset_hero_filters)
	var manage := SelectionLayout.make_button(_hero_page,"HELDEN VERWALTEN",Rect2(1244,125,155,35),"ice",14)
	manage.pressed.connect(_manage_heroes)
	_status = SelectionLayout.make_label(_hero_page,"",14,Rect2(1404,124,116,40),Color("#e2f5ff"),TableStyle.body_font)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hero_ids = _catalog.sorted_ids(db.heroes,"hero","","","",false,0).filter(func(id): return not _hidden_heroes.has(id))
	_hero_scroll = ScrollContainer.new()
	SelectionLayout.style_scroll(_hero_scroll)
	SelectionLayout.place(_hero_page,_hero_scroll,Rect2(62,166,1458,630))
	_random = SelectionLayout.make_button(_hero_page,"ZUFALL",Rect2(720,812,120,33),"ice",16)
	_random.pressed.connect(_choose_random)
	_hero_content = Control.new()
	_hero_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_content.custom_minimum_size = _grid_size(_hero_ids.size())
	_hero_scroll.add_child(_hero_content)
	_hero_empty = SelectionLayout.make_label(_hero_page,"Keine passenden Helden",25,Rect2(85,400,1400,55))
	_hero_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_empty.visible = _hero_ids.is_empty()
	SelectionLayout.make_label(_foe_page,"SCHURKE",24,Rect2(77,124,130,40))
	_foe_search = SelectionLayout.make_search_box(_foe_page,"Schurken suchen …",Rect2(210,125,245,35))
	_foe_favorites = SelectionLayout.make_button(_foe_page,"Favoriten",Rect2(463,125,164,35),"ice",16)
	_foe_favorites.toggle_mode = true
	_foe_status = SelectionLayout.make_label(_foe_page,"",17,Rect2(649,124,650,40),Color("#e2f5ff"),TableStyle.body_font)
	_locations_button = SelectionLayout.make_button(_foe_page,"ORTE",Rect2(1320,125,200,35),"ice",16)
	_locations_button.tooltip_text = "Orte für den zufälligen Spielaufbau ein- und ausschalten"
	_locations_button.pressed.connect(_open_location_pool)
	_foe_ids = _catalog.sorted_ids(db.villains,"villain","","","",false,0)
	if _foe_ids.has("ultron"):
		_foe_ids.erase("ultron")
		_foe_ids.push_front("ultron")
	_foe_scroll = ScrollContainer.new()
	SelectionLayout.style_scroll(_foe_scroll)
	_foe_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	SelectionLayout.place(_foe_page,_foe_scroll,Rect2(62,166,1458,470))
	_foe_content = Control.new()
	_foe_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foe_content.custom_minimum_size = _grid_size(_foe_ids.size())
	_foe_scroll.add_child(_foe_content)
	_foe_empty = SelectionLayout.make_label(_foe_page,"Keine passenden Schurken",19,Rect2(85,365,1400,50))
	_foe_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_foe_empty.hide()

	var gallery_button := SelectionLayout.make_button(_hero_page,"GALERIE",Rect2(850,812,130,33),"ice",16)
	gallery_button.pressed.connect(_open_hero_index)
	var stats_button := SelectionLayout.make_button(_hero_page,"STATISTIKEN",Rect2(990,812,166,33),"ice",16)
	stats_button.pressed.connect(func(): MatchHistory.show_dialog(self,_db))
	var info := Panel.new()
	info.add_theme_stylebox_override("panel",HudSkin.panel("panel_dark"))
	SelectionLayout.place(_foe_page,info,Rect2(77,644,1443,151))
	_foe_name = SelectionLayout.make_label(info,"",34,Rect2(32,12,484,50),HudSkin.PAPER)
	_foe_health = SelectionLayout.make_label(info,"",22,Rect2(1115,12,292,45),Color("#ffadba"),TableStyle.name_font)
	_foe_health.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	SelectionLayout.make_line(info,Rect2(34,60,1375,2),Color("#5382a64d"))
	_foe_info = SelectionLayout.make_label(info,"",19,Rect2(35,66,725,76),HudSkin.PAPER,TableStyle.body_font)
	_foe_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SelectionLayout.place(info,TableStyle.icon(preload("res://assets/textures/tokens/bam.svg"),72),Rect2(783,72,65,65))
	_foe_bam = SelectionLayout.make_label(info,"",18,Rect2(865,66,540,76),HudSkin.PAPER,TableStyle.body_font)
	_foe_bam.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SelectionLayout.make_label(_hero_page,"TEAM / ZUGFOLGE   •   Rechtsklick: Karten   •   Stern: Favorit",14,Rect2(79,827,630,21),Color.WHITE,TableStyle.body_font)
	_selected_strip = HBoxContainer.new()
	_selected_strip.add_theme_constant_override("separation",4)
	SelectionLayout.place(_hero_page,_selected_strip,Rect2(79,851,630,31))
	_next = SelectionLayout.make_button(_hero_page,"WEITER    »",Rect2(1176,805,344,77),"ruby",31)
	_next.pressed.connect(_show_foe_page)
	_back = SelectionLayout.make_button(_foe_page,"«    ZURÜCK",Rect2(79,805,255,77),"ice",25)
	_back.pressed.connect(_show_hero_page)
	_play = SelectionLayout.make_button(_foe_page,"SPIELEN    »",Rect2(1176,805,344,77),"ruby",31)
	_play.pressed.connect(_launch)
	_training = SelectionLayout.make_button(_foe_page,"TRAININGSRAUM",Rect2(720,812,215,62),"ice",23)
	_training.pressed.connect(_launch_training)
	var resume := SelectionLayout.make_button(_hero_page,"FORTSETZEN",Rect2(945,850,211,32),"ice",16)
	resume.disabled = _session == null or not _session.has_save()
	resume.pressed.connect(func():
		if not _gallery and not _launching and _session != null:
			_launching = true
			_session.resume_requested = true
			_start.call([]))
	_villain = str(db.scenario.villain)
	if _session != null and not _session.resume_error.is_empty():
		var dialog := AcceptDialog.new()
		SelectionLayout.style_dialog(dialog)
		dialog.title = "Spielstand"
		dialog.dialog_text = _session.resume_error
		_session.resume_error = ""
		add_child(dialog)
		dialog.confirmed.connect(dialog.queue_free)
		dialog.popup_centered.call_deferred()
	_hero_search.text_changed.connect(func(_value): _apply_hero_filters())
	_team_filter.item_selected.connect(func(_index): _apply_hero_filters())
	_pack_filter.item_selected.connect(func(_index): _apply_hero_filters())
	_sort_filter.item_selected.connect(func(_index): _apply_hero_filters())
	_hero_favorites.toggled.connect(func(_value): _apply_hero_filters())
	_foe_search.text_changed.connect(func(_value): _apply_foe_filters())
	_foe_favorites.toggled.connect(func(_value): _apply_foe_filters())
	_refresh_visible_heroes()
	_refresh_visible_foes()
	_queue_menu_previews()
	_refresh()
	if _session and _session.open_gauntlet:
		_session.open_gauntlet = false
		_open_gauntlet.call_deferred()


func _open_gauntlet() -> void:
	if _gallery or _launching:
		return
	var state := Campaign.load_point()
	if _session and not _session.next_gauntlet.is_empty():
		state = _session.next_gauntlet.duplicate(true)
	if _selected.is_empty() and not state.is_empty():
		var team: Array = state.team.filter(func(id): return _db.heroes.has(id))
		if _sizes.has(team.size()):
			_selected = team.duplicate()
			_sizes[team.size()].button_pressed = true
			_set_count(team.size())
	var modal := preload("res://scripts/view/gauntlet_menu.gd").new()
	add_child(modal)
	var choose := func(ids: Array):
		_launching = true
		await get_tree().process_frame
		await get_tree().process_frame
		_start.call(ids)
	modal.setup(_db, state, _selected if _selected.size() == _count else [], LocationPool.enabled_ids(_db, _excluded_locations), choose)


func _categories(by_team: bool) -> Array:
	var result: Array = []
	for actor in _db.heroes.values():
		var tags: Array = RosterCatalog.teams(actor) if by_team else [RosterCatalog.expansion(actor)]
		for tag in tags:
			if not result.has(tag):
				result.append(tag)
	result.sort()
	return result


func _clear_tiles(tiles: Dictionary,parent: Control) -> void:
	for id in tiles.keys():
		var tile: Portrait = tiles[id]
		parent.remove_child(tile)
		tile.queue_free()
	tiles.clear()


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


## Both pages share one vertically virtualized portrait grid.
func _grid_size(count: int) -> Vector2:
	var rows := ceili(float(count) / HERO_COLS)
	return Vector2(HERO_PADDING * 2.0 + (HERO_COLS - 1) * HERO_STEP + HERO_TILE.x, HERO_PADDING * 2.0 + maxf(0.0, rows * HERO_ROW_STEP - 7.0))


func _grid_window(scroll: ScrollContainer, count: int) -> Vector2i:
	return SelectionLayout.hero_window(float(scroll.scroll_vertical), scroll.size.y, count, HERO_PADDING, HERO_ROW_STEP, HERO_COLS, HERO_BUFFER)


func _grid_position(index: int) -> Vector2:
	return Vector2(HERO_PADDING + (index % HERO_COLS) * HERO_STEP, HERO_PADDING + floori(float(index) / HERO_COLS) * HERO_ROW_STEP)


func _show_foe_page() -> void:
	if _launching or _gallery or _selected.size() != _count:
		return
	_choosing_foe = true
	_hero_page.hide()
	_foe_page.show()
	_heading.text = "2 / 2 · SCHURKEN"
	_refresh_visible_foes()
	_refresh()
	_back.grab_focus()


func _show_hero_page() -> void:
	if _launching or _gallery:
		return
	_choosing_foe = false
	_foe_page.hide()
	_hero_page.show()
	_heading.text = "1 / 2 · HELDEN"
	_refresh_visible_heroes()
	_refresh()
	_next.grab_focus()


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


func _process(_delta: float) -> void:
	if _hero_scroll == null:
		return
	if not _gallery and not _launching:
		_refresh_visible_heroes()
		_refresh_visible_foes()
	if not _menu_reported:
		_menu_reported = true
		print("MENU_LAYOUT_MS ", Time.get_ticks_msec() - _menu_started_ms, " roster=", _hero_ids.size(), " live_tiles=", _tiles.size())
		PerformanceTrace.record("menu_layout", Time.get_ticks_msec()-_menu_started_ms,
			{"hero_roster": _hero_ids.size(), "villain_roster": _foe_ids.size(),
			"hero_tiles": _tiles.size(), "villain_tiles": _foes.size()})
	_pump_portraits()
	_pump_location_hover()
	_pump_gallery()


func _exit_tree() -> void:
	if is_instance_valid(_session) and _session.is_inside_tree():
		for path in _previews.pending_paths():
			_session.retire_texture_request(path)
		if not _hover_request_path.is_empty():
			_session.retire_texture_request(_hover_request_path)
	_previews.clear()
	_hover_request_path = ""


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
	_play.tooltip_text = "Zu wenige spielbare Orte." if not pool_ready else ("Wähle %d Helden." % _count if _play.disabled else "Partie gegen " + v.name)


## Location settings are independent of hero filters and apply only to new games.
func _open_location_pool() -> void:
	if _gallery or _launching or is_instance_valid(_location_dialog):
		return
	var ui := LocationPoolView.build(self, _db, _enable_all_locations, _set_location_enabled, _show_location_hover, _leave_location_hover, _filter_locations, _close_location_pool)
	_location_dialog = ui.dialog
	_location_search = ui.search
	_location_expansion = ui.expansion
	_location_state_filter = ui.state_filter
	_location_count_label = ui.count_label
	_location_empty = ui.empty_label
	_location_preview_title = ui.preview_title
	_location_preview = ui.preview_image
	_location_preview_text = ui.preview_text
	_location_checks = ui.checks
	_location_images = ui.images
	_location_statuses = ui.statuses
	_clear_location_hover()
	if _location_previews_ready:
		_publish_location_previews()
	_refresh_location_pool()
	_location_dialog.popup_centered(Vector2i(1220, 650))


func _enable_all_locations() -> void:
	_excluded_locations.clear()
	_save_location_pool()
	_refresh_location_pool()


func _publish_location_previews() -> void:
	for id in _location_images:
		_location_images[id].texture = _previews.texture("location", str(id))


func _filter_locations() -> void:
	if not is_instance_valid(_location_dialog):
		return
	var query := _location_search.text.strip_edges().to_lower()
	var expansion := _location_expansion.get_item_text(_location_expansion.selected)
	var visible_count := 0
	for id in _location_checks:
		var entry: Dictionary = _db.locations[id]
		var enabled := not _excluded_locations.has(id)
		var matches := LocationPoolView.matches_filter(entry, str(id), query, expansion, _location_expansion.selected, _location_state_filter.selected, enabled)
		_location_checks[id].visible = matches
		if matches:
			visible_count += 1
		elif _hover_id == id:
			_clear_location_hover()
	_location_empty.visible = visible_count == 0


func _show_location_hover(id: String) -> void:
	if not is_instance_valid(_location_dialog) or not _db.locations.has(id):
		return
	if _hover_id == id:
		return
	_hover_id = id
	_hover_deadline = Time.get_ticks_msec() + 120
	var entry: Dictionary = _db.locations[id]
	_location_preview_title.text = str(entry.get("name", id))
	_location_preview_text.text = str(entry.get("end_of_turn", {}).get("text", ""))
	_location_preview.texture = null


func _leave_location_hover(id: String) -> void:
	if _hover_id == id:
		_clear_location_hover()


func _clear_location_hover() -> void:
	_hover_id = ""
	_hover_deadline = 0
	if is_instance_valid(_location_preview):
		_location_preview.texture = null
		_location_preview_title.text = "ORTSVORSCHAU"
		_location_preview_text.text = "Fahre mit der Maus über einen Ort, um die Originalkarte zu lesen."


func _pump_location_hover() -> void:
	if not _hover_request_path.is_empty():
		var status := ResourceLoader.load_threaded_get_status(_hover_request_path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var texture := ResourceLoader.load_threaded_get(_hover_request_path) as Texture2D
			if _hover_id == _hover_request_id and is_instance_valid(_location_preview):
				_location_preview.texture = texture
		_hover_request_path = ""
		_hover_request_id = ""
	if _hover_id.is_empty() or _hover_deadline == 0 or Time.get_ticks_msec() < _hover_deadline:
		return
	if not is_instance_valid(_location_preview):
		return
	if _location_preview.texture != null:
		_hover_deadline = 0
		return
	var path := str(_db.locations[_hover_id].get("texture", ""))
	if _previews.has_pending(path):
		return
	_hover_deadline = 0
	if not path.is_empty() and ResourceLoader.exists(path):
		if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			_hover_request_path = path
			_hover_request_id = _hover_id


func _close_location_pool() -> void:
	_clear_location_hover()
	_location_checks.clear()
	_location_images.clear()
	_location_statuses.clear()
	_location_count_label = null
	if is_instance_valid(_location_dialog):
		_location_dialog.queue_free()
	_location_dialog = null
	_location_preview = null


func _set_location_enabled(enabled: bool, id: String) -> void:
	if LocationPool.set_enabled(_db, _excluded_locations, id, enabled):
		_save_location_pool()
	_refresh_location_pool()


func _save_location_pool() -> void:
	if not LocationPool.save_excluded(_excluded_locations):
		push_warning("Ortsauswahl konnte nicht gespeichert werden.")


func _refresh_location_pool() -> void:
	var count := LocationPool.enabled_ids(_db, _excluded_locations).size()
	var required := LocationPool.required_count(_db)
	if is_instance_valid(_locations_button):
		_locations_button.text = "ORTE  %d/%d" % [count, LocationPool.enabled_ids(_db, []).size()]
	if is_instance_valid(_location_count_label):
		_location_count_label.text = "%d von %d aktiv" % [count, LocationPool.enabled_ids(_db, []).size()]
	for id in _location_checks:
		var check: Button = _location_checks[id]
		var enabled := not _excluded_locations.has(id)
		check.set_pressed_no_signal(enabled)
		check.disabled = enabled and count <= required
		var image: TextureRect = _location_images[id]
		image.modulate = Color.WHITE if enabled else Color(0.45, 0.45, 0.45, 0.75)
		var status: Label = _location_statuses[id]
		status.text = "✓ AKTIV" if enabled else "– INAKTIV"
		status.add_theme_color_override("font_color", Color("#17623c") if enabled else Color("#7b2941"))
	if is_instance_valid(_location_dialog):
		_filter_locations()


func _launch_training() -> void:
	if _choosing_foe and not _play.disabled and not _gallery and not _launching:
		_db.scenario["training"] = true
		_launch()


func _launch() -> void:
	if _choosing_foe and not _play.disabled and not _gallery and not _launching:
		var pool := LocationPool.enabled_ids(_db, _excluded_locations)
		if pool.size() < LocationPool.required_count(_db):
			return
		_db.scenario["location_pool"] = pool
		_launching = true
		_play.disabled = true
		_training.disabled = true
		_locations_button.disabled = true
		_db.scenario.villain = _villain
		var chosen := _selected.duplicate()
		# Give the loading label an actual frame to render before board setup.
		_play.text = "LÄDT …"
		await get_tree().process_frame
		await get_tree().process_frame
		_start.call(chosen)


func _open_hero_index() -> void:
	if _gallery or _launching:
		return
	_gallery_index = true
	_return_focus = get_viewport().gui_get_focus_owner()
	get_child(0).hide()
	var overlay := Backdrop.new()
	_gallery = overlay
	add_child(overlay)
	overlay.setup(true)
	overlay.theme = TableStyle.theme()
	var canvas := SelectionLayout.make_canvas(overlay)
	var back := SelectionLayout.make_button(canvas,"‹",Rect2(53,38,64,59),"blue",34)
	back.pressed.connect(_close_gallery)
	SelectionLayout.make_label(canvas,"HELDENGALERIE",40,Rect2(140,25,850,74),TableStyle.NAVY)
	var search := SelectionLayout.make_search_box(canvas,"Held suchen …",Rect2(1110,42,390,44))
	SelectionLayout.draw_rule(canvas,117)
	var scroll := ScrollContainer.new()
	SelectionLayout.style_scroll(scroll)
	SelectionLayout.place(canvas,scroll,Rect2(74,140,1452,690))
	var grid := GridContainer.new()
	grid.columns = 10
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",12)
	scroll.add_child(grid)
	for id in _catalog.sorted_ids(_db.heroes,"hero","","","",false,0):
		var tile := Portrait.new()
		tile.setup(str(id),str(_db.heroes[id].name),Vector2(132,180),false)
		if _portraits_reported:
			tile.portrait = _previews.texture("actor", str(id))
		grid.add_child(tile)
		tile.pressed.connect(_open_index_profile.bind(str(id)))
		_gallery_index_tiles[id] = tile
	search.text_changed.connect(func(query: String):
		for id in _gallery_index_tiles:
			_gallery_index_tiles[id].visible = str(_db.heroes[id].name).to_lower().contains(query.strip_edges().to_lower()))
	back.grab_focus()


func _open_index_profile(id: String) -> void:
	_close_gallery()
	_gallery_from_index = true
	_open_gallery(id)


func _open_gallery(id: String) -> void:
	if _gallery or _launching:
		return
	_return_focus = get_viewport().gui_get_focus_owner()
	get_child(0).hide()
	var overlay := Backdrop.new()
	_gallery = overlay
	add_child(overlay)
	overlay.setup(true)
	overlay.theme = TableStyle.theme()
	var canvas := SelectionLayout.make_canvas(overlay)
	var back := SelectionLayout.make_button(canvas,"‹",Rect2(53,38,64,59),"blue",34)
	back.pressed.connect(_close_gallery)
	back.grab_focus()
	SelectionLayout.place(canvas,Brand.new(),Rect2(140,25,118,78))
	var hero := _db.heroes.has(id)
	var actor: Dictionary = _db.heroes[id] if hero else _db.villains[id]
	SelectionLayout.make_label(canvas,str(actor.name).to_upper(),40,Rect2(284,25,515,74),TableStyle.NAVY)
	SelectionLayout.draw_rule(canvas,117)
	_page = Control.new()
	SelectionLayout.place(canvas,_page,Rect2(74,137,1452,702))
	var tabs := ["PROFIL","KARTEN","AUSRÜSTUNG"] if hero else ["MASTERPLAN","GEFAHREN","DASHBOARD"]
	if not hero and actor.has("dashboard_back"):
		tabs.append("AUFBAU")
	var step := 183 if tabs.size() == 4 else 244
	var group := ButtonGroup.new()
	for i in tabs.size():
		var tab := SelectionLayout.make_button(canvas,tabs[i],Rect2(807+step*i,37,step-9,60))
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = i == 0
		tab.pressed.connect(_show_page.bind(actor,i,hero))
	_show_page(actor,0,hero)


func _show_page(actor: Dictionary, tab: int, hero: bool) -> void:
	GalleryPages.show_page(_page, _gallery_pending, _wiki_profiles, _count, _load_gallery_texture, actor, tab, hero)


func _load_gallery_texture(path: String) -> Texture2D:
	return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null


func _pump_gallery() -> void:
	if not _gallery or _gallery_pending.is_empty():
		return
	# At most one full card per frame; switching tabs cancels unneeded work.
	var job: Dictionary = _gallery_pending.pop_front()
	var view: TextureRect = job.view
	var loader: Callable = job.loader
	if is_instance_valid(view):
		view.texture = loader.call()


func _close_gallery() -> void:
	var return_to_index := _gallery_from_index and not _gallery_index
	_gallery_from_index = false
	_gallery_index = false
	_gallery_index_tiles.clear()
	_gallery_pending.clear()
	_gallery.hide()
	_gallery.queue_free()
	_gallery = null
	_page = null
	get_child(0).show()
	if is_instance_valid(_return_focus):
		_return_focus.grab_focus()
	if return_to_index:
		_open_hero_index()


func _input(event: InputEvent) -> void:
	if _gallery and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close_gallery()


func _manage_heroes() -> void:
	if _launching or _gallery:
		return
	var dialog := AcceptDialog.new()
	dialog.title = "HELDEN VERWALTEN"
	SelectionLayout.style_dialog(dialog)
	dialog.ok_button_text = "Fertig"
	add_child(dialog)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(540,0)
	dialog.add_child(column)
	var hint := Label.new()
	hint.text = "Ausgeblendete Helden erscheinen nicht im Raster oder Zufallspool."
	column.add_child(hint)
	var search := LineEdit.new()
	search.placeholder_text = "Held suchen …"
	column.add_child(search)
	var all := Button.new()
	all.text = "Alle einblenden"
	SelectionLayout.style_button(all,"ice",16)
	column.add_child(all)
	var scroll := ScrollContainer.new()
	SelectionLayout.style_scroll(scroll)
	scroll.custom_minimum_size = Vector2(0,380)
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var checks: Array[CheckButton] = []
	for id in _catalog.sorted_ids(_db.heroes,"hero","","","",false,0):
		var check := CheckButton.new()
		SelectionLayout.style_check(check)
		check.text = str(_db.heroes[id].name)
		check.button_pressed = not _hidden_heroes.has(id)
		list.add_child(check)
		checks.append(check)
		check.toggled.connect(_set_hero_visible.bind(str(id)))
	all.pressed.connect(func():
		_hidden_heroes.clear()
		for check in checks:
			check.set_pressed_no_signal(true)
		_save_hero_visibility()
		_apply_hero_filters())
	search.text_changed.connect(func(query: String):
		for check in checks:
			check.visible = check.text.to_lower().contains(query.to_lower()))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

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
