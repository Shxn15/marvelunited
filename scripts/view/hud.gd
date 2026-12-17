class_name Hud
extends HudDisplay
## Storyline, Kartenhand und Tableau. Alle Entscheidungen laufen über das Spiel.


signal tv_requested


func listen(p_game: GameController) -> void:
	game = p_game
	banner = TurnBanner.new()
	banner.game = game
	add_child(banner)
	game.turn_started.connect(banner.announce)


func setup() -> void:
	_session = ReleaseSessionService.lookup(self)
	var config := ConfigFile.new()
	if config.load(CAMERA_SETTINGS_PATH) == OK:
		park_enabled = bool(config.get_value("board", "park", false))
		traffic_enabled = bool(config.get_value("board", "traffic", true))
		comic_animations = bool(config.get_value("animation", "comic", true))
		calm_camera = bool(config.get_value("camera", "calm", false))
		rotation_multiplier = clampf(float(config.get_value("camera", "rotation", 1.0)), 0.25, 3.0)
		pan_multiplier = clampf(float(config.get_value("camera", "pan", 1.0)), 0.25, 3.0)
		dynamic_camera = bool(config.get_value("camera", "dynamic", false))
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = TableStyle.theme()
	add_child(_root)
	_build_storyline()
	_build_controls()
	_build_hand()
	villain_deck = DeckTray.new()
	_root.add_child(villain_deck)
	villain_deck.setup(game,true)
	hero_decks = DeckTray.new()
	_root.add_child(hero_decks)
	hero_decks.setup(game,false)
	hero_decks.expansion_changed.connect(_align_end_actions)
	_align_end_actions()
	if game.gauntlet.enabled:
		gauntlet_view = preload("res://scripts/view/gauntlet_hud.gd").new()
		_root.add_child(gauntlet_view)
		gauntlet_view.build(game)
	if game.six:
		six_view = preload("res://scripts/view/six_tracker.gd").new()
		_root.add_child(six_view)
		six_view.build(game,dock)
	_build_right_panel()
	_build_log()
	_build_tooltip()
	_build_threat_preview()
	_build_overlay()
	turn_indicator = TurnIndicator.new()
	_root.add_child(turn_indicator)
	turn_indicator.build()
	discard_stage = DiscardStage.new()
	_root.add_child(discard_stage)
	discard_stage.build(_root)
	flights = FlightLayer.new()
	_root.add_child(flights)
	play_animator = PlayAnimator.new(self)
	move_child(banner,-1)
	_hover_timer = Timer.new()
	_hover_timer.one_shot = true
	_hover_timer.wait_time = 0.48
	_hover_timer.timeout.connect(_show_hover)
	add_child(_hover_timer)
	WipSettings.notifier.changed.connect(_on_wip_changed)


