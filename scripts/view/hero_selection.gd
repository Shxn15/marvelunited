extends CanvasLayer
## Auswahlreihenfolge = Zugreihenfolge. Alle Profile zeigen das echte Deck.

const Backdrop := preload("res://scripts/view/selection_backdrop.gd")
const Portrait := preload("res://scripts/view/portrait_button.gd")
const Brand := preload("res://scripts/view/brand.gd")
const LocationPool := preload("res://scripts/core/location_pool.gd")
var _db: ContentDB
var _start: Callable
var _count := 2
var _selected: Array = []
var _villain := "ultron"
var _tiles: Dictionary = {}
var _foes: Dictionary = {}
var _status: Label
var _play: Button
var _random: Portrait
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

const HERO_TILE := Vector2(105,145)
const HERO_STEP := 111.0
const HERO_ROW_STEP := 152.0
const HERO_ROWS := 2
const HERO_PADDING := 10.0
const HERO_BUFFER := 1
var _hero_ids: Array = []
var _hero_scroll: ScrollContainer
var _hero_content: Control
var _hero_first := -1
var _hero_last := -1
const PREVIEW_CONCURRENCY := 6
var _preview_queue: Array[Dictionary] = []
var _preview_pending: Dictionary = {}
var _preview_textures: Dictionary = {}
var _preview_remaining := {"actor": 0, "location": 0}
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
const FOE_STEP := 184.0
const FOE_TILE := Vector2(162,248)


