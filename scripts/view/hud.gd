class_name Hud
extends CanvasLayer
## Storyline, Kartenhand und Tableau. Alle Entscheidungen laufen über das Spiel.

signal restart_requested
signal menu_requested
signal save_requested
signal training_undo_requested
signal camera_preferences_changed(rotation: float, pan: float, dynamic: bool)
var rotation_multiplier := 1.0
var pan_multiplier := 1.0
var dynamic_camera := false
var _overview_portrait: TextureRect
var _session: ReleaseSessionService
signal inspect_requested(index: int)
signal camera_mode_changed(calm: bool)

const CAMERA_SETTINGS_PATH := "user://camera_settings.cfg"
signal park_changed(enabled: bool)
signal traffic_changed(enabled: bool)
signal animation_style_changed(comic: bool)
var comic_animations := true
var park_enabled := false
var traffic_enabled := true
var calm_camera := false
var _camera_menu: PopupMenu
var _music_dialog: AcceptDialog
var _music_slider: HSlider
var _music_percent: Label
var _music_track: Label

const RIGHT_W := 428
const TOP_H := 92
const HAND_H := 320
const LOG_W := 460
const MISSION_ICONS := {
	"civilian": LocationView.TOKENS[Sym.CIVILIAN], "thug": LocationView.TOKENS[Sym.THUG],
	"threat": preload("res://assets/textures/tokens/threat.svg")
}
const MISSION_COLORS := {
	"civilian": Color("#5fc6ff"), "thug": Color("#ff6767"), "threat": Color("#d989ef")
}

var game: GameController
var dock: ActionDock
var banner: TurnBanner
var _right: PanelContainer
var _summary: Button
var _counts: Array[Label] = []
var _life: Label
var _master_count: Label
var _settings_button: MenuButton
var _plot: Label
var _end_actions: VBoxContainer
var _decision: PanelContainer
var _last_story := []
var _hover_timer: Timer
var hand_view: HandView
var villain_deck: DeckTray
var hero_decks: DeckTray
var _root: Control
var _log_panel: PanelContainer
var _log: RichTextLabel
var _log_button: Button
var _villain_info: RichTextLabel
var _health: HBoxContainer
var _hp_label: Label
var _missions_box: VBoxContainer
var _missions_title: Label
var _team: VBoxContainer
var _turn_info: RichTextLabel
var _prompt: Label
var _actions_box: VBoxContainer
var _storyline_box: HBoxContainer
var _story_number: Label
var _tooltip: PanelContainer
var _tooltip_text: RichTextLabel
var _overlay: PanelContainer
var _overlay_label: Label
var _hover_index := -1
var _hover_is_threat := false
var _threat_preview: PanelContainer
var _threat_preview_art: TextureRect
var _threat_preview_title: Label
var _threat_preview_details: Label


func listen(p_game: GameController) -> void:
	game = p_game
	banner = TurnBanner.new()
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
	_build_right_panel()
	_build_log()
	_build_tooltip()
	_build_threat_preview()
	_build_overlay()
	move_child(banner,-1)
	_hover_timer = Timer.new()
	_hover_timer.one_shot = true
	_hover_timer.wait_time = 0.48
	_hover_timer.timeout.connect(_show_hover)
	add_child(_hover_timer)


func screen_margins() -> Dictionary:
	return {"left": 135.0, "right": 108.0, "top": float(TOP_H), "bottom": HandView.VISIBLE_HEIGHT+12.0}


