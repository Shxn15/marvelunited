class_name HudDisplay
extends CanvasLayer
## State of the HUD widgets and how they show the game: refresh of villain,
## missions, turn, actions and hand, hover previews and small widget helpers.
## Hud (hud.gd) builds the widgets and handles the menus on top of this.


signal campaign_requested
signal restart_requested
signal menu_requested
signal save_requested
signal training_undo_requested
signal camera_preferences_changed(rotation: float, pan: float, dynamic: bool)

var rotation_multiplier := 1.0
var pan_multiplier := 1.0
var dynamic_camera := false
var story_bar: StorylineBar
var _chrome: Control
var _session: ReleaseSessionService

signal inspect_requested(index: int)

const CAMERA_SETTINGS_PATH := "user://camera_settings.cfg"
const HudText := preload("res://scripts/view/hud_text.gd")

signal park_changed(enabled: bool)
signal traffic_changed(enabled: bool)
## A WIP improvement was switched (WipSettings); key is empty for "all".
signal wip_changed(key: String)
## WIP hand preview: the actions a hovered hand card would allow (empty to clear).
signal hand_preview_changed(actions: Array)

const EndTurnGuard := preload("res://scripts/view/end_turn_guard.gd")
const TablePrefs := preload("res://scripts/view/settings/table_preferences.gd")
const PauseMenu := preload("res://scripts/view/pause/pause_menu.gd")
const EndScreen := preload("res://scripts/view/end/end_screen.gd")
const MenuConfirm := preload("res://scripts/view/menu/menu_confirm.gd")
## Set by main.gd: saves the match and returns {"ok": bool, "text": String}.
var save_handler := Callable()

var park_enabled := false
var traffic_enabled := true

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
## Training room drawer (only in training matches).
var training_room: TrainingRoom
var dock: ActionDock
var banner: TurnBanner
var _right: PanelContainer
var _summary: Button
var _counts: Array[Label] = []
var _settings_button: Button
var _plot: Label
var _end_actions: VBoxContainer
var _decision: PanelContainer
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
const LocationInspector := preload("res://scripts/view/location_inspector.gd")
var _tooltip: LocationInspector
var _tooltip_text: RichTextLabel
var six_view
var gauntlet_view
## End of match screen (end_screen.gd); hidden until the match is decided.
var _overlay: Control
## Coach of the interactive tutorial (tutorial_coach.gd), only in the tutorial.
var tutorial: Control
## In-game menu (pause_menu.gd) while it is open.
var pause_menu: Control
var _hover_index := -1
var _hover_is_threat := false
var _threat_preview: PanelContainer
var _threat_preview_art: TextureRect
var _threat_preview_title: Label
var _threat_preview_details: Label
var discard_stage: DiscardStage
var turn_indicator: TurnIndicator
var flights: FlightLayer
var play_animator: PlayAnimator
const StoryExchange := preload("res://scripts/view/story_exchange.gd")
const Inspector := preload("res://scripts/view/card_inspector.gd")
const DecisionPanel := preload("res://scripts/view/decision_panel.gd")
var exchange: StoryExchange
var decision: DecisionPanel
var _preview_index := -1
var inspector: Inspector


func _on_wip_changed(key: String) -> void:
	wip_changed.emit(key)


func screen_margins() -> Dictionary:
	# The WIP turn plate sits below the top rail; keep the board clear of it.
	var plate := TurnIndicator.PLATE_SPACE if WipSettings.enabled(WipSettings.TURN_INDICATOR) else 0.0
	return {"left": 135.0, "right": 290.0 if six_view else 196.0 if gauntlet_view else 108.0, "top": float(TOP_H) + plate, "bottom": HandView.VISIBLE_HEIGHT+12.0}


func _fit_chrome() -> void:
	_chrome.scale = Vector2.ONE * HudSkin.SCALE
	_chrome.size = _root.size / HudSkin.SCALE


func _align_end_actions() -> void:
	var margin := 137 if hero_decks.expanded else 70
	_end_actions.position.y = _root.size.y - margin - _end_actions.size.y


func _end_button(action: Dictionary) -> void:
	var local: bool = action.use_location
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(185,52 if local else 47)
	HudSkin.button(btn,"btn_paper" if local else "btn_primary",15 if local else 19,HudSkin.INK if local else HudSkin.PAPER)
	if local:
		var loc: LocationState = game.locations[game.active_hero().location]
		btn.text = str(LocationView.FREE_TEXT.get(loc.id,"Ortsaktion")).to_upper() + "\n+ ZUG BEENDEN"
		btn.tooltip_text = loc.end_of_turn_text
		btn.clip_text = true
	else:
		btn.text = "ZUG BEENDEN"
		HudSkin.picture(btn,HudSkin.art("continue"),Rect2(148,11,21,21))
	btn.pressed.connect(_end_turn.bind(action))
	_end_actions.add_child(btn)