func _build_storyline() -> void:
	_chrome = Control.new()
	_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_chrome)
	_root.resized.connect(_fit_chrome)
	_fit_chrome()
	story_bar = StorylineBar.new()
	_chrome.add_child(story_bar)
	story_bar.build(game)
	story_bar.portrait.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			inspect_requested.emit(game.villain.location if game.villain.in_play else BoardView.DASHBOARD))
	_plot = story_bar.plot
	_summary = story_bar.log_button
	_summary.toggled.connect(_toggle_summary)
	_settings_button = story_bar.settings
	_camera_menu = _settings_button.get_popup()
	HudSkin.menu(_camera_menu)
	_camera_menu.add_radio_check_item("Kamera: Klassisch (orthografisch)", 0)
	_camera_menu.add_radio_check_item("Kamera: Ruhig (25 Grad Perspektive)", 1)
	_camera_menu.set_item_checked(1 if calm_camera else 0, true)
	_camera_menu.add_separator()
	_camera_menu.add_check_item("Karte · Manhattan bei Sonnenuntergang", 50)
	_camera_menu.set_item_checked(_camera_menu.get_item_index(50), park_enabled)
	_camera_menu.add_check_item("Manhattan · Autos fahren", 51)
	_camera_menu.set_item_checked(_camera_menu.get_item_index(51), traffic_enabled)
	_camera_menu.add_separator()
	_camera_menu.add_item("Anzeige & Audio …", 10)
	_camera_menu.add_item("Musikordner öffnen", 11)
	_camera_menu.add_item("Nächster Song", 12)
	_camera_menu.add_separator()
	_camera_menu.add_item("Kameraempfindlichkeit …", 20)
	_camera_menu.add_check_item("Dynamische Kamera (experimentell)", 21)
	_camera_menu.set_item_checked(_camera_menu.get_item_index(21), dynamic_camera)
	_camera_menu.add_item("Eigene Schrift / Sounds · Ordner öffnen", 53)
	_camera_menu.add_check_item("Comic-Animationen (statt klassisch)", 52)
	_camera_menu.set_item_checked(_camera_menu.get_item_index(52), comic_animations)
	_camera_menu.set_item_tooltip(_camera_menu.get_item_index(52), "Zeigt Treffer, Rettungen und Missionsabschlüsse mit Comic-Effekten.")
	WipMenu.add_submenu(_camera_menu, 60)
	_camera_menu.add_separator()
	_camera_menu.add_item("TV-Modus · Handy verbinden …", 33)
	_camera_menu.add_item("Spiel speichern", 30)
	_camera_menu.add_item("Partie neu starten", 31)
	_camera_menu.add_item("Aufgeben / Hauptmenü", 32)
	if game.training_mode():
		_camera_menu.add_separator()
		_camera_menu.add_item("Trainingswerkzeuge …", 40)
		_camera_menu.add_item("Training: Schritt rückgängig", 41)
	_camera_menu.id_pressed.connect(_select_camera_mode)


func _select_camera_mode(id: int) -> void:
	if id == 53:
		DirAccess.make_dir_recursive_absolute("user://custom_assets")
		OS.shell_open(ProjectSettings.globalize_path("user://custom_assets"))
		return
	if id == 52:
		comic_animations = not comic_animations
		_camera_menu.set_item_checked(_camera_menu.get_item_index(52), comic_animations)
		var config := ConfigFile.new()
		config.load(CAMERA_SETTINGS_PATH)
		config.set_value("animation", "comic", comic_animations)
		if config.save(CAMERA_SETTINGS_PATH) != OK:
			push_warning("Animationsstil konnte nicht gespeichert werden.")
		animation_style_changed.emit(comic_animations)
		return
	if id == 51:
		traffic_enabled = not traffic_enabled
		_camera_menu.set_item_checked(_camera_menu.get_item_index(51), traffic_enabled)
		var config := ConfigFile.new()
		config.load(CAMERA_SETTINGS_PATH)
		config.set_value("board", "traffic", traffic_enabled)
		if config.save(CAMERA_SETTINGS_PATH) != OK:
			push_warning("Verkehrseinstellung konnte nicht gespeichert werden.")
		traffic_changed.emit(traffic_enabled)
		return
	if id == 50:
		park_enabled = not park_enabled
		_camera_menu.set_item_checked(_camera_menu.get_item_index(50), park_enabled)
		var settings := ConfigFile.new()
		settings.load(CAMERA_SETTINGS_PATH)
		settings.set_value("board", "park", park_enabled)
		if settings.save(CAMERA_SETTINGS_PATH) != OK:
			push_warning("Kartenauswahl konnte nicht gespeichert werden.")
		park_changed.emit(park_enabled)
		return
	if _session != null:
		_session.sound("click")
	match id:
		40:
			TrainingDialog.open(self)
			return
		41:
			training_undo_requested.emit()
			return
		20:
			_camera_sliders()
			return
		21:
			dynamic_camera = not dynamic_camera
			_camera_menu.set_item_checked(_camera_menu.get_item_index(21), dynamic_camera)
			_save_camera_preferences()
			return
		33:
			tv_requested.emit()
			return
		30:
			save_requested.emit()
			return
		31:
			_confirm_leave("Partie mit demselben Team neu starten?", func(): restart_requested.emit())
			return
		32:
			_confirm_leave("Partie aufgeben und zur Charakterauswahl zurückkehren?", func(): menu_requested.emit())
			return
	if id == 10:
		preload("res://scripts/view/game_options.gd").show_settings(self)
		return
	if id == 11:
		_open_music_folder()
		return
	if id == 12:
		_skip_music()
		return
	if id != 0 and id != 1:
		return
	calm_camera = id == 1
	_camera_menu.set_item_checked(0, not calm_camera)
	_camera_menu.set_item_checked(1, calm_camera)
	var config := ConfigFile.new()
	config.load(CAMERA_SETTINGS_PATH)
	config.set_value("camera", "calm", calm_camera)
	if config.save(CAMERA_SETTINGS_PATH) != OK:
		push_warning("Kameraeinstellung konnte nicht gespeichert werden.")
	camera_mode_changed.emit(calm_camera)