func _build_storyline() -> void:
	var top := PanelContainer.new()
	var bg := TableStyle.skin("navy",5)
	bg.content_margin_left = 22
	bg.content_margin_right = 20
	bg.content_margin_top = 11
	bg.content_margin_bottom = 11
	top.add_theme_stylebox_override("panel", bg)
	top.anchor_right = 1
	top.offset_right = 0
	top.offset_bottom = TOP_H
	_root.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(row)
	var brand := preload("res://scripts/view/brand.gd").new()
	brand.custom_minimum_size = Vector2(102,66)
	brand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(brand)
	row.add_child(VSeparator.new())
	var track := VBoxContainer.new()
	track.alignment = BoxContainer.ALIGNMENT_CENTER
	track.add_theme_constant_override("separation", 0)
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.custom_minimum_size.x = 82
	row.add_child(track)
	track.add_child(TableStyle.title("TRAINING" if game.training_mode() else "STORYLINE", 22))
	_story_number = TableStyle.title("", 15, TableStyle.MUTED)
	track.add_child(_story_number)
	var ss := ScrollContainer.new()
	ss.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ss.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	ss.custom_minimum_size.y = 66
	ss.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ss.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ss)
	_storyline_box = HBoxContainer.new()
	_storyline_box.add_theme_constant_override("separation", 7)
	_storyline_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ss.add_child(_storyline_box)
	ss.get_h_scroll_bar().changed.connect(func(): ss.scroll_horizontal = int(ss.get_h_scroll_bar().max_value))


	# Kleine Live-Zähler lassen das gesamte Brett nutzbar.
	row.add_child(VSeparator.new())
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation",10)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(info)
	_overview_portrait = _portrait(game.villain,51)
	info.add_child(_overview_portrait)
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation",-2)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_child(stats)
	_life = TableStyle.title("",19,Color("#ff9699"))
	_plot = TableStyle.title("",15,TableStyle.GOLD)
	var life_row := HBoxContainer.new()
	life_row.add_child(_life)
	life_row.add_child(TableStyle.icon(preload("res://assets/textures/tokens/life.svg"),24))
	stats.add_child(life_row)
	stats.add_child(_plot)
	info.add_child(VSeparator.new())
	_master_count = TableStyle.title("",19)
	info.add_child(_master_count)
	var deck_icon := TableStyle.icon(preload("res://assets/gui/deck_count.svg"),26)
	info.add_child(deck_icon)
	_summary = Button.new()
	_summary.text = "PROTOKOLL"
	TableStyle.compact_button(_summary,false)
	_summary.custom_minimum_size = Vector2(112,44)
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_summary.toggle_mode = true
	_summary.toggled.connect(_toggle_summary)
	row.add_child(_summary)
	var settings := MenuButton.new()
	settings.text = ""
	settings.icon = preload("res://assets/gui/settings_gear.svg")
	settings.custom_minimum_size = Vector2(50,44)
	settings.add_theme_constant_override("icon_max_width",28)
	_settings_button = settings
	settings.flat = false
	TableStyle.compact_button(settings,true)
	settings.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settings.tooltip_text = "Kamera, Animationen und Musik einstellen"
	row.add_child(settings)
	_camera_menu = settings.get_popup()
	_camera_menu.add_radio_check_item("Kamera: Klassisch (orthografisch)", 0)
	_camera_menu.add_radio_check_item("Kamera: Ruhig (25 Grad Perspektive)", 1)
	_camera_menu.set_item_checked(1 if calm_camera else 0, true)
	_camera_menu.add_separator()
	_camera_menu.add_check_item("Karte · Manhattan bei Sonnenuntergang", 50)
	_camera_menu.set_item_checked(_camera_menu.get_item_index(50), park_enabled)
	_camera_menu.add_check_item("Manhattan · Autos fahren", 51)
	_camera_menu.set_item_checked(_camera_menu.get_item_index(51), traffic_enabled)
	_camera_menu.add_separator()
	_camera_menu.add_item("Musiklautstärke …", 10)
	_camera_menu.add_item("Musikordner öffnen", 11)
	_camera_menu.add_item("Nächster Song", 12)
	_camera_menu.add_separator()
	_camera_menu.add_item("Kameraempfindlichkeit …", 20)
	_camera_menu.add_check_item("Dynamische Kamera (experimentell)", 21)
	_camera_menu.set_item_checked(_camera_menu.get_item_index(21), dynamic_camera)
	_camera_menu.add_item("Soundeffekte …", 22)
	_camera_menu.add_item("Eigene Schrift / Sounds · Ordner öffnen", 53)
	_camera_menu.add_check_item("Comic-Animationen (statt klassisch)", 52)
	_camera_menu.set_item_checked(_camera_menu.get_item_index(52), comic_animations)
	_camera_menu.set_item_tooltip(_camera_menu.get_item_index(52), "Zeigt Treffer, Rettungen und Missionsabschlüsse mit Comic-Effekten.")
	_camera_menu.add_separator()
	_camera_menu.add_item("Spiel speichern", 30)
	_camera_menu.add_item("Partie neu starten", 31)
	_camera_menu.add_item("Aufgeben / Hauptmenü", 32)
	if game.training_mode():
		_camera_menu.add_separator()
		_camera_menu.add_item("Trainingswerkzeuge …", 40)
		_camera_menu.add_item("Training: Schritt rückgängig", 41)
	_camera_menu.id_pressed.connect(_select_camera_mode)
	bg.content_margin_right = 20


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
			_show_training_tools()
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
		22:
			_sound_slider()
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
		_show_music_settings()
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


