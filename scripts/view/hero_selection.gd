extends HeroRoster
## Auswahlreihenfolge = Zugreihenfolge. Alle Profile zeigen das echte Deck.
const Rail := preload("res://scripts/view/draft_rail.gd")
var _skylines: Array[TextureRect] = []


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
	get_viewport().size_changed.connect(_fit_sky)
	_fit_sky()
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


func _build_header(page: Control, foe: bool) -> void:
	var pale := Draft.ROSE if foe else Draft.PALE
	var rim := Draft.RUBY_RIM if foe else Draft.RIM
	var skin := "ruby" if foe else ""
	var plain := "ruby_flat" if foe else "flat"
	var bg := Color("#180710ee") if foe else Color("#040e1eea")
	Draft.box(page,Rect2(-2,-4,1604,80),bg,Color(rim,0.55),0)
	SelectionLayout.place(page,Brand.new(),Rect2(38,5,109,66))
	SelectionLayout.make_line(page,Rect2(169,16,1,44),Color(pale,0.35))
	for i in 2:
		var active := foe == (i == 1)
		var x := 196 if i == 0 else 485
		var number := Draft.label(page,"0%d" % (i+1),Rect2(x,22,32,31),18,Draft.INK if active else pale,Draft.bold,true)
		number.add_theme_stylebox_override("normal",Draft.panel(Draft.GOLD if active else Color.TRANSPARENT,Draft.GOLD if active else rim,4))
		Draft.label(page,"HELDEN" if i == 0 else "SCHURKE",Rect2(x+44,9,180,31),22,Draft.WHITE if active else pale)
		Draft.label(page,"Team zusammenstellen" if i == 0 else "Gegner & Orte",Rect2(x+44,39,164,22),13,pale,Draft.body)
	SelectionLayout.make_line(page,Rect2(411,36,55,2),Color("#d4ae51"))
	if foe:
		_six = Draft.button(page,"SINISTER SIX",Rect2(713,14,144,49),18,skin)
		_six.name = "SinisterSix"
		_six.toggle_mode = true
		_six.tooltip_text = "Alle sechs Gegner gleichzeitig · 16 Masterpläne und sechs Schwachstellen"
		_six.pressed.connect(_choose_villain.bind("sinister_six"))
	else:
		var resume := Draft.button(page,"FORTSETZEN",Rect2(713,14,144,49),18)
		resume.disabled = _session == null or not _session.has_save()
		resume.tooltip_text = "Kein Spielstand vorhanden" if resume.disabled else "Letzte Partie fortsetzen"
		resume.pressed.connect(func() -> void:
			if not _gallery and not _launching and _session != null:
				_launching = true
				_session.resume_requested = true
				_start.call([]))
	var tv := Draft.button(page,"TV-MODUS",Rect2(866,14,115,49),18,skin)
	tv.name = "TvMode"
	_wire_tv(tv)
	var campaign := Draft.button(page,"INFINITY GAUNTLET",Rect2(987,14,182,49),17,plain)
	campaign.tooltip_text = "Kampagne · Drei Infinity Battles und das Finale gegen Thanos"
	campaign.pressed.connect(_open_gauntlet)
	var gallery := Draft.button(page,"GALERIE",Rect2(1175,14,98,49),17,plain)
	if foe:
		gallery.pressed.connect(func() -> void: _open_gallery(_preview_id))
	else:
		gallery.pressed.connect(_open_hero_index)
	var stats := Draft.button(page,"STATISTIKEN",Rect2(1279,14,135,49),17,plain)
	stats.pressed.connect(_open_stats)
	Draft.button(page,"OPTIONEN",Rect2(1420,14,139,49),17,skin).pressed.connect(_open_settings)


func _open_stats() -> void:
	if _gallery or _launching or has_node("StatsScreen"):
		return
	var screen: Control = preload("res://scripts/view/stats/stats_screen.gd").new()
	add_child(screen)
	screen.setup(_db, MatchHistory.load_history())


func _wire_tv(tv: Button) -> void:
	tv.tooltip_text = "Ein Handy im selben WLAN per QR-Code verbinden"
	tv.pressed.connect(func() -> void:
		if not _gallery and not _launching:
			tv_requested.emit())


func _open_settings() -> void:
	if not _gallery and not _launching:
		preload("res://scripts/view/game_options.gd").show_settings(self)


func _fit_sky() -> void:
	# Both steps fill the viewport, including the margins on ultrawide displays.
	var viewport_size := get_viewport().get_visible_rect().size
	for skyline in _skylines:
		skyline.size = viewport_size
		skyline.position = (_hero_page.size - viewport_size) * 0.5