func _skip_music() -> void:
	var music = get_node_or_null("/root/MusicManager")
	if music != null:
		music.skip_track()


func _open_music_folder() -> void:
	var music = get_node_or_null("/root/MusicManager")
	if music == null:
		return
	if music.open_music_folder() != OK:
		var dialog := AcceptDialog.new()
		dialog.title = "Musikordner"
		dialog.dialog_text = "Der Ordner konnte nicht geöffnet werden:\n" + str(music.map_folder())
		_root.add_child(dialog)
		dialog.confirmed.connect(dialog.queue_free)
		dialog.canceled.connect(dialog.queue_free)
		dialog.popup_centered()


func _toggle_summary(on: bool) -> void:
	_log_panel.visible = on


func _confirm_leave(message: String, action: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = message
	add_child(dialog)
	dialog.confirmed.connect(action)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func _save_camera_preferences() -> void:
	var config := ConfigFile.new()
	config.load(CAMERA_SETTINGS_PATH)
	config.set_value("camera", "rotation", rotation_multiplier)
	config.set_value("camera", "pan", pan_multiplier)
	config.set_value("camera", "dynamic", dynamic_camera)
	config.save(CAMERA_SETTINGS_PATH)
	camera_preferences_changed.emit(rotation_multiplier, pan_multiplier, dynamic_camera)


func _add_preference(parent: Control, label: String, value: float, low: float, high: float, callback: Callable) -> void:
	var title := Label.new()
	title.text = "%s: %.2f" % [label, value]
	parent.add_child(title)
	var slider := HSlider.new()
	HudSkin.slider(slider)
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size.x = 340
	parent.add_child(slider)
	slider.value_changed.connect(func(v: float):
		title.text = "%s: %.2f" % [label, v]
		callback.call(v))


func _camera_sliders() -> void:
	var dialog := AcceptDialog.new()
	HudSkin.dialog(dialog)
	dialog.title = "Kameraempfindlichkeit"
	add_child(dialog)
	var box := VBoxContainer.new()
	dialog.add_child(box)
	_add_preference(box, "Maus", rotation_multiplier, 0.25, 3.0, func(v: float):
		rotation_multiplier = v
		_save_camera_preferences())
	_add_preference(box, "WASD", pan_multiplier, 0.25, 3.0, func(v: float):
		pan_multiplier = v
		_save_camera_preferences())
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func _build_controls() -> void:
	dock = ActionDock.new()
	dock.position = Vector2(26,129)
	dock.build(game)
	_chrome.add_child(dock)

	_end_actions = VBoxContainer.new()
	_end_actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_end_actions.offset_right = -28
	_end_actions.offset_left = -213
	_end_actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_end_actions.add_theme_constant_override("separation",9)
	_root.add_child(_end_actions)

	_decision = PanelContainer.new()
	_decision.position = Vector2(22,TOP_H+22)
	_decision.custom_minimum_size = Vector2(292,0)
	var style := HudSkin.panel("panel_dark")
	style.set_content_margin_all(18)
	_decision.add_theme_stylebox_override("panel",style)
	_root.add_child(_decision)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",8)
	_decision.add_child(stack)
	var question := HBoxContainer.new()
	question.add_theme_constant_override("separation",9)
	stack.add_child(question)
	question.add_child(TableStyle.icon(preload("res://assets/textures/tokens/crisis.svg"),36))
	_prompt = TableStyle.title("",20,TableStyle.GOLD)
	_prompt.custom_minimum_size.x = 213
	_prompt.size.x = 213
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.add_child(_prompt)
	var choices := ScrollContainer.new()
	choices.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	choices.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	stack.add_child(choices)
	_actions_box = VBoxContainer.new()
	_actions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_actions_box.add_theme_constant_override("separation",4)
	choices.add_child(_actions_box)
	HudSkin.scrollbar(choices.get_v_scroll_bar())
	_actions_box.minimum_size_changed.connect(func():
		choices.custom_minimum_size.y = minf(465,_actions_box.get_combined_minimum_size().y)
		_decision.reset_size.call_deferred())


func _build_hand() -> void:
	hand_view = HandView.new()
	hand_view.anchor_right = 1
	hand_view.anchor_top = 1
	hand_view.anchor_bottom = 1
	hand_view.offset_right = 0
	hand_view.offset_top = -HAND_H
	_root.add_child(hand_view)
	banner.visibility_changed.connect(func():
		if not banner.visible:
			hand_view.play_pending_draws())
	hand_view.card_hovered.connect(_on_hand_hover)


func _build_right_panel() -> void:
	var right := PanelContainer.new()
	_right = right
	right.hide()
	var bg := TableStyle.skin("navy",20)
	right.add_theme_stylebox_override("panel", bg)
	right.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_left = -RIGHT_W
	right.offset_top = TOP_H
	_root.add_child(right)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation",12)
	right.add_child(outer)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",12)
	outer.add_child(header)
	header.add_child(_portrait(game.villain, 65))
	var name_label := TableStyle.title(game.villain.name.to_upper(),26)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)
	_log_button = Button.new()
	_log_button.text = "PROTOKOLL"
	TableStyle.button_skin(_log_button,"ice",16)
	_log_button.toggle_mode = true
	_log_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_log_button.toggled.connect(func(on): _log_panel.visible = on)
	header.add_child(_log_button)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 10)
	scroll.add_child(rv)
	_hp_label = TableStyle.title("",18,Color("#ff8588"))
	rv.add_child(_hp_label)
	_health = HBoxContainer.new()
	rv.add_child(_health)
	_villain_info = _rich(rv)
	_rule(rv)
	_missions_title = TableStyle.title("",24)
	rv.add_child(_missions_title)
	_missions_box = VBoxContainer.new()
	_missions_box.add_theme_constant_override("separation", 12)
	rv.add_child(_missions_box)
	_rule(rv)
	rv.add_child(TableStyle.title("HELDEN",24))
	_team = VBoxContainer.new()
	_team.add_theme_constant_override("separation", 6)
	rv.add_child(_team)
	_turn_info = _rich(rv)