func _show_music_settings() -> void:
	var music = get_node_or_null("/root/MusicManager")
	if music == null:
		return
	if _music_dialog == null:
		_music_dialog = AcceptDialog.new()
		_music_dialog.title = "Hintergrundmusik"
		_music_dialog.exclusive = true
		_music_dialog.get_ok_button().text = "Schließen"
		_root.add_child(_music_dialog)
		var content := VBoxContainer.new()
		content.custom_minimum_size = Vector2(360, 0)
		content.add_theme_constant_override("separation", 12)
		_music_dialog.add_child(content)
		var row := HBoxContainer.new()
		content.add_child(row)
		var label := Label.new()
		label.text = "Musiklautstärke"
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		_music_percent = Label.new()
		row.add_child(_music_percent)
		_music_slider = HSlider.new()
		_music_slider.min_value = 0
		_music_slider.max_value = 100
		_music_slider.step = 1
		_music_slider.value_changed.connect(_change_music_volume)
		content.add_child(_music_slider)
		_music_track = Label.new()
		_music_track.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_music_track.custom_minimum_size.x = 360
		content.add_child(_music_track)
		var skip := Button.new()
		skip.text = "Nächster Song  ›"
		skip.pressed.connect(_skip_music)
		content.add_child(skip)
		music.track_changed.connect(_refresh_music_track)
		var folder := Button.new()
		folder.text = "Musikordner der aktuellen Map öffnen"
		folder.pressed.connect(_open_music_folder)
		content.add_child(folder)
	_music_slider.set_value_no_signal(music.music_volume)
	_music_percent.text = "%d%%" % roundi(music.music_volume)
	_refresh_music_track(music.current_track_name())
	_music_dialog.popup_centered()


func _refresh_music_track(track_name: String) -> void:
	if is_instance_valid(_music_track):
		_music_track.text = "Läuft gerade: " + track_name if not track_name.is_empty() else "Keine Musikdatei gefunden"


func _skip_music() -> void:
	var music = get_node_or_null("/root/MusicManager")
	if music != null:
		music.skip_track()


func _change_music_volume(value: float) -> void:
	var music = get_node_or_null("/root/MusicManager")
	if music != null:
		music.set_music_volume(value)
	_music_percent.text = "%d%%" % roundi(value)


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


func _sound_slider() -> void:
	if _session == null:
		return
	var dialog := AcceptDialog.new()
	dialog.title = "Soundeffekte"
	add_child(dialog)
	var box := VBoxContainer.new()
	dialog.add_child(box)
	_add_preference(box, "Lautstärke (0–1)", _session.sound_volume, 0.0, 1.0, _session.set_sound_volume)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func _build_controls() -> void:
	dock = ActionDock.new()
	dock.position = Vector2(26,TOP_H+24)
	dock.build(game)
	_root.add_child(dock)

	_end_actions = VBoxContainer.new()
	_end_actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_end_actions.offset_right = -28
	_end_actions.offset_left = -275
	_end_actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_end_actions.add_theme_constant_override("separation",9)
	_root.add_child(_end_actions)

	_decision = PanelContainer.new()
	_decision.position = Vector2(22,TOP_H+22)
	_decision.custom_minimum_size = Vector2(292,0)
	var style := TableStyle.skin("navy",18)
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
	_actions_box.minimum_size_changed.connect(func():
		choices.custom_minimum_size.y = minf(465,_actions_box.get_combined_minimum_size().y)
		_decision.reset_size.call_deferred())


