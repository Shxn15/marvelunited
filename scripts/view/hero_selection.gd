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
	_hero_page = Control.new()
	_foe_page = Control.new()
	for page in [_hero_page, _foe_page]:
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		SelectionLayout.place(canvas, page, Rect2(0,0,1600,900))
	_foe_page.hide()
	_build_hero_page()
	_build_foe_page()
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


func _build_header() -> void:
	Draft.box(_hero_page,Rect2(-2,-4,1604,80),Color("#040e1eea"),Color("#4786ab80"),0)
	SelectionLayout.place(_hero_page,Brand.new(),Rect2(38,5,109,66))
	SelectionLayout.make_line(_hero_page,Rect2(169,16,1,44))
	var number := Draft.label(_hero_page,"01",Rect2(196,22,32,31),18,Draft.INK,Draft.bold,true)
	number.add_theme_stylebox_override("normal",Draft.panel(Draft.GOLD,Draft.GOLD,4))
	Draft.label(_hero_page,"HELDEN",Rect2(240,9,180,31),22)
	Draft.label(_hero_page,"Team zusammenstellen",Rect2(240,39,164,22),13,Draft.PALE,Draft.body)
	SelectionLayout.make_line(_hero_page,Rect2(411,36,55,2),Color("#d4ae51"))
	var second := Draft.label(_hero_page,"02",Rect2(485,22,32,31),18,Draft.PALE,Draft.bold,true)
	second.add_theme_stylebox_override("normal",Draft.panel(Color.TRANSPARENT,Draft.RIM,4))
	Draft.label(_hero_page,"SCHURKE",Rect2(529,9,130,31),22,Draft.PALE)
	Draft.label(_hero_page,"Gegner & Orte",Rect2(529,39,140,22),13,Draft.PALE,Draft.body)
	var resume := Draft.button(_hero_page,"FORTSETZEN",Rect2(713,14,144,49),18)
	resume.disabled = _session == null or not _session.has_save()
	resume.tooltip_text = "Kein Spielstand vorhanden" if resume.disabled else "Letzte Partie fortsetzen"
	resume.pressed.connect(func() -> void:
		if not _gallery and not _launching and _session != null:
			_launching = true
			_session.resume_requested = true
			_start.call([]))
	var tv := Draft.button(_hero_page,"TV-MODUS",Rect2(866,14,115,49),18)
	tv.name = "TvMode"
	_wire_tv(tv)
	var campaign := Draft.button(_hero_page,"INFINITY GAUNTLET",Rect2(987,14,182,49),17,"flat")
	campaign.pressed.connect(_open_gauntlet)
	Draft.button(_hero_page,"GALERIE",Rect2(1175,14,98,49),17,"flat").pressed.connect(_open_hero_index)
	var stats := Draft.button(_hero_page,"STATISTIKEN",Rect2(1279,14,135,49),17,"flat")
	stats.pressed.connect(func() -> void: MatchHistory.show_dialog(self,_db))
	Draft.button(_hero_page,"OPTIONEN",Rect2(1420,14,139,49),17).pressed.connect(_open_settings)


func _wire_tv(tv: Button) -> void:
	tv.tooltip_text = "Ein Handy im selben WLAN per QR-Code verbinden"
	tv.pressed.connect(func() -> void:
		if not _gallery and not _launching:
			tv_requested.emit())


func _open_settings() -> void:
	if not _gallery and not _launching:
		preload("res://scripts/view/game_options.gd").show_settings(self)


func _fit_sky(skyline: TextureRect) -> void:
	skyline.size = get_viewport().get_visible_rect().size
	skyline.position = (_hero_page.size - skyline.size) * 0.5