func setup(db: ContentDB, start: Callable) -> void:
	_session = ReleaseSessionService.lookup(self)
	_menu_started_ms = Time.get_ticks_msec()
	_db = db
	var profile_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/hero_profiles.json"))
	if profile_data is Dictionary:
		_wiki_profiles = profile_data
	_excluded_locations = LocationPool.load_excluded(db)
	_catalog.load_favorites()
	var visibility := ConfigFile.new()
	if visibility.load(hero_visibility_path) == OK:
		var saved_visibility = visibility.get_value("heroes", "hidden", [])
		if saved_visibility is Array:
			_hidden_heroes = saved_visibility
	_start = start
	layer = 50
	var background := Backdrop.new()
	add_child(background)
	background.setup()
	background.theme = TableStyle.theme()
	var canvas := _canvas(background)
	_place(canvas, Brand.new(), Rect2(76,20,131,84))
	_line(canvas,Rect2(231,31,2,63))
	_text(canvas,"CHARAKTERAUSWAHL",49,Rect2(258,18,722,80))
	_text(canvas,"TEAMGRÖSSE",21,Rect2(1096,33,160,50),TableStyle.PAPER,TableStyle.name_font)
	var group := ButtonGroup.new()
	for n in [2,3,4]:
		var button := _button(canvas,str(n),Rect2(1241+98*(n-2),31,86,57))
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = n == _count
		button.pressed.connect(_set_count.bind(n))
	_rule(canvas,115)
	_text(canvas,"HELDEN",24,Rect2(77,124,104,40))
	_hero_search = _search_box(canvas,"Helden suchen …",Rect2(183,125,228,35))
	_team_filter = _option(canvas,Rect2(419,125,210,35),"Alle Teams",_categories(true))
	_pack_filter = _option(canvas,Rect2(637,125,190,35),"Alle Sets",_categories(false))
	_sort_filter = _option(canvas,Rect2(835,125,145,35),"A–Z",["Z–A","Favoriten zuerst"])
	_hero_favorites = _button(canvas,"Favoriten",Rect2(988,125,150,35),"ice",16)
	_hero_favorites.toggle_mode = true
	var reset := _button(canvas,"Reset",Rect2(1146,125,92,35),"ice",16)
	reset.pressed.connect(_reset_hero_filters)
	var manage := _button(canvas,"HELDEN VERWALTEN",Rect2(1244,125,155,35),"ice",14)
	manage.pressed.connect(_manage_heroes)
	_status = _text(canvas,"",14,Rect2(1404,124,116,40),Color("#e2f5ff"),TableStyle.body_font)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hero_ids = _catalog.sorted_ids(db.heroes,"hero","","","",false,0).filter(func(id): return not _hidden_heroes.has(id))
	_hero_scroll = ScrollContainer.new()
	_hero_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(canvas,_hero_scroll,Rect2(62,166,1257,337))
	_random = Portrait.new()
	_random.setup("", "ZUFALL", Vector2(190,293), false)
	_random.random_tile = true
	_place(canvas,_random,Rect2(1330,181,190,293))
	_random.pressed.connect(_choose_random)
	_hero_content = Control.new()
	_hero_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_content.custom_minimum_size = Vector2(maxf(0.0, ceili(float(_hero_ids.size()) / HERO_ROWS) * HERO_STEP - 6.0) + HERO_PADDING * 2.0, 315.0)
	_hero_scroll.add_child(_hero_content)
	_hero_empty = _text(canvas,"Keine passenden Helden",25,Rect2(85,270,1200,55))
	_hero_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_empty.visible = _hero_ids.is_empty()
	_rule(canvas,506)
	_text(canvas,"SCHURKE",24,Rect2(77,514,130,42))
	_foe_search = _search_box(canvas,"Schurken suchen …",Rect2(210,518,245,35))
	_foe_favorites = _button(canvas,"Favoriten",Rect2(463,518,164,35),"ice",16)
	_foe_favorites.toggle_mode = true
	_foe_status = _text(canvas,"",17,Rect2(649,514,310,42),Color("#e2f5ff"),TableStyle.body_font)
	_locations_button = _button(canvas,"ORTE",Rect2(1320,518,200,35),"ice",16)
	_locations_button.tooltip_text = "Orte für den zufälligen Spielaufbau ein- und ausschalten"
	_locations_button.pressed.connect(_open_location_pool)
	_foe_ids = _catalog.sorted_ids(db.villains,"villain","","","",false,0)
	if _foe_ids.has("ultron"):
		_foe_ids.erase("ultron")
		_foe_ids.push_front("ultron")
	_foe_scroll = ScrollContainer.new()
	_foe_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_foe_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_place(canvas,_foe_scroll,Rect2(77,567,550,258))
	_foe_content = Control.new()
	_foe_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foe_content.custom_minimum_size = Vector2(maxf(0.0, _foe_ids.size()*FOE_STEP-22.0),248.0)
	_foe_scroll.add_child(_foe_content)
	_foe_empty = _text(canvas,"Keine passenden Schurken",19,Rect2(80,650,540,50))
	_foe_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_foe_empty.hide()

	var gallery_button := _button(canvas,"GALERIE",Rect2(970,518,160,35),"ice",16)
	gallery_button.pressed.connect(_open_hero_index)
	var stats_button := _button(canvas,"STATISTIKEN",Rect2(1140,518,170,35),"ice",16)
	stats_button.pressed.connect(func(): MatchHistory.show_dialog(self,_db))
	var info := Panel.new()
	info.add_theme_stylebox_override("panel",TableStyle.skin("ice"))
	_place(canvas,info,Rect2(649,567,871,224))
	_foe_name = _text(info,"",34,Rect2(32,12,484,50),TableStyle.NAVY)
	_foe_health = _text(info,"",22,Rect2(551,16,282,45),Color("#a81334"),TableStyle.name_font)
	_foe_health.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_line(info,Rect2(34,66,796,2),Color("#5382a64d"))
	_foe_info = _text(info,"",19,Rect2(35,71,798,58),TableStyle.NAVY,TableStyle.body_font)
	_foe_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(info,TableStyle.icon(preload("res://assets/textures/tokens/bam.svg"),72),Rect2(31,128,74,72))
	_foe_bam = _text(info,"",18,Rect2(116,131,708,64),TableStyle.NAVY,TableStyle.body_font)
	_foe_bam.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text(canvas,"TEAM / ZUGFOLGE   •   Rechtsklick: Karten   •   Stern: Favorit",14,Rect2(79,827,630,21),Color.WHITE,TableStyle.body_font)
	_selected_strip = HBoxContainer.new()
	_selected_strip.add_theme_constant_override("separation",4)
	_place(canvas,_selected_strip,Rect2(79,851,630,31))
	_play = _button(canvas,"SPIELEN    »",Rect2(1176,805,344,77),"ruby",31)
	_play.pressed.connect(_launch)
	_training = _button(canvas,"TRAININGSRAUM",Rect2(720,812,215,62),"ice",23)
	_training.pressed.connect(_launch_training)
	var resume := _button(canvas,"FORTSETZEN",Rect2(945,812,211,62),"ice",23)
	resume.disabled = _session == null or not _session.has_save()
	resume.pressed.connect(func():
		if not _gallery and not _launching and _session != null:
			_launching = true
			_session.resume_requested = true
			_start.call([]))
	_villain = str(db.scenario.villain)
	if _session != null and not _session.resume_error.is_empty():
		var dialog := AcceptDialog.new()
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