func _align_end_actions() -> void:
	var margin := 145 if hero_decks.expanded else 70
	_end_actions.position.y = _root.size.y - margin - _end_actions.size.y


func _end_button(action: Dictionary) -> void:
	var local: bool = action.use_location
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(247,62)
	TableStyle.button_skin(btn,"ice" if local else "ruby",17 if local else 22)
	if local:
		var loc: LocationState = game.locations[game.active_hero().location]
		btn.text = str(LocationView.FREE_TEXT.get(loc.id,"Ortsaktion")).to_upper() + "\n+ ZUG BEENDEN"
		btn.tooltip_text = loc.end_of_turn_text
	else:
		btn.text = "ZUG BEENDEN   »"
	btn.pressed.connect(game.perform.bind(action))
	_end_actions.add_child(btn)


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


func _portrait(actor, width: int) -> TextureRect:
	var portrait := TableStyle.icon(TableStyle.hud_portrait(actor.id),width)
	portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	portrait.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	portrait.tooltip_text = "Standort von %s ansehen" % actor.name
	portrait.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			inspect_requested.emit(actor.location)
	)
	return portrait


func _rule(parent: Control) -> void:
	var rule := ColorRect.new()
	rule.color = TableStyle.RULE
	rule.custom_minimum_size.y = 2
	parent.add_child(rule)


func _clear(box: Control) -> void:
	for node in box.get_children():
		box.remove_child(node)
		node.queue_free()


func _bar(box: HBoxContainer, current: int, total: int, tint: Color, h: int) -> void:
	_clear(box)
	box.add_theme_constant_override("separation", 3)
	for i in total:
		var pip := ColorRect.new()
		pip.custom_minimum_size.y = h
		pip.color = tint if i < current else Color("#30465e")
		pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(pip)


func _build_log() -> void:
	_log_panel = PanelContainer.new()
	var sb := _bg()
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
	v.add_child(_title("Protokoll"))
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 14)
	_log.add_theme_font_size_override("bold_font_size", 16)
	v.add_child(_log)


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
	var again := Button.new()
	again.text = "NEUES SPIEL   »"
	TableStyle.button_skin(again,"ruby",22)
	again.pressed.connect(func(): restart_requested.emit())
	ov.add_child(again)
	var menu := Button.new()
	menu.text = "HAUPTMENÜ"
	TableStyle.button_skin(menu,"ice",20)
	menu.pressed.connect(func(): menu_requested.emit())
	ov.add_child(menu)


func _bg() -> StyleBoxTexture:
	return TableStyle.skin("navy",18)


func _title(text: String) -> Label:
	return TableStyle.title(text.to_upper(),22,TableStyle.MUTED)


func _rich(parent: Control) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.add_theme_font_size_override("normal_font_size", 14)
	r.add_theme_font_size_override("bold_font_size", 18)
	parent.add_child(r)
	return r


# ------------------------------------------------------------------ Aktualisieren

func refresh() -> void:
	if game == null:
		return
	villain_deck.queue_redraw()
	hero_decks.queue_redraw()
	_log.text = "\n".join(game.log_lines)
	_refresh_villain()
	_refresh_missions()
	_refresh_turn()
	_refresh_actions_and_hand()
	_refresh_storyline()
	if _threat_preview.visible:
		show_threat(_hover_index)
	elif _tooltip.visible:
		show_location(_hover_index)
	_overlay.visible = game.game_over and not game.waiting
	if _overlay.visible:
		banner.finish()
		_overlay_label.text = ("SIEG!\n" if game.won else "NIEDERLAGE\n") + game.game_over_reason