func _build_sky(page: Control, foe: bool) -> void:
	var skyline := TextureRect.new()
	skyline.texture = preload("res://assets/gui/selection/skyline.webp")
	skyline.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skyline.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	skyline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if foe:
		var red := ShaderMaterial.new()
		red.shader = preload("res://scripts/view/villain_skyline.gdshader")
		skyline.material = red
	else:
		skyline.modulate = Color("#d0dff4")
	page.add_child(skyline)
	_skylines.append(skyline)
	_build_header(page,foe)


func _build_hero_page() -> void:
	_build_sky(_hero_page,false)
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
	_random = _dice_button(_hero_page,false)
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


func _dice_button(page: Control, foe: bool) -> Button:
	var caption := "      ZUFÄLLIGER SCHURKE" if foe else "      ZUFÄLLIGER HELD"
	var button := Draft.button(page,caption,Rect2(40,669,288,51),19,"ruby" if foe else "")
	button.draw.connect(func() -> void:
		var color := Draft.PALE if button.disabled else Draft.INK if button.is_pressed() else Draft.WHITE
		var x := 48 if foe else 62
		button.draw_style_box(Draft.panel(Color.TRANSPARENT,color,4),Rect2(x,14,20,20))
		for j in 3:
			button.draw_circle(Vector2(x+5+j*5,19+j*5),1.6,color))
	return button


func _shortcuts(page: Control, foe: bool) -> void:
	var x := 234 if foe else 40
	var bg := Color("#421420") if foe else Color("#142941")
	var rim := Draft.RUBY_RIM if foe else Color("#769aba")
	for item: Array in [["KLICK","Wählen",54,77],["RECHTSKLICK","Karten",100,73],["F","Favorit",32,81],["LEERTASTE","Zufall",88,73]]:
		var cap := Draft.label(page,item[0],Rect2(x,840,item[2],31),14,Draft.WHITE,Draft.bold,true)
		cap.add_theme_stylebox_override("normal",Draft.panel(bg,rim,5))
		Draft.label(page,item[1],Rect2(x+item[2]+9,838,item[3],34),14,Draft.ROSE if foe else Draft.PALE,Draft.body)
		x += item[2]+item[3]+16