func _search_box(parent: Control, hint: String, rect: Rect2) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = hint
	field.clear_button_enabled = true
	field.add_theme_font_override("font",TableStyle.body_font)
	field.add_theme_font_size_override("font_size",16)
	var bg := TableStyle.panel(Color("#102b50"),8,5)
	bg.set_border_width_all(1)
	bg.border_color = TableStyle.LILAC
	field.add_theme_stylebox_override("normal",bg)
	field.add_theme_color_override("font_color",Color.WHITE)
	field.add_theme_color_override("font_placeholder_color",TableStyle.MUTED)
	_place(parent,field,rect)
	return field


func _option(parent: Control, rect: Rect2, initial: String, items: Array) -> OptionButton:
	var option := OptionButton.new()
	option.add_item(initial)
	for item in items:
		option.add_item(str(item))
	TableStyle.button_skin(option,"ice",16)
	option.fit_to_longest_item = false
	option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(parent,option,rect)
	return option


func _categories(by_team: bool) -> Array:
	var result: Array = []
	for actor in _db.heroes.values():
		var tags: Array = RosterCatalog.teams(actor) if by_team else [RosterCatalog.expansion(actor)]
		for tag in tags:
			if not result.has(tag):
				result.append(tag)
	result.sort()
	return result


func _filter_value(option: OptionButton) -> String:
	return "" if option.selected <= 0 else option.get_item_text(option.selected)


func _clear_tiles(tiles: Dictionary,parent: Control) -> void:
	for id in tiles.keys():
		var tile: Portrait = tiles[id]
		parent.remove_child(tile)
		tile.queue_free()
	tiles.clear()


func _apply_hero_filters() -> void:
	if _launching:
		return
	var ids := _catalog.sorted_ids(_db.heroes,"hero",_hero_search.text,_filter_value(_team_filter),_filter_value(_pack_filter),_hero_favorites.button_pressed,_sort_filter.selected).filter(func(id): return not _hidden_heroes.has(id))
	if ids != _hero_ids:
		_hero_ids = ids
		_clear_tiles(_tiles,_hero_content)
		_hero_first = -1
		_hero_last = -1
		_hero_scroll.scroll_horizontal = 0
		_hero_content.custom_minimum_size.x = maxf(0.0,ceili(float(ids.size())/HERO_ROWS)*HERO_STEP-6.0)+HERO_PADDING*2.0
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
		_foe_scroll.scroll_horizontal = 0
		_foe_content.custom_minimum_size.x = maxf(0.0,ids.size()*FOE_STEP-22.0)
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