## WIP undo: above the end buttons while this turn has something to take back.
func _undo_button() -> void:
	if not WipSettings.enabled(WipSettings.UNDO) or game.undo_stack.is_empty():
		return
	var btn := Button.new()
	btn.name = "UndoButton"
	btn.text = "RÜCKGÄNGIG"
	btn.custom_minimum_size = Vector2(185,40)
	HudSkin.button(btn,"btn_paper",16,HudSkin.INK)
	var reason := TurnUndo.blocked_reason(game)
	btn.disabled = not reason.is_empty()
	btn.tooltip_text = "Letzte Aktion zurücknehmen (Strg+Z)" if reason.is_empty() else "Rückgängig nicht mehr möglich: " + reason
	btn.pressed.connect(undo_last)
	_end_actions.add_child(btn)
	_end_actions.move_child(btn,0)


func undo_last() -> void:
	if not WipSettings.enabled(WipSettings.UNDO) or not TurnUndo.can_undo(game):
		return
	if flights != null:
		flights.finish_all()
	dock.clear_choices()
	TurnUndo.undo(game)


func _end_turn(action: Dictionary) -> void:
	if WipSettings.enabled(WipSettings.END_WARNING) and EndTurnGuard.ask(self, game, action):
		return
	game.perform(action)


func _portrait(actor: Variant, width: int) -> TextureRect:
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


func refresh() -> void:
	if game == null:
		return
	if six_view:
		six_view.refresh()
	if gauntlet_view:
		gauntlet_view.refresh()
	villain_deck.queue_redraw()
	hero_decks.queue_redraw()
	_log.text = "\n".join(game.log_lines)
	_refresh_villain()
	_refresh_missions()
	_refresh_turn()
	_refresh_actions_and_hand()
	exchange.sync()
	if _threat_preview.visible:
		show_threat(_hover_index)
	elif _tooltip.visible:
		show_location(_hover_index)
	if play_animator != null:
		play_animator.after_refresh()
	_apply_hand_preview()
	if turn_indicator != null:
		turn_indicator.refresh(game)
	var over := game.game_over and not game.waiting and not game.spectator
	if over != _overlay.visible:
		if over:
			banner.finish()
			if is_instance_valid(pause_menu):
				pause_menu.queue_free()
			_overlay.present(game)
		else:
			_overlay.hide()


func _refresh_villain() -> void:
	var summary := HudText.villain_summary(game)
	story_bar.refresh(summary)
	_hp_label.text = summary.hp_label
	_bar(_health, game.villain.health, game.villain.max_health, Color("#f74c58"), 10)
	_villain_info.tooltip_text = summary.tooltip
	_villain_info.text = summary.info


func _refresh_missions() -> void:
	if game.six:
		_missions_title.text = "SCHWACHSTELLEN"
		return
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
		var active: bool = other == h and (game.phase == GameController.Phase.HERO_ACTIONS or (game.phase == GameController.Phase.HERO_PLAY and not game.solo_mode()))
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
		if other.eliminated:
			state = "    AUSGESCHIEDEN"
		elif other.ko:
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
	hand_view.set_comic(WipSettings.enabled(WipSettings.FAN))
	_clear(_actions_box)
	_clear(_end_actions)
	dock.refresh()
	var tailored := decision.present(game)
	var new_choice := not _decision.visible
	_decision.visible = not game.pending.is_empty() and not game.waiting
	_prompt.text = ""
	var h := game.active_hero()
	var discarding: bool = _decision.visible and game.pending.kind == "discard" and WipSettings.enabled(WipSettings.DISCARD)
	if discard_stage != null:
		discard_stage.show_outlook(HeroDamage.discard_outlook(game) if discarding else {}, game.villain)
	hand_view.set_danger(discarding)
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
		if new_choice and not tailored:
			_decision.pivot_offset = Vector2(0, 18)
			preload("res://scripts/view/match_ui.gd").reveal(_decision)
		if game.pending.kind in ["discard", "hand"] and chooser != null:
			# The discard stage replaces the question with one counted notice.
			_decision.visible = not discarding and not tailored
			hand_view.show_hand(chooser.hand, chooser.color,
				"Abwerfen" if game.pending.kind == "discard" else "Auswählen", _discard_index)
			return
		if tailored or game.pending.has("swap_hand"):
			_decision.hide()
			_show_hand_readonly(chooser if chooser != null else h)
			inspector.dismiss()
			return
		for i in game.pending.options.size():
			var option: Dictionary = game.pending.options[i]
			var b := Button.new()
			b.text = option.label
			b.custom_minimum_size.y = 56
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.tooltip_text = option.get("details", "")
			HudSkin.button(b,"btn_paper",16,HudSkin.INK)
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
		_undo_button()
		_show_hand_readonly(h)


