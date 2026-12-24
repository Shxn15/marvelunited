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
	var prefs := TablePrefs.load_all()
	park_enabled = prefs.park
	traffic_enabled = prefs.traffic
	rotation_multiplier = prefs.rotation
	pan_multiplier = prefs.pan
	dynamic_camera = prefs.dynamic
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
	bot_switch = BotSwitch.new()
	hero_decks.add_child(bot_switch)
	bot_switch.build(game, hero_decks, _end_actions)
	if game.riders or game.prelude:
		horsemen_view = preload("res://scripts/view/horsemen/tracker.gd").new()
		_root.add_child(horsemen_view)
	if not game.score.is_empty():
		score_view = preload("res://scripts/view/deadpool/score_strip.gd").new()
		_root.add_child(score_view)
	if game.gauntlet.enabled:
		gauntlet_view = preload("res://scripts/view/gauntlet_hud.gd").new()
		_root.add_child(gauntlet_view)
		gauntlet_view.build(game)
	if game.six:
		six_view = preload("res://scripts/view/six_tracker.gd").new()
		_root.add_child(six_view)
		six_view.build(game,dock)
	if game.sentinels:
		sentinel_view = preload("res://scripts/view/sentinels/tracker.gd").new()
		_root.add_child(sentinel_view)
		sentinel_view.build(game, dock)
		sentinel_view.reference_opened.connect(hide_location.bind(-1))
	_build_right_panel()
	_build_log()
	inspector = Inspector.new()
	_root.add_child(inspector)
	story_bar.preview.connect(inspector.watch)
	_build_tooltip()
	_build_threat_preview()
	_build_overlay()
	if game.training_mode() and not game.tutorial_mode():
		training_room = TrainingRoom.attach(self, _root)


	turn_indicator = TurnIndicator.new()
	_root.add_child(turn_indicator)
	turn_indicator.build()
	discard_stage = DiscardStage.new()
	_root.add_child(discard_stage)
	discard_stage.build(_root)
	flights = FlightLayer.new()
	_root.add_child(flights)
	decision = DecisionPanel.new()
	_root.add_child(decision)
	crisis_stage = CrisisStage.new()
	_root.add_child(crisis_stage)
	crisis_stage.build()
	choice_stage = ChoiceStage.new()
	_root.add_child(choice_stage)
	choice_stage.hand = hand_view
	choice_stage.build()
	choice_stage.aimed.connect(_read_aimed)
	exchange = StoryExchange.new()
	_root.add_child(exchange)
	exchange.build(game, story_bar, hand_view)
	play_animator = PlayAnimator.new(self)
	move_child(banner,-1)
	_hover_timer = Timer.new()
	_hover_timer.one_shot = true
	_hover_timer.wait_time = 0.48
	_hover_timer.timeout.connect(_show_hover)
	add_child(_hover_timer)
	WipSettings.notifier.changed.connect(_on_wip_changed)
	wip_changed.connect(func(key: String) -> void:
		if key in ["", WipSettings.GLASS_WINDOWS]:
			_build_tooltip())
	if game.tutorial_mode():
		tutorial = preload("res://scripts/view/tutorial/tutorial_coach.gd").new()
		add_child(tutorial)
		tutorial.setup(self)


## All of the table lies at its place (TableSetup): the first banner may come. Before a
## villain's turn it takes the hand on show along, as at every change of turns.
func table_ready() -> void:
	laying_out = false
	banner.parked = false
	if game.phase in [GameController.Phase.VILLAIN, GameController.Phase.SENTINEL]:
		hand_swoosh.hand_on(game.active_hero().id, game.villain.id)
	_refresh_actions_and_hand()


## A window lies over the whole table (pause menu, settings, rule book).
func covered() -> bool:
	return get_children().any(func(node: Node) -> bool:
		return node is Control and node != banner and node.visible and node.mouse_filter == Control.MOUSE_FILTER_STOP)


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
	TapFeel.give(_summary, Vector2(0, 3))
	_settings_button = story_bar.settings
	_settings_button.pressed.connect(open_pause)


func _toggle_summary(on: bool) -> void:
	_log_panel.visible = on
	_refresh_log()
	if on:
		_log_panel.pivot_offset = Vector2(_log_panel.size.x, 0)
		preload("res://scripts/view/match_ui.gd").reveal(_log_panel)


func _confirm_leave(message: String, action: Callable) -> void:
	MenuConfirm.ask(_root, "SICHER?", message, "JA, WEITER", action)


## The in-game menu: continue, save, restart, settings, TV mode, main menu.
func open_pause() -> void:
	if is_instance_valid(pause_menu) or game == null or _overlay.visible:
		return
	if _session != null:
		_session.sound("click")
	pause_menu = PauseMenu.open(self)