## Virtualize the scrolling strip. Its width represents the whole roster, but only
## visible cells and neighbors exist as nodes; compact previews stay cached.
func _refresh_visible_heroes() -> void:
	if _hero_scroll == null or _hero_ids.is_empty():
		return
	var left := float(_hero_scroll.scroll_horizontal)
	var width := _hero_scroll.size.x
	var first := clampi((floori((left - HERO_PADDING) / HERO_STEP) - HERO_BUFFER) * HERO_ROWS, 0, _hero_ids.size() - 1)
	var last := clampi((ceili((left + width - HERO_PADDING) / HERO_STEP) + HERO_BUFFER + 1) * HERO_ROWS - 1, first, _hero_ids.size() - 1)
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
			tile.portrait = _preview_textures.get("actor:" + str(id)) as Texture2D
		tile.chosen = _selected.has(id)
		tile.order = _selected.find(id) + 1
		tile.pressed.connect(_toggle.bind(id))
		tile.inspect.connect(_open_gallery.bind(id))
		tile.favorite_requested.connect(_favorite.bind("hero",id))
		tile.enable_favorite(_catalog.is_favorite("hero",id))
		_hero_content.add_child(tile)
		var index: int = wanted[id]
		tile.position = Vector2(HERO_PADDING + floori(float(index) / HERO_ROWS) * HERO_STEP, HERO_PADDING + (index % HERO_ROWS) * HERO_ROW_STEP)
		_tiles[id] = tile

## Same bounded window for villains. The chosen villain stays selected even
## after its tile leaves the viewport.
func _refresh_visible_foes() -> void:
	if _foe_scroll == null or _foe_ids.is_empty():
		return
	var left := float(_foe_scroll.scroll_horizontal)
	var width := _foe_scroll.size.x
	var first := clampi(floori(left/FOE_STEP)-1,0,_foe_ids.size()-1)
	var last := clampi(ceili((left+width)/FOE_STEP),first,_foe_ids.size()-1)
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
			tile.portrait = _preview_textures.get("actor:" + str(id)) as Texture2D
		tile.chosen = id == _villain
		tile.pressed.connect(_choose_villain.bind(id))
		tile.inspect.connect(_open_gallery.bind(id))
		tile.favorite_requested.connect(_favorite.bind("villain",id))
		tile.enable_favorite(_catalog.is_favorite("villain",id))
		_foe_content.add_child(tile)
		tile.position = Vector2(float(wanted[id])*FOE_STEP,0)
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
			_enqueue_preview("actor", str(id), path, path.begins_with("res://assets/previews/"))
	for id in _db.locations:
		var path := "res://assets/previews/locations/%s.webp" % id
		var compact := ResourceLoader.exists(path)
		if not compact:
			path = str(_db.locations[id].get("texture", ""))
		if not path.is_empty() and ResourceLoader.exists(path):
			_enqueue_preview("location", str(id), path, compact)


func _enqueue_preview(kind: String, id: String, path: String, compact: bool) -> void:
	_preview_queue.append({"kind": kind, "key": kind + ":" + id, "path": path, "compact": compact})
	_preview_remaining[kind] += 1


func _complete_preview(job: Dictionary, texture: Texture2D) -> void:
	if texture != null:
		# In the editor, resize a fallback original and release the full-size reference.
		if not job.compact:
			var image := texture.get_image()
			texture = null
			if image != null and not image.is_empty():
				if not image.is_compressed() or image.decompress() == OK:
					var dimensions := Vector2(image.get_size())
					var factor := minf(1.0, minf(320.0 / dimensions.x, 320.0 / dimensions.y))
					if factor < 1.0:
						image.resize(maxi(1, roundi(dimensions.x * factor)), maxi(1, roundi(dimensions.y * factor)), Image.INTERPOLATE_LANCZOS)
					image.generate_mipmaps()
					texture = ImageTexture.create_from_image(image)
		if texture != null:
			_preview_textures[job.key] = texture
	_preview_remaining[job.kind] -= 1


