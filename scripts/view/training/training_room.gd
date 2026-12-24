class_name TrainingRoom
extends Control
## Training room window: one tab per hero, the board, the villain, general switches and
## the Dev Tools. It opens centred with the same fade as the log panel. Every change
## runs as a GameController.training_command, so undo and saved setups replay it.
## Commands that change the cast of the board ask main.gd to rebuild the table
## (rebuild_requested); the drawer reopens on the same tab afterwards.

signal rebuild_requested
signal villain_requested(id: String)
signal undo_requested
signal restart_requested
signal load_requested(data: Dictionary)
## Dev Tools: show this window or event at the table, or end the one on show (DevStage).
signal test_requested(kind: String)
signal test_stopped

const Kit := preload("res://scripts/view/training/training_kit.gd")
const Overlay := preload("res://scripts/view/training/training_overlay.gd")
const HeroPage := preload("res://scripts/view/training/training_hero_page.gd")
const BoardPage := preload("res://scripts/view/training/training_board_page.gd")
const VillainPage := preload("res://scripts/view/training/training_villain_page.gd")
const Setups := preload("res://scripts/view/training/training_setups.gd")
const GeneralPage := preload("res://scripts/view/training/training_general_page.gd")
const DevPage := preload("res://scripts/view/training/training_dev_page.gd")
const WIDTH := 760.0
const HEIGHT := 860.0
## Group of controls over which the mouse wheel never zooms the board camera.
const WHEEL_GROUP := "camera_wheel_block"

var game: GameController
## 0..heroes-1: hero tabs, then board, villain, general and Dev Tools.
var tab := 0
## A test of the Dev Tools is on the table; the button and the key T end it.
var testing := false
## Open sub-window to restore after a rebuild, e.g. {"kind": "location", "slot": 2}.
var overlay := {}
var _tabs: VBoxContainer
var _status: Label
var _scroll: ScrollContainer
var _body: VBoxContainer
var _undo: Button
var _dirty := false
var _flash: Tween
var launcher: Button
var _fade: Tween


func build(p_game: GameController) -> void:
	game = p_game
	name = "TrainingRoom"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(WHEEL_GROUP)
	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_stylebox_override("panel", Kit.style("window_dark", "", Vector4(28, 18, 26, 24)))
	add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	frame.add_child(column)
	var head := Kit.row(column, 10)
	var title := Kit.label("TRAININGSRAUM", 30, Kit.PAPER, HudSkin.italic)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var hide := Kit.button("SCHLIESSEN", "paper", 16)
	hide.tooltip_text = "Trainingsraum ausblenden (Taste T)"
	hide.pressed.connect(close)
	head.add_child(hide)
	_tabs = VBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	column.add_child(_tabs)
	_status = Kit.note("")
	_status.add_theme_color_override("font_color", Kit.GOLD)
	column.add_child(_status)
	_scroll = Kit.scroll(column)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 12)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)
	var foot := Kit.row(column, 8)
	_undo = Kit.button("RÜCKGÄNGIG", "paper", 17)
	_undo.tooltip_text = "Letzten Trainingsschritt oder Spielzug zurücknehmen"
	_undo.pressed.connect(func(): undo_requested.emit())
	foot.add_child(_undo)
	var restart := Kit.button("NEUSTART", "paper", 17)
	restart.tooltip_text = "Trainingsraum mit dem aktuellen Team neu aufbauen"
	restart.pressed.connect(func(): restart_requested.emit())
	foot.add_child(restart)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	var setups := Kit.button("AUFBAUTEN", "primary", 17)
	setups.tooltip_text = "Aktuellen Tisch speichern oder einen gespeicherten laden"
	setups.pressed.connect(_open_setups)
	foot.add_child(setups)
	game.changed.connect(_mark_dirty)
	get_viewport().size_changed.connect(_fit)
	_fit()


## Builds the in-game TRAININGSRAUM button and the drawer on the HUD.
static func attach(hud: Hud, parent: Control) -> TrainingRoom:
	var room := TrainingRoom.new()
	var button := Kit.button("TRAININGSRAUM", "primary", 17)
	button.name = "TrainingButton"
	button.tooltip_text = "Helden, Hände, Orte und Schurken frei einstellen (Taste T)"
	button.custom_minimum_size = Vector2(168, 46)
	button.size = button.custom_minimum_size
	hud.story_bar.add_extra(button)
	parent.add_child(room)
	room.build(hud.game)
	room.launcher = button
	button.pressed.connect(room.toggle)
	room.restart_requested.connect(func():
		hud._confirm_leave("Trainingsraum mit dem aktuellen Team neu aufbauen?", func(): hud.restart_requested.emit()))
	room.undo_requested.connect(func(): hud.training_undo_requested.emit())
	return room


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_T:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return
	toggle()
	get_viewport().set_input_as_handled()


## Centred below the top rail, as large as the window allows.
func _fit() -> void:
	var view := get_viewport_rect().size
	var top := float(HudDisplay.TOP_H) + 8.0
	var edge := Vector2(minf(WIDTH, view.x - 32.0), minf(HEIGHT, view.y - top - 16.0))
	size = edge
	position = Vector2(roundf((view.x - edge.x) * 0.5), roundf(top + (view.y - top - edge.y) * 0.5))
	pivot_offset = edge * 0.5