func _refresh_villain() -> void:
	var v := game.villain
	_life.text = "%d/%d" % [v.health,v.max_health]
	# Count played masterplans as well; works with any deck schema.
	var played := game.storyline.filter(func(e): return e.type == "villain").size()
	_master_count.text = "%d/%d" % [v.deck.size(),v.deck.size()+played]
	_plot.text = ""
	if v.plot_max > 0:
		_plot.text = "%s  %d/%d" % [v.plot_name.to_upper(),v.plot_value,v.plot_max]
	elif v.protected_by_location_crises:
		var crises := 0
		for loc in game.locations:
			crises += int(game.crisis_tokens.get(loc,0))
		_plot.text = "KRISEN  ×%d" % crises
	_plot.visible = not _plot.text.is_empty()
	_hp_label.text = "LEBEN   %d / %d" % [v.health, v.max_health]
	_bar(_health, v.health, v.max_health, Color("#f74c58"), 10)
	var s := ""
	if game.can_damage_villain():
		s += "[color=#81e6a3]Verwundbar[/color]"
	elif game.villain_damageable:
		s += "Durch Ortskrisen geschützt" if v.protected_by_location_crises else "Durch eine Bedrohung geschützt"
	else:
		s += "Nach zwei Missionen angreifbar"
	if v.plot_max > 0:
		s += "\n[color=#ff8d8a]%s  %d / %d[/color]      Masterplan  %d Karten" % [v.plot_name, v.plot_value, v.plot_max, v.deck.size()]
	else:
		s += "\nMasterplan   %d Karten" % v.deck.size()
		if v.full_board_loss:
			s += "\nAlle Orte voll = Niederlage"
	s += "\nNächster Schurkenzug   %d / %d Heldenkarten" % [game.hero_cards_since_villain, game.effective_villain_interval()]
	s += "\n\n[color=#ffd269][b]BAM![/b][/color]   %s\n[color=#ff9584][b]ÜBERLAUF[/b][/color]   %s" % [v.bam_text,v.overflow_text]
	_villain_info.tooltip_text = "%s\n%s" % [v.bam_text,v.overflow_text]
	if v.protected_by_location_crises:
		s += "\n[color=#82d6ff][b]KRISEN[/b][/color]   " + v.description
	_villain_info.text = s
	var overview := "%s\nMasterplan: %d Karten\nNächster Schurkenzug: %d / %d\nBAM!: %s\nÜberlauf: %s" % [v.name, v.deck.size(), game.hero_cards_since_villain, game.effective_villain_interval(), v.bam_text, v.overflow_text]
	for hero in game.heroes:
		overview += "\n%s · %s · Hand %d · Deck %d%s%s" % [hero.name, game.locations[hero.location].name, hero.hand.size(), hero.deck.size(), " · K.O." if hero.ko else "", " · geschützt" if hero.invulnerable else ""]
		if hero.total_tokens() > 0:
			overview += " · " + Sym.dict_text(hero.tokens)
	for target in game.crisis_tokens:
		overview += "\nKrise bei %s: %d" % [target.name, game.crisis_tokens[target]]
	for mission in game.missions:
		overview += "\n%s: %d/%d" % [mission.name,mission.progress,mission.slots]
	_overview_portrait.tooltip_text = overview