func _pump_portraits() -> void:
	for path in _preview_pending.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var texture: Texture2D = null
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			texture = ResourceLoader.load_threaded_get(path) as Texture2D
		_complete_preview(_preview_pending[path], texture)
		_preview_pending.erase(path)
	if _launching:
		return
	var budget := PREVIEW_CONCURRENCY
	while not _preview_queue.is_empty() and _preview_pending.size() < PREVIEW_CONCURRENCY and budget > 0:
		var job: Dictionary = _preview_queue.front()
		var path: String = job.path
		if _preview_pending.has(path) or path == _hover_request_path:
			break
		_preview_queue.pop_front()
		budget -= 1
		if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			_preview_pending[path] = job
		else:
			_complete_preview(job, null)
	if not _portraits_reported and _preview_remaining["actor"] == 0:
		_portraits_reported = true
		for id in _tiles:
			_tiles[id].portrait = _preview_textures.get("actor:" + str(id))
			_tiles[id].queue_redraw()
		for id in _foes:
			_foes[id].portrait = _preview_textures.get("actor:" + str(id))
			_foes[id].queue_redraw()
		for id in _gallery_index_tiles:
			_gallery_index_tiles[id].portrait = _preview_textures.get("actor:" + str(id))
			_gallery_index_tiles[id].queue_redraw()
		PerformanceTrace.record("menu_visible_portraits", Time.get_ticks_msec()-_menu_started_ms,
			{"hero_tiles": _tiles.size(), "villain_tiles": _foes.size(), "cached_previews": _preview_textures.size()})
	if not _location_previews_ready and _preview_remaining["location"] == 0:
		_location_previews_ready = true
		_publish_location_previews()
		PerformanceTrace.record("menu_location_previews", Time.get_ticks_msec()-_menu_started_ms,
			{"locations": _db.locations.size(), "cached_previews": _preview_textures.size()})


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
		for path in _preview_pending:
			_session.retire_texture_request(path)
		if not _hover_request_path.is_empty():
			_session.retire_texture_request(_hover_request_path)
	_preview_pending.clear()
	_preview_queue.clear()
	_preview_textures.clear()
	_hover_request_path = ""


func _canvas(parent: Control) -> Control:
	var canvas := Control.new()
	parent.add_child(canvas)
	canvas.set_anchors_preset(Control.PRESET_CENTER)
	canvas.offset_left = -800
	canvas.offset_top = -450
	canvas.offset_right = 800
	canvas.offset_bottom = 450
	return canvas


func _place(parent: Control, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size


func _text(parent: Control, text: String, fs: int, rect: Rect2, tint := Color.WHITE, font: Font = null) -> Label:
	var label := TableStyle.title(text,fs,tint)
	if font:
		label.add_theme_font_override("font",font)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent,label,rect)
	return label


func _button(parent: Control, text: String, rect: Rect2, skin := "ice", fs := 23) -> Button:
	var button := Button.new()
	button.text = text
	TableStyle.button_skin(button,skin,fs)
	_place(parent,button,rect)
	return button


func _line(parent: Control, rect: Rect2, ink := Color("#ceecff55")) -> void:
	var line := ColorRect.new()
	line.color = ink
	_place(parent,line,rect)


func _rule(canvas: Control, y: int) -> void:
	_line(canvas,Rect2(77,y,1444,2))
	_line(canvas,Rect2(77,y-1,70,4),TableStyle.LILAC)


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
	if _launching:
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
	_foe_status.text = "%d / %d Schurken  •  Gewählt: %s" % [_foe_ids.size(),_db.villains.size(),_db.villains[_villain].name]
	for child in _selected_strip.get_children():
		_selected_strip.remove_child(child)
		child.queue_free()
	for i in _selected.size():
		var id: String = _selected[i]
		var chip := Button.new()
		chip.text = "%d. %s ×" % [i+1,_db.heroes[id].name]
		chip.tooltip_text = "Aus Team entfernen"
		TableStyle.button_skin(chip,"ice",13)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		chip.pressed.connect(_toggle.bind(id))
		_selected_strip.add_child(chip)
	var v: Dictionary = _db.villains[_villain]
	_foe_name.text = str(v.name).to_upper()
	_foe_info.text = v.description
	_foe_bam.text = v.bam.text
	_foe_health.text = "%d LP  /  %d HELDEN" % [v.health[str(_count)],_count]
	_random.disabled = _selected.size() >= _count or _hero_ids.all(func(id): return _selected.has(id))
	_random.tooltip_text = "Zufälliger Held aus den aktuellen Suchergebnissen"
	var pool_ready := LocationPool.enabled_ids(_db, _excluded_locations).size() >= LocationPool.required_count(_db)
	_play.disabled = _selected.size() != _count or not pool_ready
	_training.disabled = _play.disabled
	_refresh_location_pool()
	_play.tooltip_text = "Zu wenige spielbare Orte." if not pool_ready else ("Wähle %d Helden." % _count if _play.disabled else "Partie gegen " + v.name)