func choose_option(index: int) -> void:
	if exchange.visible:
		exchange.choose(index)
	else:
		game.resolve_choice(index)


func _show_hand_readonly(h: HeroState) -> void:
	if h == null:
		return
	hand_view.show_hand(h.hand, h.color, "", Callable(), game.turn.get("drawn_cards", []) if game.phase == GameController.Phase.HERO_PLAY else [], banner.visible)


func _play_index(i: int) -> void:
	for a in game.get_actions():
		if a["kind"] == "play" and int(a["index"]) == i:
			if play_animator != null:
				play_animator.note_card(i)
			game.perform(a)
			return


func _on_hand_hover(index: int) -> void:
	if index >= 0:
		inspector.watch(hand_view._cards[index], true)
	elif inspector.source is CardView:
		inspector.dismiss()
	_preview_index = index
	_apply_hand_preview()


## WIP hand preview: show what the hovered hand card would give, or clear it.
func _apply_hand_preview() -> void:
	var preview := {}
	if _preview_index >= 0 and WipSettings.enabled(WipSettings.HAND_PREVIEW):
		preview = PlayPreview.preview(game, _preview_index)
	dock.show_preview(preview)
	hand_preview_changed.emit(preview.get("actions", []))


func _discard_index(i: int) -> void:
	var opts: Array = game.pending.get("options", [])
	for o_i in opts.size():
		if int(opts[o_i].get("card_index", -1)) == i:
			var flight := _discard_flight(i)
			game.resolve_choice(o_i)
			if flight != null:
				flights.add(flight)
			return


## WIP discard mode: the chosen card flies from the hand under the hero's deck.
func _discard_flight(i: int) -> FlightLayer.Flight:
	var chooser = game.pending.get("chooser")
	if flights == null or game.pending.get("kind") != "discard" or not chooser is HeroState \
			or not WipSettings.enabled(WipSettings.DISCARD) or i >= hand_view._cards.size():
		return null
	var hero: HeroState = chooser
	var card: CardView = hand_view._cards[i]
	var flight := FlightLayer.Flight.new()
	var shown := card.size * card.scale
	flight.from = Rect2(card.get_global_transform() * (card.size * 0.5) - shown * 0.5, shown)
	flight.from_rotation = card.rotation
	if card._front != null:
		flight.texture = card._front
	else:
		var cover := TableStyle.hud_portrait(hero.id)
		flight.painter = func(canvas: CanvasItem, box: Rect2, _alpha: float) -> void:
			DeckTray.draw_back(canvas, box, cover, hero.color, hero.name)
	var deck: Rect2 = hero_decks.slots[hero.index].get_global_rect() if hero_decks.expanded and hero.index < hero_decks.slots.size() \
		else hero_decks.toggle.get_global_rect()
	# End a little below the pile and fade: the card slips under the deck.
	flight.to = Rect2(deck.position + Vector2(0, 14), DeckTray.CARD)
	flight.duration = 0.42
	flight.arc = 70.0
	flight.end_alpha = 0.0
	return flight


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
	var explained := preload("res://scripts/view/glossary.gd").lines(t.text, 2)
	if not explained.is_empty():
		_threat_preview_details.text += "\n\n" + explained
	if not _threat_preview.visible:
		_threat_preview.pivot_offset = Vector2(_threat_preview.size.x, 0)
		preload("res://scripts/view/match_ui.gd").reveal(_threat_preview)
	# Shrink to the new text (a shorter threat follows a longer one).
	_threat_preview.offset_bottom = _threat_preview.offset_top
	_threat_preview.reset_size()
	_threat_preview.reset_size.call_deferred()


func show_location(i: int) -> void:
	_hover_index = i
	if i < 0 or game == null or i >= game.locations.size():
		hide_location(i)
		return
	_threat_preview.hide()
	_tooltip.present(game, game.locations[i])


func hide_location(i: int) -> void:
	if i == _hover_index or i < 0:
		_hover_timer.stop()
		_hover_index = -1
		_hover_is_threat = false
		_tooltip.visible = false
		_threat_preview.hide()
		_threat_preview_art.texture = null