func _build_hero_page() -> void:
	var skyline := TextureRect.new()
	skyline.texture = preload("res://assets/gui/selection/skyline.webp")
	skyline.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skyline.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	skyline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skyline.modulate = Color("#d0dff4")
	_hero_page.add_child(skyline)
	# Keep the art edge-to-edge on ultrawide displays. A method connection
	# disconnects when the menu is freed (also when starting a match).
	get_viewport().size_changed.connect(_fit_sky.bind(skyline))
	_fit_sky(skyline)
	_build_header()
	Draft.label(_hero_page,"DEIN TEAM",Rect2(40,89,202,42),34,Draft.WHITE,Draft.title)
	_team_total = Draft.label(_hero_page,"",Rect2(238,94,90,35),23,Draft.GOLD)
	_team_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Draft.label(_hero_page,"Reihenfolge der Spielzüge",Rect2(41,129,285,22),14,Draft.PALE,Draft.body)
	Draft.label(_hero_page,"TEAMGRÖSSE",Rect2(41,163,105,43),16,Draft.PALE)
	var group := ButtonGroup.new()
	for n in [2,3,4]:
		var button := Draft.button(_hero_page,str(n),Rect2(146+63*(n-2),162,56,46),23)
		button.toggle_mode = true
		button.button_group = group
		_sizes[n] = button
		button.button_pressed = n == _count
		button.pressed.connect(_set_count.bind(n))
	for i in 4:
		var slot := TeamSlot.new()
		SelectionLayout.place(_hero_page,slot,Rect2(40,222+i*110,288,100))
		slot.setup(i+1)
		slot.preview_requested.connect(_preview_hero)
		slot.toggle_requested.connect(_toggle)
		_slots.append(slot)
	_random = Draft.button(_hero_page,"      ZUFÄLLIGER HELD",Rect2(40,669,288,51),19)
	_random.draw.connect(func() -> void:
		var color := Draft.PALE if _random.disabled else Draft.INK if _random.is_pressed() else Draft.WHITE
		_random.draw_style_box(Draft.panel(Color.TRANSPARENT,color,4),Rect2(62,14,20,20))
		for j in 3:
			_random.draw_circle(Vector2(67+j*5,19+j*5),1.6,color))
	_random.pressed.connect(_choose_random)
	_profile = Profile.new()
	SelectionLayout.place(_hero_page,_profile,Rect2(356,92,708,704))
	_profile.build()
	_profile.action.pressed.connect(func() -> void: _toggle(_shown_id))
	_profile.cards.pressed.connect(func() -> void: _open_gallery(_shown_id,1))
	_profile.favorite.pressed.connect(func() -> void: _favorite("hero",_shown_id))
	_no_profile = Draft.label(_hero_page,"KEIN HELD IM FILTER",Rect2(356,322,708,66),42,Draft.WHITE,Draft.title,true)
	_build_footer()
	_build_roster()


func _build_footer() -> void:
	Draft.box(_hero_page,Rect2(-2,811,1604,90),Color("#040e1ef2"),Color("#6092b788"),0)
	var x := 40
	for item: Array in [["KLICK","Wählen",54,77],["RECHTSKLICK","Karten",100,73],["F","Favorit",32,81],["LEERTASTE","Zufall",88,73]]:
		var cap := Draft.label(_hero_page,item[0],Rect2(x,840,item[2],31),14,Draft.WHITE,Draft.bold,true)
		cap.add_theme_stylebox_override("normal",Draft.panel(Color("#142941"),Color("#769aba"),5))
		Draft.label(_hero_page,item[1],Rect2(x+item[2]+9,838,item[3],34),14,Draft.PALE,Draft.body)
		x += item[2]+item[3]+16
	_team_status = Draft.label(_hero_page,"",Rect2(751,823,445,36),26,Draft.WHITE,Draft.title)
	_team_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_team_hint = Draft.label(_hero_page,"",Rect2(721,860,475,25),14,Draft.PALE,Draft.body)
	_team_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_team_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_next = SelectionLayout.make_button(_hero_page,"",Rect2(1216,820,348,73),"ruby",31)
	_next.tooltip_text = "Zur Schurkenauswahl"
	_next.pressed.connect(_show_foe_page)
	Draft.label(_next,"WEITER",Rect2(32,3,247,40),31,Draft.WHITE,Draft.title)
	_next_hint = Draft.label(_next,"",Rect2(33,38,245,21),15)
	_next.draw.connect(func() -> void:
		_next.draw_polyline(PackedVector2Array([Vector2(291,24),Vector2(302,34),Vector2(291,44)]),Draft.WHITE,4,true))