func open_rules() -> Control:
	return preload("res://scripts/view/rules/rules_screen.gd").open(self, game.db)


func open_settings(tab := 0) -> Control:
	return preload("res://scripts/view/game_options.gd").show_settings(self, self, tab)


## Saves through main.gd: {"ok": bool, "text": String}.
func save_game() -> Dictionary:
	if save_handler.is_valid():
		return save_handler.call()
	save_requested.emit()
	return {"ok": false, "text": "Speichern ist hier nicht möglich."}


## A table or camera preference changed in the settings screen.
func apply_preference(key: String, value: Variant) -> void:
	match key:
		"park":
			park_enabled = bool(value)
			park_changed.emit(park_enabled)
		"traffic":
			traffic_enabled = bool(value)
			traffic_changed.emit(traffic_enabled)
		"rotation", "pan", "dynamic":
			if key == "rotation":
				rotation_multiplier = float(value)
			elif key == "pan":
				pan_multiplier = float(value)
			else:
				dynamic_camera = bool(value)
			camera_preferences_changed.emit(rotation_multiplier, pan_multiplier, dynamic_camera)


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
	# The lowest button keeps its place, whatever comes and goes above it.
	_end_actions.alignment = BoxContainer.ALIGNMENT_END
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
	_prompt.add_theme_font_override("font", HudSkin.count_font)
	_prompt.custom_minimum_size.x = 213
	_prompt.size.x = 213
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.add_child(_prompt)
	var choices := ScrollContainer.new()
	choices.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	choices.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	stack.add_child(choices)
	_actions_box = VBoxContainer.new()
	_actions_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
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
	hand_swoosh = HandSwoosh.new()
	_root.add_child(hand_swoosh)
	_root.add_child(hand_view)
	hand_swoosh.build(game, hand_view, banner)
	banner.visibility_changed.connect(func():
		if not banner.visible and not hand_swoosh.busy():
			hand_view.play_pending_draws())
	hand_view.card_hovered.connect(_on_hand_hover)
	hand_view.pile = _pile_of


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
	_log_button.toggled.connect(_toggle_summary)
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
	# At the end of the text the wheel must not reach the camera.
	_log_panel.add_to_group("camera_wheel_block")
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
	log_view = LogView.new()
	v.add_child(log_view)


func _build_tooltip() -> void:
	if _tooltip != null:
		_tooltip.queue_free()
	_tooltip = LocationGlass.new() if WipSettings.enabled(WipSettings.GLASS_WINDOWS) else LocationInspector.new()
	_root.add_child(_tooltip)
	_tooltip_text = _tooltip.warning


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
	# Fixed text width: an autowrapped label without one measures itself one word
	# wide on the first frame and stretches the panel to the bottom of the screen.
	_threat_preview_title.custom_minimum_size.x = 308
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
	_threat_preview_details.custom_minimum_size.x = 308
	_threat_preview_details.add_theme_font_override("font",TableStyle.body_font)
	_threat_preview_details.add_theme_font_size_override("font_size", 18)
	_threat_preview_details.add_theme_constant_override("line_spacing",3)
	column.add_child(_threat_preview_details)
	_threat_preview.hide()


func _build_overlay() -> void:
	_overlay = EndScreen.new()
	_overlay.name = "EndScreen"
	_overlay.visible = false
	add_child(_overlay)
	_overlay.next_requested.connect(func():
		if game.gauntlet.enabled or PhoenixCampaign.active(game):
			campaign_requested.emit()
		else:
			restart_requested.emit())
	_overlay.menu_requested.connect(func(): menu_requested.emit())


func _process(_delta: float) -> void:
	if _tooltip != null and _tooltip.visible:
		var vp := _root.size
		var pos := _root.get_viewport().get_mouse_position() + Vector2(18, 18)
		if pos.x + _tooltip.size.x > vp.x - (291 if six_view else 0):
			pos.x -= _tooltip.size.x + 36
		pos.x = clampf(pos.x,8,maxf(8,vp.x-_tooltip.size.x-8))
		pos.y = clampf(pos.y,TOP_H,maxf(TOP_H,vp.y-_tooltip.size.y-8))
		_tooltip.position = pos


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Z and event.ctrl_pressed:
		if game != null and WipSettings.enabled(WipSettings.UNDO):
			undo_last()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1 and game != null:
		open_rules()
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_ESCAPE:
		return
	if not is_instance_valid(_settings_button) or game == null:
		return
	if six_view and (six_view.inspect.button_pressed or six_view.help.button_pressed):
		six_view.inspect.button_pressed = false
		six_view.help.button_pressed = false
	elif is_instance_valid(pause_menu):
		pause_menu.close()
	elif not game.pending.is_empty() or dock._moving or _overlay.visible:
		return
	else:
		open_pause()
	get_viewport().set_input_as_handled()