func _gui_input(event: InputEvent) -> void:
	# Scrolling inside the window never reaches the board camera.
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		accept_event()


func open(on_tab := -1) -> void:
	if on_tab >= 0:
		tab = on_tab
	var showing := visible
	_fit()
	refresh()
	if _fade and _fade.is_valid():
		_fade.kill()
	if not showing:
		_fade = preload("res://scripts/view/match_ui.gd").reveal(self)
	else:
		modulate.a = 1.0
		scale = Vector2.ONE


func close() -> void:
	for child in get_parent().get_children():
		if child.name == "TrainingOverlay":
			child.queue_free()
	overlay = {}
	if not visible:
		return
	if _fade and _fade.is_valid():
		_fade.kill()
	_fade = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_fade.tween_property(self, "modulate:a", 0.0, 0.12)
	_fade.tween_property(self, "scale", Vector2.ONE * 0.97, 0.12)
	_fade.chain().tween_callback(hide)


func toggle() -> void:
	if testing:
		test_stopped.emit()
	elif visible:
		close()
	else:
		open()


func set_testing(on: bool) -> void:
	testing = on
	launcher.text = "TEST BEENDEN" if on else "TRAININGSRAUM"
	if on:
		close()


## What has to survive a rebuild of the table.
func state() -> Dictionary:
	return {"open": visible, "tab": tab, "overlay": overlay.duplicate()}


func restore(saved: Dictionary) -> void:
	if not bool(saved.get("open", false)):
		return
	open(int(saved.get("tab", 0)))
	var o: Dictionary = saved.get("overlay", {})
	if str(o.get("kind", "")) == "location":
		BoardPage.open_location(self, int(o.get("slot", 0)))


func _mark_dirty() -> void:
	if _dirty:
		return
	_dirty = true
	_refresh_later.call_deferred()


func _refresh_later() -> void:
	_dirty = false
	if visible and is_inside_tree():
		refresh()


func refresh() -> void:
	if game == null:
		return
	_build_tabs()
	_status.text = _busy_text()
	_status.visible = not _status.text.is_empty()
	var session := ReleaseSessionService.lookup(self)
	_undo.disabled = game.journal.is_empty() and (session == null or session.training_epochs.is_empty())
	var keep := _scroll.scroll_vertical
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	tab = clampi(tab, 0, game.heroes.size() + 3)
	if tab < game.heroes.size():
		HeroPage.build(self, _body, tab)
	elif tab == game.heroes.size():
		BoardPage.build(self, _body)
	elif tab == game.heroes.size() + 1:
		VillainPage.build(self, _body)
	elif tab == game.heroes.size() + 2:
		GeneralPage.build(self, _body)
	else:
		DevPage.build(self, _body)
	_restore_scroll.call_deferred(keep)


func _restore_scroll(value: int) -> void:
	_scroll.scroll_vertical = value


func _busy_text() -> String:
	if game.game_over:
		return "Die Partie ist beendet. RÜCKGÄNGIG oder NEUSTART setzt das Training fort."
	if not game.pending.is_empty():
		return "Im Spiel wartet eine Entscheidung. Erst dort auswählen, dann geht es hier weiter."
	return ""


func _build_tabs() -> void:
	for child in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	var group := ButtonGroup.new()
	var count := game.heroes.size()
	var row := Kit.row(_tabs, 6)
	for i in count:
		var h: HeroState = game.heroes[i]
		var b := _tab_button(row, h.name.to_upper(), "tab", i, group)
		if i == game.current_hero:
			b.tooltip_text = h.name + " ist am Zug"
			b.add_theme_color_override("font_color", Kit.GOLD)
	row = Kit.row(_tabs, 6)
	_tab_button(row, "ORTE", "tab", count, group)
	_tab_button(row, game.villain.name.to_upper(), "tab_red", count + 1, group)
	_tab_button(row, "ALLGEMEIN", "tab", count + 2, group)
	_tab_button(row, "DEV TOOLS", "tab", count + 3, group)


func _tab_button(row: HBoxContainer, text: String, kind: String, index: int, group: ButtonGroup) -> Button:
	var b := Kit.button(text, kind, TableStyle.fit(text, HudSkin.heading, 17, 96))
	b.button_group = group
	b.button_pressed = index == tab
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 44
	b.clip_text = true
	b.pressed.connect(func():
		tab = index
		refresh())
	row.add_child(b)
	return b


## Runs a training command; a rebuild of the board follows when the cast changed.
func send(command: Dictionary) -> bool:
	if game.is_busy():
		_status.text = "Gerade läuft noch ein Effekt oder eine Entscheidung. Bitte kurz warten."
		if not game.pending.is_empty():
			_status.text = _busy_text()
		_status.visible = true
		if _flash and _flash.is_valid():
			_flash.kill()
		_status.modulate = Color(1.6, 1.4, 1.0)
		_flash = create_tween()
		_flash.tween_property(_status, "modulate", Color.WHITE, 0.6)
		return false
	var session := ReleaseSessionService.lookup(self)
	if session != null:
		session.sound("click")
	game.training_command(command)
	if game.training_rebuild:
		rebuild_requested.emit()
	return true


func host() -> Control:
	return get_parent() as Control


func _open_setups() -> void:
	Setups.open(self)