func _build_roster() -> void:
	var rail := Draft.box(_hero_page,Rect2(1092,92,468,704),Color("#040f20e8"),Color("#3c6789"),22)
	Draft.label(rail,"HELDEN",Rect2(17,12,100,42),30,Draft.WHITE,Draft.title)
	_status = Draft.label(rail,"",Rect2(116,17,75,31),17,Draft.PALE,Draft.bold,true)
	_status.add_theme_stylebox_override("normal",Draft.panel(Color("#193b59"),Color.TRANSPARENT,5))
	_hero_search = SelectionLayout.make_search_box(rail,"Name suchen …",Rect2(200,13,170,42))
	_hero_search.add_theme_font_override("font",Draft.body)
	_hero_search.add_theme_font_size_override("font_size",14)
	var field := Draft.panel(Color("#061528"),Draft.RIM,8)
	field.set_content_margin_all(9)
	field.content_margin_left = 33
	_hero_search.draw.connect(func() -> void:
		_hero_search.draw_arc(Vector2(15,18),6,0,TAU,20,Draft.PALE,1.8,true)
		_hero_search.draw_line(Vector2(19,22),Vector2(25,28),Draft.PALE,2.0,true))
	_hero_search.add_theme_stylebox_override("normal",field)
	_hero_search.add_theme_stylebox_override("focus",Draft.panel(Color.TRANSPARENT,Draft.GOLD,8))
	_filter_button = Draft.button(rail,"FILTER",Rect2(377,13,79,44),16)
	_filter_button.toggle_mode = true
	_filter_all = Draft.button(rail,"ALLE",Rect2(14,65,58,38),15)
	_filter_all.toggle_mode = true
	_filter_all.pressed.connect(_reset_hero_filters)
	_hero_favorites = Draft.button(rail,"FAVORITEN",Rect2(78,65,95,38),15)
	_hero_favorites.toggle_mode = true
	_build_filters(rail)
	_hero_ids = _catalog.sorted_ids(_db.heroes,"hero","","","",false,0).filter(func(id): return not _hidden_heroes.has(id))
	if not _hero_ids.is_empty():
		_shown_id = _hero_ids.front()
		for id in _db.scenario.get("heroes",[]):
			if id in _hero_ids:
				_shown_id = id
				break
	_hero_scroll = ScrollContainer.new()
	SelectionLayout.style_scroll(_hero_scroll)
	_hero_scroll.follow_focus = true
	SelectionLayout.place(rail,_hero_scroll,Rect2(8,110,451,574))
	_hero_content = Control.new()
	_hero_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_content.custom_minimum_size = _grid_size(_hero_ids.size())
	_hero_scroll.add_child(_hero_content)
	_hero_empty = Draft.label(rail,"Keine passenden Helden",Rect2(20,303,430,45),22,Draft.PALE,Draft.body,true)
	_hero_empty.visible = _hero_ids.is_empty()
	rail.move_child(_filter_panel,-1)


func _build_filters(rail: Control) -> void:
	_filter_panel = Draft.box(rail,Rect2(65,62,392,326),Color("#081c36"),Draft.RIM,16)
	_filter_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_filter_panel.hide()
	_filter_button.toggled.connect(_filter_panel.set_visible)
	var labels := ["TEAM","SET","SORTIERUNG"]
	for i in labels.size():
		Draft.label(_filter_panel,labels[i],Rect2(20,12+78*i,343,23),16,Draft.PALE)
	_team_filter = SelectionLayout.make_option(_filter_panel,Rect2(18,39,356,42),"Alle Teams",_categories(true))
	_pack_filter = SelectionLayout.make_option(_filter_panel,Rect2(18,117,356,42),"Alle Sets",_categories(false))
	_sort_filter = SelectionLayout.make_option(_filter_panel,Rect2(18,195,356,42),"A–Z",["Z–A","Favoriten zuerst"])
	for option: OptionButton in [_team_filter,_pack_filter,_sort_filter]:
		Draft.style(option,17)
		option.add_theme_constant_override("h_separation",10)
	var reset := Draft.button(_filter_panel,"ZURÜCKSETZEN",Rect2(18,256,144,46),16)
	reset.pressed.connect(_reset_hero_filters)
	var manage := Draft.button(_filter_panel,"HELDEN VERWALTEN",Rect2(169,256,205,46),16)
	manage.pressed.connect(func() -> void:
		_filter_button.button_pressed = false
		_manage_heroes())
	var counts := {}
	for actor in _db.heroes.values():
		for tag in RosterCatalog.teams(actor):
			if tag != "Nicht zugeordnet":
				counts[tag] = int(counts.get(tag,0)) + 1
	var teams := counts.keys()
	teams.sort_custom(func(a: String, b: String) -> bool:
		return counts[a] > counts[b] if counts[a] != counts[b] else a < b)
	for i in mini(3,teams.size()):
		var tag: String = teams[i]
		var short := "GUARDIANS" if tag == "Guardians of the Galaxy" else tag.to_upper()
		var chip := Draft.button(rail,short,Rect2(179+i*94,65,88,38),TableStyle.fit(short,Draft.bold,15,80))
		chip.tooltip_text = tag
		chip.toggle_mode = true
		_team_chips[tag] = chip
		chip.pressed.connect(func() -> void:
			_team_filter.select(_categories(true).find(tag)+1 if chip.button_pressed else 0)
			_apply_hero_filters())