## Location settings are independent of hero filters and apply only to new games.
func _open_location_pool() -> void:
	if _gallery or _launching or is_instance_valid(_location_dialog):
		return
	_location_dialog = AcceptDialog.new()
	_location_dialog.title = "ORTE · ZUFALLSPOOL"
	_location_dialog.ok_button_text = "Fertig"
	_location_dialog.theme = TableStyle.theme()
	add_child(_location_dialog)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(1180, 610)
	column.add_theme_constant_override("separation", 10)
	_location_dialog.add_child(column)
	var info := Label.new()
	info.text = "Nur aktivierte Orte können zufällig gezogen werden. Mindestens %d Orte müssen aktiv bleiben." % LocationPool.required_count(_db)
	column.add_child(info)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	column.add_child(bar)
	_location_search = LineEdit.new()
	_location_search.placeholder_text = "Ort suchen …"
	_location_search.clear_button_enabled = true
	_location_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_location_search)
	_location_expansion = OptionButton.new()
	_location_expansion.add_item("Alle Sets")
	var expansions: Array = []
	for entry in _db.locations.values():
		var expansion := str(entry.get("expansion", "Grundspiel"))
		if not expansions.has(expansion):
			expansions.append(expansion)
	expansions.sort()
	for expansion in expansions:
		_location_expansion.add_item(str(expansion))
	bar.add_child(_location_expansion)
	_location_state_filter = OptionButton.new()
	for label in ["Alle Orte", "Aktiv", "Inaktiv"]:
		_location_state_filter.add_item(label)
	bar.add_child(_location_state_filter)
	_location_count_label = Label.new()
	bar.add_child(_location_count_label)
	var all_button := Button.new()
	all_button.text = "Alle aktivieren"
	TableStyle.button_skin(all_button, "ice", 16)
	bar.add_child(all_button)
	all_button.pressed.connect(func():
		_excluded_locations.clear()
		_save_location_pool()
		_refresh_location_pool())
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
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	_location_empty = Label.new()
	_location_empty.text = "Keine passenden Orte"
	left.add_child(_location_empty)
	var detail := VBoxContainer.new()
	detail.custom_minimum_size.x = 420
	detail.add_theme_constant_override("separation", 8)
	body.add_child(detail)
	_location_preview_title = Label.new()
	_location_preview_title.add_theme_font_size_override("font_size", 24)
	_location_preview_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(_location_preview_title)
	_location_preview = TextureRect.new()
	_location_preview.custom_minimum_size = Vector2(420, 350)
	_location_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_location_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_location_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(_location_preview)
	_location_preview_text = Label.new()
	_location_preview_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(_location_preview_text)
	var ids := _db.locations.keys()
	ids.sort_custom(func(a, b): return str(_db.locations[a].get("name", a)).nocasecmp_to(str(_db.locations[b].get("name", b))) < 0)
	_location_checks.clear()
	for id in ids:
		var entry: Dictionary = _db.locations[id]
		var check := Button.new()
		check.toggle_mode = true
		check.custom_minimum_size = Vector2(174, 162)
		check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		check.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		TableStyle.button_skin(check, "ice", 16)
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
		check.toggled.connect(_set_location_enabled.bind(str(id)))
		check.mouse_entered.connect(_show_location_hover.bind(str(id)))
		check.mouse_exited.connect(_leave_location_hover.bind(str(id)))
		check.focus_entered.connect(_show_location_hover.bind(str(id)))
		check.focus_exited.connect(_leave_location_hover.bind(str(id)))
		_location_checks[id] = check
		_location_images[id] = image
		_location_statuses[id] = status
	_location_search.text_changed.connect(func(_query): _filter_locations())
	_location_expansion.item_selected.connect(func(_index): _filter_locations())
	_location_state_filter.item_selected.connect(func(_index): _filter_locations())
	_location_dialog.confirmed.connect(_close_location_pool)
	_location_dialog.canceled.connect(_close_location_pool)
	_clear_location_hover()
	if _location_previews_ready:
		_publish_location_previews()
	_refresh_location_pool()
	_location_dialog.popup_centered(Vector2i(1220, 650))


