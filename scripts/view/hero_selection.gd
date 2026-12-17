extends HeroRoster
## Auswahlreihenfolge = Zugreihenfolge. Alle Profile zeigen das echte Deck.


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
	_heading = SelectionLayout.make_label(canvas,"1 / 2 · HELDEN",34,Rect2(258,18,232,80))
	var tv := SelectionLayout.make_button(canvas,"TV-MODUS",Rect2(491,31,175,57),"ruby",21)
	tv.name = "TvMode"
	tv.tooltip_text = "Ein Handy im selben WLAN per QR-Code verbinden"
	tv.pressed.connect(func() -> void:
		if not _gallery and not _launching:
			tv_requested.emit())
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
	var six := SelectionLayout.make_button(_foe_page, "SINISTER SIX", Rect2(1110,31,296,57),"ruby",23)
	six.name = "SinisterSix"
	six.tooltip_text = "Alle sechs Gegner gleichzeitig · 16 Masterpläne und sechs Schwachstellen"
	six.pressed.connect(func():
		if not _gallery and not _launching:
			_villain = "sinister_six"
			_refresh())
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