func _build_foe_page() -> void:
	SelectionLayout.place(_foe_page, Brand.new(), Rect2(76,20,131,84))
	SelectionLayout.make_line(_foe_page,Rect2(231,31,2,63))
	SelectionLayout.make_label(_foe_page,"2 / 2 · SCHURKEN",34,Rect2(258,18,232,80))
	var tv := SelectionLayout.make_button(_foe_page,"TV-MODUS",Rect2(491,31,175,57),"ruby",21)
	tv.name = "TvMode"
	_wire_tv(tv)
	var campaign := SelectionLayout.make_button(_foe_page,"INFINITY GAUNTLET",Rect2(676,31,239,57),"blue",20)
	campaign.tooltip_text = "Kampagne · Drei Infinity Battles und das Finale gegen Thanos"
	campaign.pressed.connect(_open_gauntlet)
	var options := SelectionLayout.make_button(_foe_page,"OPTIONEN",Rect2(925,31,155,57),"ice",19)
	options.pressed.connect(_open_settings)
	SelectionLayout.draw_rule(_foe_page,115)
	var six := SelectionLayout.make_button(_foe_page, "SINISTER SIX", Rect2(1110,31,296,57),"ruby",23)
	six.name = "SinisterSix"
	six.tooltip_text = "Alle sechs Gegner gleichzeitig · 16 Masterpläne und sechs Schwachstellen"
	six.pressed.connect(func():
		if not _gallery and not _launching:
			_villain = "sinister_six"
			_refresh())
	SelectionLayout.make_label(_foe_page,"SCHURKE",24,Rect2(77,124,130,40))
	_foe_search = SelectionLayout.make_search_box(_foe_page,"Schurken suchen …",Rect2(210,125,245,35))
	_foe_favorites = SelectionLayout.make_button(_foe_page,"Favoriten",Rect2(463,125,164,35),"ice",16)
	_foe_favorites.toggle_mode = true
	_foe_status = SelectionLayout.make_label(_foe_page,"",17,Rect2(649,124,650,40),Color("#e2f5ff"),TableStyle.body_font)
	_locations_button = SelectionLayout.make_button(_foe_page,"ORTE",Rect2(1320,125,200,35),"ice",16)
	_locations_button.tooltip_text = "Orte für den zufälligen Spielaufbau ein- und ausschalten"
	_locations_button.pressed.connect(_open_location_pool)
	_foe_ids = _catalog.sorted_ids(_db.villains,"villain","","","",false,0)
	if _foe_ids.has("ultron"):
		_foe_ids.erase("ultron")
		_foe_ids.push_front("ultron")
	_foe_scroll = ScrollContainer.new()
	SelectionLayout.style_scroll(_foe_scroll)
	_foe_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	SelectionLayout.place(_foe_page,_foe_scroll,Rect2(62,166,1458,470))
	_foe_content = Control.new()
	_foe_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foe_content.custom_minimum_size = _grid_size(_foe_ids.size(),true)
	_foe_scroll.add_child(_foe_content)
	_foe_empty = SelectionLayout.make_label(_foe_page,"Keine passenden Schurken",19,Rect2(85,365,1400,50))
	_foe_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_foe_empty.hide()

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
	_back = SelectionLayout.make_button(_foe_page,"«    ZURÜCK",Rect2(79,805,255,77),"ice",25)
	_back.pressed.connect(_show_hero_page)
	_play = SelectionLayout.make_button(_foe_page,"SPIELEN    »",Rect2(1176,805,344,77),"ruby",31)
	_play.pressed.connect(_launch)
	_training = SelectionLayout.make_button(_foe_page,"TRAININGSRAUM",Rect2(720,812,215,62),"ice",23)
	_training.pressed.connect(_launch_training)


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
	_filter_button.button_pressed = false
	_refresh_visible_foes()
	_refresh()
	_back.grab_focus()


func _show_hero_page() -> void:
	if _launching or _gallery:
		return
	_choosing_foe = false
	_foe_page.hide()
	_hero_page.show()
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
		if _profile and not _profile.piece.pending_path.is_empty():
			_session.retire_texture_request(_profile.piece.pending_path)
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
		return
	if _gallery or _launching or _choosing_foe or not is_visible() or get_child_count() > 1:
		return
	if _filter_panel.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_filter_button.button_pressed = false
			_filter_button.grab_focus()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not _filter_panel.get_global_rect().has_point(event.position) and not _filter_button.get_global_rect().has_point(event.position):
				_filter_button.button_pressed = false
		return
	if not (event is InputEventKey and event.pressed) or event.echo or _hero_search.has_focus():
		return
	if event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
		return
	if event.keycode == KEY_F and not _shown_id.is_empty():
		_favorite("hero",_shown_id)
	elif event.keycode == KEY_SPACE and not _random.disabled:
		_choose_random()
	else:
		return
	get_viewport().set_input_as_handled()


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