func _publish_location_previews() -> void:
	for id in _location_images:
		_location_images[id].texture = _preview_textures.get("location:" + str(id))


func _filter_locations() -> void:
	if not is_instance_valid(_location_dialog):
		return
	var query := _location_search.text.strip_edges().to_lower()
	var expansion := _location_expansion.get_item_text(_location_expansion.selected)
	var visible_count := 0
	for id in _location_checks:
		var entry: Dictionary = _db.locations[id]
		var pack := str(entry.get("expansion", "Grundspiel"))
		var enabled := not _excluded_locations.has(id)
		var matches := (query.is_empty() or str(entry.get("name", id)).to_lower().contains(query) or pack.to_lower().contains(query))
		matches = matches and (_location_expansion.selected == 0 or expansion == pack)
		matches = matches and (_location_state_filter.selected == 0 or (_location_state_filter.selected == 1 and enabled) or (_location_state_filter.selected == 2 and not enabled))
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
	if _preview_pending.has(path):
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
		_locations_button.text = "ORTE  %d/%d" % [count, _db.locations.size()]
	if is_instance_valid(_location_count_label):
		_location_count_label.text = "%d von %d aktiv" % [count, _db.locations.size()]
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
	if not _play.disabled and not _gallery and not _launching:
		_db.scenario["training"] = true
		_launch()


func _launch() -> void:
	if not _play.disabled and not _gallery and not _launching:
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
	var canvas := _canvas(overlay)
	var back := _button(canvas,"‹",Rect2(53,38,64,59),"blue",34)
	back.pressed.connect(_close_gallery)
	_text(canvas,"HELDENGALERIE",40,Rect2(140,25,850,74),TableStyle.NAVY)
	var search := _search_box(canvas,"Held suchen …",Rect2(1110,42,390,44))
	_rule(canvas,117)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(canvas,scroll,Rect2(74,140,1452,690))
	var grid := GridContainer.new()
	grid.columns = 10
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",12)
	scroll.add_child(grid)
	for id in _catalog.sorted_ids(_db.heroes,"hero","","","",false,0):
		var tile := Portrait.new()
		tile.setup(str(id),str(_db.heroes[id].name),Vector2(132,180),false)
		if _portraits_reported:
			tile.portrait = _preview_textures.get("actor:" + str(id)) as Texture2D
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
	var canvas := _canvas(overlay)
	var back := _button(canvas,"‹",Rect2(53,38,64,59),"blue",34)
	back.pressed.connect(_close_gallery)
	back.grab_focus()
	_place(canvas,Brand.new(),Rect2(140,25,118,78))
	var hero := _db.heroes.has(id)
	var actor: Dictionary = _db.heroes[id] if hero else _db.villains[id]
	_text(canvas,str(actor.name).to_upper(),40,Rect2(284,25,515,74),TableStyle.NAVY)
	_rule(canvas,117)
	_page = Control.new()
	_place(canvas,_page,Rect2(74,137,1452,702))
	var tabs := ["PROFIL","KARTEN","AUSRÜSTUNG"] if hero else ["MASTERPLAN","GEFAHREN","DASHBOARD"]
	var group := ButtonGroup.new()
	for i in tabs.size():
		var tab := _button(canvas,tabs[i],Rect2(807+244*i,37,235,60))
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = i == 0
		tab.pressed.connect(_show_page.bind(actor,i,hero))
	_show_page(actor,0,hero)