func _build_log() -> void:
	_log_panel = PanelContainer.new()
	var sb := HudSkin.panel("window_dark")
	sb.set_content_margin_all(19)
	sb.content_margin_top = 9
	_log_panel.add_theme_stylebox_override("panel", sb)
	_log_panel.anchor_left = 1
	_log_panel.anchor_right = 1
	_log_panel.anchor_top = 0
	_log_panel.anchor_bottom = 0.6
	_log_panel.offset_left = -LOG_W - 12
	_log_panel.offset_right = -12
	_log_panel.offset_top = TOP_H + 6
	_log_panel.visible = false
	_root.add_child(_log_panel)
	var v := VBoxContainer.new()
	_log_panel.add_child(v)
	var title := _title("PROTOKOLL")
	title.add_theme_font_override("font",HudSkin.heading)
	title.custom_minimum_size.y = 56
	v.add_child(title)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 14)
	_log.add_theme_font_size_override("bold_font_size", 16)
	v.add_child(_log)
	HudSkin.scrollbar(_log.get_v_scroll_bar())


func _build_tooltip() -> void:
	_tooltip = PanelContainer.new()
	var sb := TableStyle.tooltip_panel()
	_tooltip.add_theme_stylebox_override("panel", sb)
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.visible = false
	_tooltip.custom_minimum_size = Vector2(362, 0)
	_root.add_child(_tooltip)
	_tooltip_text = RichTextLabel.new()
	_tooltip_text.bbcode_enabled = true
	_tooltip_text.fit_content = true
	_tooltip_text.custom_minimum_size = Vector2(330, 0)
	_tooltip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_text.scroll_active = false
	_tooltip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_text.add_theme_font_override("normal_font",TableStyle.body_font)
	_tooltip_text.add_theme_font_override("bold_font",TableStyle.name_font)
	_tooltip_text.add_theme_font_size_override("normal_font_size", 18)
	_tooltip_text.add_theme_font_size_override("bold_font_size", 20)
	_tooltip_text.add_theme_constant_override("line_separation",3)
	_tooltip.add_child(_tooltip_text)