func _build_footer() -> void:
	Draft.box(_hero_page,Rect2(-2,811,1604,90),Color("#040e1ef2"),Color("#6092b788"),0)
	_shortcuts(_hero_page,false)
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
	var rail := Rail.new()
	SelectionLayout.place(_hero_page,rail,Rect2(1092,92,468,704))
	rail.build(false)
	_status = rail.status
	_hero_search = rail.search
	_filter_button = rail.filter_button
	_filter_all = rail.reset
	_hero_favorites = rail.favorites
	_filter_all.pressed.connect(_reset_hero_filters)
	_build_filters(rail)
	_hero_ids = _catalog.sorted_ids(_db.heroes,"hero","","","",false,0).filter(func(id): return not _hidden_heroes.has(id))
	if not _hero_ids.is_empty():
		_shown_id = _hero_ids.front()
		for id in _db.scenario.get("heroes",[]):
			if id in _hero_ids:
				_shown_id = id
				break
	_hero_scroll = rail.scroll
	_hero_content = rail.content
	_hero_content.custom_minimum_size = _grid_size(_hero_ids.size())
	_hero_empty = rail.empty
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
	_build_sky(_foe_page,true)
	Draft.label(_foe_page,"DEIN TEAM",Rect2(40,89,202,42),34,Draft.WHITE,Draft.title)
	Draft.label(_foe_page,"BEREIT",Rect2(237,94,91,35),23,Draft.GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Draft.label(_foe_page,"Reihenfolge der Spielzüge",Rect2(41,129,285,22),14,Draft.ROSE,Draft.body)
	_locations_button = Draft.button(_foe_page,"ORTE",Rect2(40,162,288,46),19,"ruby")
	_locations_button.tooltip_text = "Orte für den zufälligen Spielaufbau ein- und ausschalten"
	_locations_button.pressed.connect(_open_location_pool)
	for i in 4:
		var slot := TeamSlot.new()
		SelectionLayout.place(_foe_page,slot,Rect2(40,222+i*110,288,100))
		slot.review = true
		slot.setup(i+1)
		slot.preview_requested.connect(func(id: String) -> void:
			_show_hero_page()
			_preview_hero(id))
		_review_slots.append(slot)
	_foe_random = _dice_button(_foe_page,true)
	_foe_random.tooltip_text = "Zufälliger Schurke aus den aktuellen Suchergebnissen"
	_foe_random.pressed.connect(_choose_random_foe)
	_training = Draft.button(_foe_page,"TRAININGSRAUM",Rect2(40,731,288,51),19,"ruby")
	_training.pressed.connect(_launch_training)
	_foe_profile = FoeProfile.new()
	SelectionLayout.place(_foe_page,_foe_profile,Rect2(356,92,708,704))
	_foe_profile.build()
	_foe_profile.action.pressed.connect(func() -> void: _choose_villain(_preview_id))
	_foe_profile.cards.pressed.connect(func() -> void: _open_gallery(_preview_id))
	_foe_profile.favorite.pressed.connect(func() -> void: _favorite("villain",_preview_id))
	_build_foe_footer()
	_build_foe_roster()


func _build_foe_footer() -> void:
	Draft.box(_foe_page,Rect2(-2,811,1604,90),Color("#190811f5"),Color("#bd4b5788"),0)
	_back = SelectionLayout.make_button(_foe_page,"‹  HELDEN",Rect2(40,829,171,54),"ice",20)
	_back.pressed.connect(_show_hero_page)
	_shortcuts(_foe_page,true)
	_foe_name = Draft.label(_foe_page,"",Rect2(854,823,342,36),26,Draft.GOLD,Draft.title)
	_foe_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_foe_health = Draft.label(_foe_page,"",Rect2(854,860,342,25),15,Draft.ROSE)
	_foe_health.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_play = SelectionLayout.make_button(_foe_page,"",Rect2(1216,820,348,73),"ruby",31)
	_play.pressed.connect(_launch)
	_play_title = Draft.label(_play,"SPIELEN",Rect2(32,3,247,40),31,Draft.WHITE,Draft.title)
	_play_target = Draft.label(_play,"",Rect2(33,38,245,21),15)
	_play.draw.connect(func() -> void:
		_play.draw_polyline(PackedVector2Array([Vector2(291,24),Vector2(302,34),Vector2(291,44)]),Draft.WHITE,4,true))


func _build_foe_roster() -> void:
	var rail := Rail.new()
	SelectionLayout.place(_foe_page,rail,Rect2(1092,92,468,704))
	rail.build(true)
	_foe_status = rail.status
	_foe_search = rail.search
	_foe_filter = rail.filter_button
	_foe_all = rail.reset
	_foe_favorites = rail.favorites
	_foe_all.pressed.connect(_reset_foe_filters)
	var packs: Array = []
	for actor: Dictionary in _db.villains.values():
		var pack := RosterCatalog.expansion(actor)
		if not actor.get("campaign_only",false) and pack not in packs:
			packs.append(pack)
	packs.sort()
	_foe_panel = rail.build_foe_filters(packs,_foe_chips,_apply_foe_filters)
	_foe_pack = rail.pack_filter
	_foe_sort = rail.sort_filter
	_foe_ids = _filtered_foes()
	_foe_scroll = rail.scroll
	_foe_content = rail.content
	_foe_content.custom_minimum_size = _grid_size(_foe_ids.size())
	_foe_empty = rail.empty
	_foe_empty.visible = _foe_ids.is_empty()
	rail.move_child(_foe_panel,-1)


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
	_preview_id = _villain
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
	_foe_filter.button_pressed = false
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
		for profile in [_profile,_foe_profile]:
			if profile and not profile.piece.pending_path.is_empty():
				_session.retire_texture_request(profile.piece.pending_path)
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
		_play_title.text = "LÄDT …"
		await get_tree().process_frame
		await get_tree().process_frame
		_start.call(chosen)


func _input(event: InputEvent) -> void:
	if _gallery and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close_gallery()
		return
	if _gallery or _launching or not is_visible() or get_child_count() > 1:
		return
	var panel := _foe_panel if _choosing_foe else _filter_panel
	var button := _foe_filter if _choosing_foe else _filter_button
	if panel.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			button.button_pressed = false
			button.grab_focus()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not panel.get_global_rect().has_point(event.position) and not button.get_global_rect().has_point(event.position):
				button.button_pressed = false
		return
	var search := _foe_search if _choosing_foe else _hero_search
	if not (event is InputEventKey and event.pressed) or event.echo or search.has_focus():
		return
	if event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
		return
	if _choosing_foe:
		if event.keycode == KEY_F and _foe_profile.favorite.visible:
			_favorite("villain",_preview_id)
		elif event.keycode == KEY_SPACE and not _foe_random.disabled:
			_choose_random_foe()
		elif event.keycode == KEY_ESCAPE:
			_show_hero_page()
		else:
			return
	elif event.keycode == KEY_F and not _shown_id.is_empty():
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