func _refresh_missions() -> void:
	_missions_title.text = "MISSIONEN    %d / %d" % [game.missions_completed, game.missions.size()]
	_clear(_missions_box)
	for i in game.missions.size():
		var m: Dictionary = game.missions[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_missions_box.add_child(row)
		var icon := TableStyle.icon(MISSION_ICONS.get(m.counter), 33)
		row.add_child(icon)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(vb)
		var label := Label.new()
		label.text = m.name
		vb.add_child(label)
		var bar := HBoxContainer.new()
		vb.add_child(bar)
		var tint: Color = MISSION_COLORS.get(m.counter, TableStyle.MUTED)
		_bar(bar, m.progress, m.slots, tint, 6)
		row.add_child(TableStyle.title("%d / %d" % [m.progress,m.slots],19,Color("#78f6b6") if m.complete else tint))


func _refresh_turn() -> void:
	var h := game.active_hero()
	_clear(_team)
	for other in game.heroes:
		var active: bool = other == h and game.phase in [GameController.Phase.HERO_PLAY, GameController.Phase.HERO_ACTIONS]
		var panel := PanelContainer.new()
		var bg := TableStyle.skin("blue" if active else "navy",11)
		panel.add_theme_stylebox_override("panel", bg)
		_team.add_child(panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		panel.add_child(row)
		row.add_child(_portrait(other,51))
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation",0)
		row.add_child(vb)
		var state := "    AM ZUG" if active else ""
		if other.ko:
			state = "    K.O."
		elif other.invulnerable:
			state += "    GESCHÜTZT"
		var heading := TableStyle.title(other.name.to_upper()+state,17,TableStyle.GOLD if active else TableStyle.PAPER)
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(heading)
		var loc: LocationState = game.locations[other.location]
		var address := TableStyle.title(loc.name,15,TableStyle.MUTED)
		address.add_theme_font_override("font",TableStyle.body_font)
		address.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(address)
		row.add_child(TableStyle.title("Hand  %d\nDeck  %d" % [other.hand.size(),other.deck.size()],15))
	_turn_info.text = ""
	if h != null and game.phase == GameController.Phase.HERO_ACTIONS:
		_turn_info.text = "Symbole   %s" % Sym.dict_text(game.turn.get("pool", {}))
	if h != null and h.total_tokens() > 0:
		_turn_info.text += "\nAktionsmarker   %s" % Sym.dict_text(h.tokens)
	for target in game.crisis_tokens:
		_turn_info.text += "\n[img=20x20]res://assets/textures/tokens/crisis.svg[/img]  Krise bei %s   ×%d" % [target.name, game.crisis_tokens[target]]
	_turn_info.visible = not _turn_info.text.is_empty()


func _refresh_actions_and_hand() -> void:
	_clear(_actions_box)
	_clear(_end_actions)
	dock.refresh()
	_decision.visible = not game.pending.is_empty() and not game.waiting
	_prompt.text = ""
	var h := game.active_hero()
	if game.waiting:
		if game.phase == GameController.Phase.VILLAIN:
			hand_view.show_hand([], Color.WHITE, "", Callable())
		else:
			_show_hand_readonly(h)
		return
	if _decision.visible:
		_actions_box.get_parent().scroll_vertical = 0
		_prompt.text = game.pending.prompt
		var chooser = game.pending.get("chooser")
		_decision.reset_size.call_deferred()
		if game.pending.kind in ["discard", "hand"] and chooser != null:
			hand_view.show_hand(chooser.hand, chooser.color,
				"Abwerfen" if game.pending.kind == "discard" else "Auswählen", _discard_index)
			return
		for i in game.pending.options.size():
			var option: Dictionary = game.pending.options[i]
			var b := Button.new()
			b.text = option.label
			b.custom_minimum_size.y = 56
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.tooltip_text = option.get("details", "")
			b.add_theme_font_size_override("font_size",16)
			b.pressed.connect(game.resolve_choice.bind(i))
			_actions_box.add_child(b)
		_show_hand_readonly(h)
		return
	if game.game_over or h == null:
		hand_view.show_hand([], Color.WHITE, "", Callable())
	elif game.phase == GameController.Phase.HERO_PLAY:
		hand_view.show_hand(h.hand, h.color, "Ausspielen", _play_index, game.turn.get("drawn_cards", []), banner.visible)
	else:
		for a in game.get_actions():
			if a.kind == "end_turn":
				_end_button(a)
		_show_hand_readonly(h)


func _show_hand_readonly(h: HeroState) -> void:
	if h == null:
		return
	hand_view.show_hand(h.hand, h.color, "", Callable(), game.turn.get("drawn_cards", []) if game.phase == GameController.Phase.HERO_PLAY else [], banner.visible)


func _play_index(i: int) -> void:
	for a in game.get_actions():
		if a["kind"] == "play" and int(a["index"]) == i:
			game.perform(a)
			return


func _discard_index(i: int) -> void:
	var opts: Array = game.pending.get("options", [])
	for o_i in opts.size():
		if int(opts[o_i].get("card_index", -1)) == i:
			game.resolve_choice(o_i)
			return


func _refresh_storyline() -> void:
	var cards: Array = game.storyline.map(func(e): return e.card)
	if _last_story == cards:
		return
	_last_story = cards
	_clear(_storyline_box)
	_story_number.text = "%02d KARTEN" % cards.size() if cards.size() != 1 else "01 KARTE"
	for i in cards.size():
		var strip := StoryStrip.new()
		strip.setup(game.storyline[i],game.villain,i+1,i==cards.size()-1)
		_storyline_box.add_child(strip)


# ------------------------------------------------------------------ Orts-Tooltip

func hover_location(i: int) -> void:
	hide_location(-1)
	_hover_index = i
	_hover_timer.start()


func hover_threat(i: int) -> void:
	hide_location(-1)
	_hover_index = i
	_hover_is_threat = true
	_hover_timer.start()


func _show_hover() -> void:
	if _hover_is_threat:
		show_threat(_hover_index)
	else:
		show_location(_hover_index)


func show_threat(i: int) -> void:
	if game == null or i < 0 or i >= game.locations.size() or not game.locations[i].has_active_threat():
		hide_location(-1)
		return
	var t: ThreatCard = game.locations[i].threat
	_hover_index = i
	_hover_is_threat = true
	_tooltip.hide()
	_threat_preview_title.text = t.name
	var art: Texture2D = null
	if not t.art.is_empty() and ResourceLoader.exists(t.art):
		art = load(t.art) as Texture2D
	_threat_preview_art.texture = art
	_threat_preview_art.visible = art != null
	_threat_preview_details.text = "%s: %s\n%s" % [t.trigger_text(), t.text, t.progress_text()]
	_threat_preview.show()
	_threat_preview.reset_size()


func show_location(i: int) -> void:
	_hover_index = i
	if i < 0 or game == null or i >= game.locations.size():
		hide_location(i)
		return
	var loc: LocationState = game.locations[i]
	var s := "[b]%s[/b]  (%d/%d Plätze)\n" % [loc.name, loc.tokens.size(), loc.slots]
	s += "[color=#84dfff]Zivilisten  %d[/color]    [color=#ff968a]Handlanger  %d[/color]\n" % [loc.count(Sym.CIVILIAN), loc.count(Sym.THUG)]
	if game.crisis_tokens.has(loc):
		s += "[color=#ffcf52]Krisen  ×%d[/color]\n" % game.crisis_tokens[loc]
		if game.villain.protected_by_location_crises:
			s += "Erst alle Personen entfernen. Dann 1 Krise mit Angriff oder Heldentat entfernen.\n"
	var here: PackedStringArray = []
	for h in game.heroes:
		if h.location == i:
			here.append(h.name)
	if game.villain.location == i:
		here.append(game.villain.name)
	if not here.is_empty():
		s += "Anwesend: %s\n" % ", ".join(here)
	if loc.has_active_threat():
		var t := loc.threat
		s += "[color=#ffab40][b]%s: %s[/b][/color] (%s)\n" % ["Scherge" if t.henchman else "Bedrohung", t.name, t.progress_text()]
		s += "%s: %s\n" % [t.trigger_text(), t.text]
		s += "[color=#b2c4d8]Nach Beseitigung der Bedrohung zum Zugende: %s[/color]" % loc.end_of_turn_text
	else:
		s += "[color=#81c784]Zugende-Effekt: %s[/color]" % loc.end_of_turn_text
	_tooltip_text.text = s
	_tooltip.visible = true
	_tooltip.size.x = 362
	_tooltip.reset_size()


func hide_location(i: int) -> void:
	if i == _hover_index or i < 0:
		_hover_timer.stop()
		_hover_index = -1
		_hover_is_threat = false
		_tooltip.visible = false
		_threat_preview.hide()
		_threat_preview_art.texture = null


func _process(_delta: float) -> void:
	if _tooltip != null and _tooltip.visible:
		var vp := _root.get_viewport_rect().size
		var pos := _root.get_viewport().get_mouse_position() + Vector2(18, 18)
		if pos.x + _tooltip.size.x > vp.x:
			pos.x -= _tooltip.size.x + 36
		pos.x = clampf(pos.x,8,maxf(8,vp.x-_tooltip.size.x-8))
		pos.y = clampf(pos.y,8,maxf(8,vp.y-_tooltip.size.y-8))
		_tooltip.position = pos



func _show_training_tools() -> void:
	if not game.training_mode():
		return
	var dialog := AcceptDialog.new()
	dialog.title = "TRAININGSRAUM"
	add_child(dialog)
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(590, 0)
	dialog.add_child(root)
	var status := Label.new()
	status.text = "Laufende Effekte und Entscheidungen zuerst abschließen." if game.is_busy() else "Karte und Ziel frei auswählen. Alle Regeln bleiben aktiv."
	root.add_child(status)
	var hero := OptionButton.new()
	for h in game.heroes:
		hero.add_item(h.name)
	hero.select(game.current_hero)
	root.add_child(hero)
	var loc := OptionButton.new()
	for l in game.locations:
		loc.add_item(l.name)
	loc.select(game.active_hero().location)
	root.add_child(loc)
	var card := OptionButton.new()
	root.add_child(card)
	var fill_cards := func(index: int):
		card.clear()
		var h: HeroState = game.heroes[index]
		var fresh := HeroState.from_dict(game.db.heroes[h.id], index)
		for c in fresh.deck.cards:
			card.add_item(c.name + (" · Spezialfähigkeit" if c.has_special() else ""))
		card.select(0)
	hero.item_selected.connect(fill_cards)
	fill_cards.call(game.current_hero)
	var threat := OptionButton.new()
	for t in game.db.villains[game.villain.id].get("threats", []):
		threat.add_item(str(t.name))
	root.add_child(threat)
	var buttons := GridContainer.new()
	buttons.columns = 2
	root.add_child(buttons)
	var actions := [
		["Held aktivieren", "hero"], ["Karte direkt ausspielen", "card"],
		["Held versetzen", "move_hero"], ["Schurke versetzen", "move_villain"],
		["Handlanger +", "add_thug"], ["Handlanger −", "remove_thug"],
		["Zivilist +", "add_civilian"], ["Zivilist −", "remove_civilian"],
		["Joker-Marker +", "wild"], ["Aktionsmarker löschen", "clear_tokens"],
		["Schurken-LP +", "health_up"], ["Schurken-LP −", "health_down"],
		["Bedrohung platzieren", "threat"], ["Bedrohung entfernen", "clear_threat"],
		["Schurke angreifbar", "unlock_villain"], ["Spezial erneut freigeben", "repeat_special"],
		["BAM! auslösen", "bam"]
	]
	for entry in actions:
		var b := Button.new()
		b.text = entry[0]
		TableStyle.button_skin(b, "ice", 16)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = game.is_busy()
		buttons.add_child(b)
		var kind: String = entry[1]
		b.pressed.connect(func():
			game.training_command({"kind": kind, "hero": hero.selected, "location": loc.selected, "card": card.selected, "threat": threat.selected})
			dialog.queue_free())
	var undo := Button.new()
	undo.text = "Letzten Schritt rückgängig"
	undo.disabled = game.waiting or game.journal.is_empty()
	root.add_child(undo)
	undo.pressed.connect(func():
		dialog.queue_free()
		training_undo_requested.emit())
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_ESCAPE:
		return
	if not is_instance_valid(_settings_button) or game == null:
		return
	if _camera_menu.visible:
		_camera_menu.hide()
	elif not game.pending.is_empty() or dock._moving:
		return
	else:
		_settings_button.show_popup()
	get_viewport().set_input_as_handled()