## Flat card art in screen space, independent of the board's camera.
func _build_threat_preview() -> void:
	_threat_preview = PanelContainer.new()
	_threat_preview.add_theme_stylebox_override("panel", TableStyle.tooltip_panel())
	_threat_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_threat_preview)
	_threat_preview.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_threat_preview.offset_left = -355
	_threat_preview.offset_right = -20
	_threat_preview.offset_top = TOP_H + 18
	_threat_preview.offset_bottom = TOP_H + 18
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	_threat_preview.add_child(column)
	_threat_preview_title = TableStyle.title("", 18, TableStyle.GOLD)
	_threat_preview_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_threat_preview_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_threat_preview_title)
	_threat_preview_art = TextureRect.new()
	_threat_preview_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_threat_preview_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_threat_preview_art.custom_minimum_size = Vector2(308, 224)
	_threat_preview_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_threat_preview_art)
	_threat_preview_details = Label.new()
	_threat_preview_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_threat_preview_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_threat_preview_details.add_theme_font_override("font",TableStyle.body_font)
	_threat_preview_details.add_theme_font_size_override("font_size", 18)
	_threat_preview_details.add_theme_constant_override("line_spacing",3)
	column.add_child(_threat_preview_details)
	_threat_preview.hide()


func _build_overlay() -> void:
	_overlay = PanelContainer.new()
	var osb := TableStyle.skin("navy",28)
	_overlay.add_theme_stylebox_override("panel", osb)
	_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_overlay.custom_minimum_size = Vector2(520, 220)
	_overlay.offset_left = -260
	_overlay.offset_right = 260
	_overlay.offset_top = -110
	_overlay.offset_bottom = 110
	_overlay.visible = false
	_root.add_child(_overlay)
	var ov := VBoxContainer.new()
	ov.alignment = BoxContainer.ALIGNMENT_CENTER
	ov.add_theme_constant_override("separation",18)
	_overlay.add_child(ov)
	_overlay_label = Label.new()
	_overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_label.add_theme_font_size_override("font_size", 26)
	ov.add_child(_overlay_label)
	_summary_box = VBoxContainer.new()
	_summary_box.hide()
	ov.add_child(_summary_box)
	var again := Button.new()
	_again = again
	again.text = "NEUES SPIEL   »"
	TableStyle.button_skin(again,"ruby",22)
	again.pressed.connect(func():
		if game.gauntlet.enabled:
			campaign_requested.emit()
		else:
			restart_requested.emit())
	ov.add_child(again)
	var menu := Button.new()
	menu.text = "HAUPTMENÜ"
	TableStyle.button_skin(menu,"ice",20)
	menu.pressed.connect(func(): menu_requested.emit())
	ov.add_child(menu)


func _process(_delta: float) -> void:
	if _tooltip != null and _tooltip.visible:
		var vp := _root.get_viewport_rect().size
		var pos := _root.get_viewport().get_mouse_position() + Vector2(18, 18)
		if pos.x + _tooltip.size.x > vp.x - (291 if six_view else 0):
			pos.x -= _tooltip.size.x + 36
		pos.x = clampf(pos.x,8,maxf(8,vp.x-_tooltip.size.x-8))
		pos.y = clampf(pos.y,8,maxf(8,vp.y-_tooltip.size.y-8))
		_tooltip.position = pos


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Z and event.ctrl_pressed:
		if game != null and WipSettings.enabled(WipSettings.UNDO):
			undo_last()
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_ESCAPE:
		return
	if not is_instance_valid(_settings_button) or game == null:
		return
	if six_view and (six_view.inspect.button_pressed or six_view.help.button_pressed):
		six_view.inspect.button_pressed = false
		six_view.help.button_pressed = false
	elif _camera_menu.visible:
		_camera_menu.hide()
	elif not game.pending.is_empty() or dock._moving:
		return
	else:
		_settings_button.show_popup()
	get_viewport().set_input_as_handled()