func _show_page(actor: Dictionary, tab: int, hero: bool) -> void:
	_gallery_pending.clear()
	for child in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	if hero and tab == 0:
		_show_hero_profile(actor)
		return
	if hero and tab == 2:
		return
	if not hero and tab == 2:
		_insert_card(_load_gallery_texture.bind(str(actor.dashboard)),Rect2(46,8,1360,640),actor.description)
	elif not hero and tab == 1:
		for i in actor.threats.size():
			var t: Dictionary = actor.threats[i]
			_insert_card(_load_gallery_texture.bind(str(t.art)),Rect2((i%3)*490,floori(i/3.0)*360,470,335),t.name + "\n" + t.text)
	else:
		var cards: Array = HeroState.from_dict(actor,0).deck.cards if hero else VillainState.from_dict(actor,_count).deck.cards
		for i in cards.size():
			var card = cards[i]
			_insert_card(ActionArt.front.bind(card),Rect2((i%6)*244,floori(i/6.0)*360,228,330),card.describe())


func _show_hero_profile(actor: Dictionary) -> void:
	var portrait := TableStyle.icon(null,0)
	_place(_page,portrait,Rect2(0,20,400,620))
	var id := str(actor.id)
	var portrait_path := TableStyle.selection_portrait_path(id)
	if not portrait_path.is_empty():
		_gallery_pending.append({"view": portrait, "loader": _load_gallery_texture.bind(portrait_path)})
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",TableStyle.skin("ice"))
	_place(_page,panel,Rect2(430,12,1000,670))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(panel,scroll,Rect2(28,22,944,625))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",14)
	scroll.add_child(column)
	var profile: Dictionary = _wiki_profiles.get(id,{})
	for field in ["biography","strategy"]:
		var heading := TableStyle.title("BIOGRAFIE" if field == "biography" else "STRATEGIE",30,TableStyle.NAVY)
		column.add_child(heading)
		var body := Label.new()
		body.text = str(profile.get(field,""))
		body.custom_minimum_size.y = 88
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_override("font",TableStyle.body_font)
		body.add_theme_font_size_override("font_size",23)
		body.add_theme_color_override("font_color",TableStyle.NAVY)
		column.add_child(body)
	var url := str(profile.get("source",""))
	if not url.is_empty():
		var source := LinkButton.new()
		source.text = "Quelle: CMON United Wiki (Fandom) · deutsche Zusammenfassung"
		source.add_theme_color_override("font_color",TableStyle.NAVY)
		source.pressed.connect(func(): OS.shell_open(url))
		column.add_child(source)
		var credit := Label.new()
		credit.text = "Wiki-Beiträge: CC BY-SA, soweit nicht anders angegeben."
		credit.add_theme_color_override("font_color",TableStyle.NAVY)
		column.add_child(credit)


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


func _insert_card(loader: Callable, rect: Rect2, hint: String) -> void:
	var view := TableStyle.icon(null,0)
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.tooltip_text = hint
	_place(_page,view,rect)
	_gallery_pending.append({"view": view, "loader": loader})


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
	dialog.theme = TableStyle.theme()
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
	column.add_child(all)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0,380)
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var checks: Array[CheckButton] = []
	for id in _catalog.sorted_ids(_db.heroes,"hero","","","",false,0):
		var check := CheckButton.new()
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
	var config := ConfigFile.new()
	config.set_value("heroes","hidden",_hidden_heroes)
	if config.save(hero_visibility_path) != OK:
		push_warning("Heldenauswahl konnte nicht gespeichert werden.")
