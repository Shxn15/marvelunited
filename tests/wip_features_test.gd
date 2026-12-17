extends SceneTree
## WIP improvements (WipSettings): switches, saved choice, menus and each improvement
## on and off. Off must keep the previous behaviour.
## godot --headless --path . --script res://tests/wip_features_test.gd

const Fixture := preload("res://tests/base_match.gd")
const WipMenu := preload("res://scripts/view/wip_menu.gd")
const HudText := preload("res://scripts/view/hud_text.gd")
const TEST_PATH := "user://wip_settings_test.cfg"

var main: Node
var hud: Hud
var board: BoardView
var g: GameController


func _initialize() -> void:
	run.call_deferred()


func _click(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion, true)
	for pressed in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = pressed
		button.position = pos
		root.push_input(button, true)


func _start(seed_value := 16) -> void:
	Fixture.prepare(root)
	main = load("res://scenes/main.tscn").instantiate()
	main.animate_turns = false
	main.setup_seed = seed_value
	root.add_child(main)
	hud = main.hud
	board = main.board
	g = main.game
	await process_frame
	await process_frame
	hud.banner.finish()


func _stop() -> void:
	main.queue_free()
	await process_frame


## The bundled HUD typeface carries broken kerning pairs (e.g. "Wä", "aß") that
## tear a line apart. New HUD texts must avoid them.
func _readable(text: String, report := true) -> bool:
	var font: Font = TableStyle.body_font
	for i in text.length() - 1:
		var pair := font.get_string_size(text.substr(i, 2), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		var apart := font.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x \
			+ font.get_string_size(text[i + 1], HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		if absf(pair - apart) > 15.0:
			if report:
				printerr("Broken kerning pair '%s' in: %s" % [text.substr(i, 2), text])
			return false
	return true


func _check_texts() -> void:
	assert(not _readable("Wähle", false), "The kerning check must notice a known broken pair.")
	for feature in WipSettings.FEATURES:
		assert(_readable(feature.label) and _readable(feature.hint))
	var db := ContentDB.new()
	db.load_all()
	for id in db.villains:
		assert(_readable(VillainState.from_dict(db.villains[id], 2).ko_text), id)
	for reward in db.scenario.mission_rewards:
		assert(_readable(str(reward.text).get_slice(": ", 1)))
	assert(_readable("Ein Power-up fürs Finale wird frei.") and _readable("MISSION ERFÜLLT!"))
	assert(_readable("Dormammu verliert den obersten Masterplan."))
	var stage := DiscardStage.new()
	stage.build(Control.new())
	var hero := HeroState.new()
	hero.name = "Black Widow"
	var villain := VillainState.new()
	stage.show_outlook({"hero": hero, "step": 1, "steps": 2, "later": [hero], "knock_out": true}, villain)
	for label in [stage._name, stage._counter, stage._detail, stage._next, stage._warning_text]:
		assert(_readable(label.text), label.text)
	stage.dim.get_parent().free()
	stage.free()


func _check_settings() -> void:
	assert(not WipSettings.persist, "Scripted runs must never write the player's choice.")
	WipSettings.use_defaults()
	for feature in WipSettings.FEATURES:
		assert(WipSettings.enabled(feature.key))
	assert(WipSettings.play_mode() == WipSettings.PLAY_FULL)
	var seen: Array[String] = []
	var listener := func(key: String) -> void: seen.append(key)
	WipSettings.notifier.changed.connect(listener)
	WipSettings.set_enabled(WipSettings.DISCARD, false)
	WipSettings.set_enabled(WipSettings.DISCARD, false)
	assert(not WipSettings.enabled(WipSettings.DISCARD) and seen == [WipSettings.DISCARD])
	WipSettings.set_play_mode(WipSettings.PLAY_FAST)
	assert(WipSettings.play_mode() == WipSettings.PLAY_FAST and WipSettings.enabled(WipSettings.PLAY_ANIMATION))
	WipSettings.set_play_mode(WipSettings.PLAY_OFF)
	assert(not WipSettings.enabled(WipSettings.PLAY_ANIMATION))
	WipSettings.notifier.changed.disconnect(listener)
	# The saved choice survives a restart and ignores unknown values.
	var values := WipSettings.defaults()
	values[WipSettings.UNDO] = false
	values[WipSettings.PLAY_ANIMATION] = WipSettings.PLAY_FAST
	assert(WipSettings.save_values(values, TEST_PATH) == OK)
	var loaded := WipSettings.load_values(TEST_PATH)
	assert(not loaded[WipSettings.UNDO] and loaded[WipSettings.DISCARD])
	assert(loaded[WipSettings.PLAY_ANIMATION] == WipSettings.PLAY_FAST)
	values[WipSettings.PLAY_ANIMATION] = "sideways"
	WipSettings.save_values(values, TEST_PATH)
	assert(WipSettings.load_values(TEST_PATH)[WipSettings.PLAY_ANIMATION] == WipSettings.PLAY_FULL)
	assert(WipSettings.load_values("user://missing_wip.cfg") == WipSettings.defaults())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	WipSettings.use_defaults(false)
	for feature in WipSettings.FEATURES:
		assert(not WipSettings.enabled(feature.key))
	WipSettings.use_defaults()


func _check_menus() -> void:
	var gear: PopupMenu = hud._camera_menu
	var index := gear.get_item_index(60)
	assert(index >= 0 and gear.get_item_text(index) == "WIP-Einstellungen")
	var menu: PopupMenu = gear.get_node("WipMenu")
	# 11 switches, 3 speeds for the play animation, "all on" and "all off".
	assert(menu.item_count == 11 + 3 + 1 + 2)
	WipMenu.press(WipMenu.ID_FEATURE + 2)
	assert(not WipSettings.enabled(WipSettings.COUNTDOWN))
	WipMenu.sync(menu)
	assert(not menu.is_item_checked(menu.get_item_index(WipMenu.ID_FEATURE + 2)))
	WipMenu.press(WipMenu.ID_PLAY + 1)
	WipMenu.sync(menu)
	assert(WipSettings.play_mode() == WipSettings.PLAY_FAST)
	assert(menu.is_item_checked(menu.get_item_index(WipMenu.ID_PLAY + 1)))
	assert(not menu.is_item_checked(menu.get_item_index(WipMenu.ID_PLAY)))
	WipMenu.press(WipMenu.ID_ALL_OFF)
	assert(not WipSettings.enabled(WipSettings.SUMMARY) and WipSettings.play_mode() == WipSettings.PLAY_OFF)
	WipMenu.press(WipMenu.ID_ALL_ON)
	assert(WipSettings.enabled(WipSettings.COUNTDOWN) and WipSettings.play_mode() == WipSettings.PLAY_FULL)
	# The options dialog opens the same switches as a dialog.
	preload("res://scripts/view/game_options.gd").show_settings(hud)
	await process_frame
	var options: AcceptDialog = hud.get_node("GameOptionsDialog")
	var open: Button = options.find_child("WipSettingsButton", true, false)
	open.pressed.emit()
	await process_frame
	var dialog: AcceptDialog = options.get_node("WipSettingsDialog")
	var checks := dialog.find_children("*", "CheckButton", true, false)
	assert(checks.size() == 11)
	var first: CheckButton = checks[0]
	assert(first.button_pressed and first.text.begins_with("1 · "))
	first.button_pressed = false
	assert(not WipSettings.enabled(WipSettings.DISCARD))
	var speeds := dialog.find_children("*", "CheckBox", true, false)
	assert(speeds.size() == 3 and speeds[0].button_pressed and speeds[0].button_group == speeds[2].button_group)
	speeds[2].button_pressed = true
	assert(WipSettings.play_mode() == WipSettings.PLAY_OFF and not speeds[0].button_pressed)
	options.queue_free()
	await process_frame
	WipSettings.use_defaults()


func _discard(hero: HeroState, amount: int) -> void:
	g.damage_hero(hero, amount)
	g.process()
	await process_frame


func _check_discard_stage() -> void:
	var hero := g.active_hero()
	var stage := hud.discard_stage
	while hero.hand.size() < 4:
		hero.hand.append(hero.deck.draw())
	g.process()
	var deck_before := hero.deck.size()
	await _discard(hero, 2)
	assert(g.pending.kind == "discard" and stage.visible and stage.dim.visible)
	assert(not hud._decision.visible and hud.hand_view.danger and hud.hand_view._cards[0].danger)
	assert(stage._counter.text == "ABWURF 1 VON 2" and stage._name.text == hero.name.to_upper())
	assert(not stage._warning.visible and not stage._next.visible)
	# The panel stays clear of a fully raised hand card and its caption.
	assert(stage._panel.get_global_rect().end.y <= hud.hand_view.get_global_rect().position.y)
	var card: CardView = hud.hand_view._cards[1]
	_click(card.get_global_rect().get_center() + Vector2(0, 40))
	await process_frame
	assert(hero.deck.size() == deck_before + 1 and hud.flights.busy())
	assert(stage._counter.text == "ABWURF 2 VON 2")
	var landed: FlightLayer.Flight = hud.flights._flights.front()
	hud.flights.finish_all()
	assert(not hud.flights.busy() and landed.finished)
	g.resolve_choice(0)
	await process_frame
	assert(not stage.visible and not hud.hand_view.danger and not hero.ko)
	# Two cards, two discards: the warning names the villain's K.O. rule.
	var other: HeroState = g.heroes[1]
	while other.hand.size() > 2:
		other.deck.put_bottom(other.hand.pop_back())
	await _discard(other, 2)
	assert(stage.visible and stage._warning.visible and g.villain.ko_text in stage._warning_text.text)
	# Off: the old question panel, no stage, no red hand.
	WipSettings.set_enabled(WipSettings.DISCARD, false)
	await process_frame
	assert(hud._decision.visible and not stage.visible and not hud.hand_view.danger)
	WipSettings.set_enabled(WipSettings.DISCARD, true)
	await process_frame
	assert(stage.visible)
	while not g.pending.is_empty():
		g.resolve_choice(0)
	await process_frame
	assert(not stage.visible)
	# The comic strike names the damage; the hint names a coming K.O.
	main.playback._hero_hit(hero, 2)
	var hits := hud._root.get_children().filter(func(node: Node) -> bool: return node is ComicImpact)
	assert(hits.size() == 1 and hits[0].damage_text == "−2" and hits[0].show_damage)
	var fresh: HeroState = g.heroes.filter(func(h: HeroState) -> bool: return not h.ko and h.hand.size() > 0).front()
	assert(main.playback._knock_out_hint(fresh, fresh.hand.size()).contains("K.O.!"))
	assert(main.playback._knock_out_hint(fresh, fresh.hand.size() - 1).is_empty())
	assert(main.playback._knock_out_hint(g.villain, 9).is_empty())


func _play_card(index: int) -> void:
	var card: CardView = hud.hand_view._cards[index]
	_click(card.get_global_rect().get_center() + Vector2(0, 40))
	await process_frame


func _check_play_animation() -> void:
	assert(g.phase == GameController.Phase.HERO_PLAY and WipSettings.play_mode() == WipSettings.PLAY_FULL)
	var hero := g.active_hero()
	var card: HeroCard = hero.hand[0]
	await _play_card(0)
	assert(g.phase == GameController.Phase.HERO_ACTIONS and g.storyline.back().card == card)
	var number := g.storyline.size()
	var bar := hud.story_bar
	var flights: Array = hud.flights._flights
	var expected := 1 + card.symbols.size() + (1 if card.has_special() else 0)
	assert(flights.size() == expected and bar.landing == number)
	assert(bar.strip_numbered(number).modulate.a == 0.0)
	assert(is_equal_approx(flights[0].duration, 0.45) and flights[0].texture != null)
	for i in card.symbols.size():
		var flight: FlightLayer.Flight = flights[1 + i]
		var icon: TextureRect = hud.dock._icons[card.symbols[i]]
		assert(flight.delay > 0.0 and flight.to == icon.get_global_rect() and flight.from.position.y < 120)
	# Nothing new, nothing flies: a refresh alone starts no flight.
	hud.refresh()
	assert(hud.flights._flights.size() == expected)
	# A click lands every flight and still reaches its target.
	assert(not hud._log_panel.visible)
	_click(bar.log_button.get_global_rect().get_center())
	await process_frame
	assert(not hud.flights.busy() and bar.landing == 0 and bar.strip_numbered(number).modulate.a == 1.0)
	assert(hud._log_panel.visible)
	_click(bar.log_button.get_global_rect().get_center())
	# A face-down card flies with its back.
	var entry: Dictionary = g.storyline.back()
	entry["facedown"] = true
	hud.play_animator.play(entry, {})
	assert(hud.flights._flights[0].texture == null and hud.flights._flights[0].painter.is_valid())
	entry.erase("facedown")
	hud.flights.finish_all()
	# The next hero's card flies, then its symbols and the shared ones of the last card.
	g.perform({"kind": "end_turn", "use_location": false})
	await process_frame
	hud.banner.finish()
	assert(g.phase == GameController.Phase.HERO_PLAY and g.active_hero() != hero)
	WipSettings.set_play_mode(WipSettings.PLAY_FAST)
	var next: HeroCard = g.active_hero().hand[0]
	await _play_card(0)
	expected = 1 + next.symbols.size() + card.symbols.size() + (1 if next.has_special() else 0)
	assert(hud.flights._flights.size() == expected and is_equal_approx(hud.flights._flights[0].duration, 0.30))
	hud.flights.finish_all()
	# Off: the card appears at once, nothing flies.
	await _stop()
	await _start()
	WipSettings.set_play_mode(WipSettings.PLAY_OFF)
	await _play_card(0)
	assert(g.phase == GameController.Phase.HERO_ACTIONS and not hud.flights.busy())
	assert(hud.story_bar.landing == 0 and hud.story_bar.strip_numbered(g.storyline.size()).modulate.a == 1.0)
	WipSettings.use_defaults()


func _check_countdown() -> void:
	var countdown := hud.story_bar.countdown
	assert(countdown.visible and countdown.interval == g.effective_villain_interval() and countdown.played == 0)
	assert(_readable(countdown.tooltip_text))
	await _play_card(0)
	g.perform({"kind": "end_turn", "use_location": false})
	await process_frame
	hud.banner.finish()
	assert(g.hero_cards_since_villain == 1 and countdown.played == 1)
	g.hero_cards_since_villain = g.effective_villain_interval() - 1
	hud.refresh()
	assert(countdown.tooltip_text.contains("kommenden") and _readable(countdown.tooltip_text))
	g.villain_delay = 5
	hud.refresh()
	assert(countdown.interval == g.villain_interval + 5)
	g.villain_delay = 0
	WipSettings.set_enabled(WipSettings.COUNTDOWN, false)
	await process_frame
	assert(not countdown.visible)
	WipSettings.set_enabled(WipSettings.COUNTDOWN, true)
	await process_frame
	assert(countdown.visible)
	g.scenario["training"] = true
	hud.refresh()
	assert(not countdown.visible)
	g.scenario.erase("training")


func _hover(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion, true)
	await process_frame


func _check_hand_preview() -> void:
	assert(g.phase == GameController.Phase.HERO_PLAY)
	var dock := hud.dock
	var index := -1
	for i in g.active_hero().hand.size():
		if Sym.MOVE in g.active_hero().hand[i].symbols:
			index = i
	assert(index >= 0, "Seed 16 starts with a movement card in hand.")
	var card: CardView = hud.hand_view._cards[index]
	await _hover(card.get_global_rect().get_center() + Vector2(0, 50))
	assert(card.hovering and dock._state.text == "VORSCHAU" and not dock._preview_rows.is_empty())
	var preview := PlayPreview.preview(g, index)
	var moves: Array = preview.actions.filter(func(a: Dictionary) -> bool: return a.kind == "move")
	assert(board.preview_actions.size() == preview.actions.size() and not moves.is_empty())
	var lit := board.location_views.filter(func(view: LocationView) -> bool: return view._outline.visible)
	assert(lit.size() == moves.size())
	for move in moves:
		assert(board.location_views[move.to]._outline.visible and board.location_views[move.to]._cost.text == "x%d" % move.cost)
	assert(dock._preview_rows.any(func(row: Control) -> bool: return row.name == "Preview_" + Sym.MOVE))
	# Leaving the card clears the preview.
	await _hover(Vector2(800, 300))
	assert(not card.hovering and dock._preview_rows.is_empty() and dock._state.text == "KARTE WÄHLEN")
	assert(board.preview_actions.is_empty())
	assert(board.location_views.all(func(view: LocationView) -> bool: return not view._outline.visible))
	# Off: hovering shows nothing new.
	WipSettings.set_enabled(WipSettings.HAND_PREVIEW, false)
	await _hover(card.get_global_rect().get_center() + Vector2(0, 50))
	assert(card.hovering and dock._preview_rows.is_empty() and board.preview_actions.is_empty())
	WipSettings.set_enabled(WipSettings.HAND_PREVIEW, true)
	await _hover(Vector2(800, 300))


func _check_target_hints() -> void:
	await _play_card(0)
	hud.flights.finish_all()
	var hero := g.active_hero()
	for sym in hero.tokens:
		hero.tokens[sym] = 0
	for sym in [Sym.MOVE, Sym.ATTACK, Sym.HEROIC, Sym.WILD]:
		g.turn.pool[sym] = 0
	g.turn.pool[Sym.MOVE] = 1
	g.turn.pool[Sym.ATTACK] = 1
	for loc in g.locations:
		loc.tokens.clear()
		loc.threat = null
	g.villain.location = (hero.location + 3) % g.locations.size()
	var next: int = g.neighbors(hero.location)[0]
	g.locations[next].tokens = [Sym.THUG]
	g.process()
	await process_frame
	var view: LocationView = board.location_views[next]
	assert(view._outline.visible and view._cost.visible and view._cost.text == "x1")
	assert(view._rim.albedo_color != Color("#10213a"))
	var others := board.location_views.filter(func(other: LocationView) -> bool: return other != view and other._outline.visible)
	assert(others.is_empty())
	var attack: Button = hud.dock._buttons[Sym.ATTACK]
	assert(attack.disabled and "Erreichbar:" in attack.tooltip_text and g.locations[next].name in attack.tooltip_text)
	assert(_readable(attack.tooltip_text.get_slice("\n", 3)))
	# Moving shows the move targets instead; off shows nothing.
	board.select_move(true)
	assert(view._outline.visible and view._cost.modulate != Color("#ff9d3a"))
	board.select_move(false)
	WipSettings.set_enabled(WipSettings.TARGET_HINTS, false)
	await process_frame
	assert(not view._outline.visible and not "Erreichbar:" in hud.dock._buttons[Sym.ATTACK].tooltip_text)
	WipSettings.set_enabled(WipSettings.TARGET_HINTS, true)
	await process_frame
	assert(view._outline.visible)


func _check_danger() -> void:
	var hero := g.active_hero()
	hero.location = g.villain.location
	g.process()
	await process_frame
	var mark: Node3D = board._danger_marks.get(hero.index)
	assert(mark != null and mark.visible and mark.get_parent() == board.hero_pucks[hero.index])
	assert((mark.get_child(0) as Sprite3D).texture == board.DANGER_ICONS.bam)
	assert((mark.get_child(1) as Label3D).text == "−1")
	var text := HudText.danger_text(g, hero.location)
	assert(text.contains("GEFAHR") and text.contains(hero.name) and _readable(text.get_slice("\n", 2)))
	hud.show_location(hero.location)
	assert(hud._tooltip_text.text.contains("GEFAHR"))
	hud.hide_location(hero.location)
	# Away from the villain the warning disappears; off shows none.
	hero.location = (g.villain.location + 3) % g.locations.size()
	for other in g.heroes:
		other.location = hero.location
	g.locations[hero.location].threat = null
	g.process()
	await process_frame
	assert(not mark.visible)
	hero.location = g.villain.location
	WipSettings.set_enabled(WipSettings.DANGER, false)
	await process_frame
	assert(not mark.visible and HudText.danger_text(g, hero.location).is_empty())
	WipSettings.set_enabled(WipSettings.DANGER, true)
	await process_frame
	assert(mark.visible)


func _end_button() -> Button:
	return hud._end_actions.get_child(-1)


func _check_end_warning() -> void:
	await _play_card(0)
	hud.flights.finish_all()
	var hero := g.active_hero()
	hero.tokens[Sym.MOVE] = 1
	g.process()
	await process_frame
	_click(_end_button().get_global_rect().get_center())
	await process_frame
	var dialog: ConfirmationDialog = hud.get_node_or_null("EndTurnWarning")
	assert(dialog != null and dialog.visible and g.active_hero() == hero)
	assert(dialog.dialog_text.begins_with("Noch ") and "trotzdem beenden?" in dialog.dialog_text)
	assert(Sym.label(Sym.MOVE) in dialog.dialog_text)
	for line in dialog.dialog_text.split("\n"):
		assert(_readable(line))
	# "Weiterspielen" keeps the turn; "Zug beenden" ends it.
	dialog.get_cancel_button().pressed.emit()
	await process_frame
	assert(g.active_hero() == hero and g.phase == GameController.Phase.HERO_ACTIONS)
	assert(not is_instance_valid(dialog) or dialog.is_queued_for_deletion())
	_click(_end_button().get_global_rect().get_center())
	await process_frame
	dialog = hud.get_node("EndTurnWarning")
	dialog.get_ok_button().pressed.emit()
	await process_frame
	hud.banner.finish()
	assert(g.active_hero() != hero)
	# Nothing left: the turn ends at once. Off: no question either.
	await _play_card(0)
	hud.flights.finish_all()
	for sym in [Sym.MOVE, Sym.ATTACK, Sym.HEROIC, Sym.WILD]:
		g.turn.pool[sym] = 0
		g.active_hero().tokens[sym] = 0
	g.turn.special_used = true
	g.process()
	await process_frame
	var second := g.active_hero()
	_click(_end_button().get_global_rect().get_center())
	await process_frame
	hud.banner.finish()
	assert(hud.get_node_or_null("EndTurnWarning") == null and g.active_hero() != second)
	await _play_card(0)
	hud.flights.finish_all()
	g.active_hero().tokens[Sym.MOVE] = 1
	g.process()
	await process_frame
	var third := g.active_hero()
	WipSettings.set_enabled(WipSettings.END_WARNING, false)
	await process_frame
	_click(_end_button().get_global_rect().get_center())
	await process_frame
	assert(hud.get_node_or_null("EndTurnWarning") == null and g.active_hero() != third)
	WipSettings.set_enabled(WipSettings.END_WARNING, true)


func _undo_button() -> Button:
	return hud._end_actions.get_node_or_null("UndoButton")


func _ctrl_z() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_Z
	key.ctrl_pressed = true
	key.pressed = true
	root.push_input(key, true)
	await process_frame


func _check_undo() -> void:
	assert(g.undo_enabled)
	var hero := g.active_hero()
	var origin := hero.location
	var card: HeroCard = hero.hand[0]
	await _play_card(0)
	hud.flights.finish_all()
	hero.tokens[Sym.MOVE] = 1
	g.process()
	await process_frame
	assert(_undo_button() != null and not _undo_button().disabled)
	var move: Dictionary = g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == "move").front()
	g.perform(move)
	await process_frame
	assert(hero.location == move.to)
	var pucks: Array = board.hero_pucks.duplicate()
	_click(_undo_button().get_global_rect().get_center())
	await process_frame
	assert(hero.location == origin and g.phase == GameController.Phase.HERO_ACTIONS and board.hero_pucks == pucks)
	await _ctrl_z()
	assert(g.phase == GameController.Phase.HERO_PLAY and hero.hand.has(card) and _undo_button() == null)
	assert(hud.hand_view._cards.size() == hero.hand.size())
	# Something new came out: the button stays, locked, and says why.
	await _play_card(0)
	hud.flights.finish_all()
	hero.draw_cards(1)
	g.process()
	await process_frame
	assert(_undo_button().disabled and "Karte wurde gezogen" in _undo_button().tooltip_text)
	assert(_readable(_undo_button().tooltip_text))
	await _ctrl_z()
	assert(g.phase == GameController.Phase.HERO_ACTIONS)
	# Off: no snapshots, no button, Ctrl+Z does nothing.
	WipSettings.set_enabled(WipSettings.UNDO, false)
	await process_frame
	assert(not g.undo_enabled and g.undo_stack.is_empty() and _undo_button() == null)
	g.perform({"kind": "end_turn", "use_location": false})
	await process_frame
	hud.banner.finish()
	await _play_card(0)
	assert(g.undo_stack.is_empty())
	WipSettings.set_enabled(WipSettings.UNDO, true)


## A match with the real playback (paced), like the game; time runs faster.
func _start_paced(villain := "ultron") -> void:
	Fixture.prepare(root)
	root.get_node("ReleaseSession").restart_villain = villain
	main = load("res://scenes/main.tscn").instantiate()
	main.setup_seed = 16
	root.add_child(main)
	hud = main.hud
	board = main.board
	g = main.game
	await _settle()


func _settle() -> void:
	for frame in 900:
		if not g.waiting:
			break
		await process_frame
	assert(not g.waiting)
	hud.banner.finish()


func _check_celebration() -> void:
	var hero := g.active_hero()
	g.perform({"kind": "play", "index": 1})
	await _settle()
	hero.tokens[Sym.HEROIC] = 2
	hero.tokens[Sym.ATTACK] = 2
	g.locations[hero.location].tokens = [Sym.CIVILIAN, Sym.THUG]
	g.missions[0].progress = 8
	g.process()
	g.perform({"kind": "rescue"})
	var party: MissionCelebration = null
	for frame in 600:
		party = hud._root.get_node_or_null("MissionCelebration")
		if party != null:
			break
		await process_frame
	assert(party != null and g.waiting and g.missions_completed == 1)
	assert(party._name.text == g.missions[0].name.to_upper())
	assert(party._reward.text == MissionRules.reward_text(g, 1) and party._reward.text.begins_with("Der Schurke"))
	_click(Vector2(800, 450))
	await _settle()
	assert(hud._root.get_node_or_null("MissionCelebration") == null)
	# Off: the mission completes without the celebration.
	WipSettings.set_enabled(WipSettings.MISSION_CELEBRATION, false)
	g.missions[1].progress = 8
	g.perform({"kind": "attack_thug"})
	for frame in 900:
		assert(hud._root.get_node_or_null("MissionCelebration") == null)
		if not g.waiting:
			break
		await process_frame
	assert(g.missions_completed == 2 and not g.waiting)
	WipSettings.set_enabled(WipSettings.MISSION_CELEBRATION, true)


func _check_turn_indicator() -> void:
	var indicator := hud.turn_indicator
	var hero := g.active_hero()
	assert(indicator.visible and indicator.hero == hero and indicator._name.text == hero.name.to_upper())
	assert(indicator._plate.get_global_rect().position.y >= Hud.TOP_H)
	assert(board.screen_margin_top == Hud.TOP_H + TurnIndicator.PLATE_SPACE)
	# Headless text layout differs from the rendered one; the plate's height is checked
	# on screenshots, the reserved space here.
	await _play_card(0)
	hud.flights.finish_all()
	g.perform({"kind": "end_turn", "use_location": false})
	await process_frame
	# The next hero at the same computer: the banner waits for a click.
	var banner := hud.banner
	var next := g.active_hero()
	assert(next != hero and banner.visible and banner._actor == next.id and banner.held)
	banner._process(TurnBanner.DURATION * 3.0)
	assert(banner.visible)
	_click(Vector2(800, 450))
	assert(not banner.visible and indicator.hero == next)
	# The same hero again (extra master plan) and the villain do not wait.
	banner.announce(next.id, next.name)
	assert(banner.visible and not banner.held)
	banner.finish()
	banner.announce(g.villain.id, g.villain.name)
	assert(not banner.held)
	banner.finish()
	# Off: no frame or plate, and a new hero's banner goes by itself.
	WipSettings.set_enabled(WipSettings.TURN_INDICATOR, false)
	await process_frame
	assert(not indicator.visible and board.screen_margin_top == Hud.TOP_H)
	banner.announce(hero.id, hero.name)
	assert(banner.visible and not banner.held)
	banner._process(TurnBanner.DURATION + 0.1)
	assert(not banner.visible)
	WipSettings.set_enabled(WipSettings.TURN_INDICATOR, true)
	await process_frame
	assert(indicator.visible)


func _callout() -> OverflowCallout:
	for child in hud._root.get_children():
		if child is OverflowCallout:
			return child
	return null


## Overflow at the active hero's full location: Ultron moves the marker on clockwise,
## Red Skull's overflow has a consequence of its own.
func _check_overflow(clockwise: bool) -> void:
	var index := g.active_hero().location
	var loc: LocationState = g.locations[index]
	while loc.tokens.size() < loc.slots - loc.blocked_slots:
		loc.tokens.append(Sym.THUG)
	g.process()
	await process_frame
	var tile: LocationView = board.location_views[index]
	g.place_token(index, Sym.CIVILIAN)
	var callout: OverflowCallout = null
	for frame in 600:
		callout = _callout()
		if callout != null:
			break
		await process_frame
	assert(callout != null and g.waiting and callout.TEXT == "KEIN PLATZ MEHR – ÜBERLAUF")
	if clockwise:
		assert(callout.consequence.contains("wandert im Uhrzeigersinn weiter"))
	else:
		assert(callout.consequence == g.villain.overflow_text)
	assert(_readable(callout.TEXT) and _readable(callout.consequence))
	assert(tile._glows[0].visible and tile._glows[0].material_override.get_shader_parameter("tint") == OverflowCallout.RED)
	await _settle()
	assert(not tile._glows[0].visible or tile._glows[0].material_override.get_shader_parameter("tint") != OverflowCallout.RED)
	# Off: the old "VOLL" and orange outline, no callout.
	WipSettings.set_enabled(WipSettings.OVERFLOW, false)
	while loc.tokens.size() < loc.slots - loc.blocked_slots:
		loc.tokens.append(Sym.THUG)
	g.place_token(index, Sym.CIVILIAN)
	for frame in 900:
		assert(_callout() == null)
		if not g.waiting:
			break
		await process_frame
	WipSettings.set_enabled(WipSettings.OVERFLOW, true)


func _check_summary() -> void:
	var hero := g.active_hero()
	g.damage_hero(hero, 1)
	g.process()
	while not g.pending.is_empty():
		g.resolve_choice(0)
	g._lose("Testende: alle Orte sind belegt.")
	g.changed.emit()
	await process_frame
	assert(hud._overlay.visible and hud._summary_box.visible and hud._summary_box.get_child_count() > 0)
	var texts := hud._summary_box.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	assert(texts.has(hero.name.to_upper()) and texts.has("SCHADEN") and texts.has("STATISTIK"))
	assert(texts.any(func(t: String) -> bool: return t.begins_with(g.missions[0].name)))
	assert(texts.any(func(t: String) -> bool: return t.begins_with("DAUER")))
	var row := texts.find(hero.name.to_upper())
	assert(texts[row + 1] == "1", "The hero's damage follows the name.")
	for text in texts:
		assert(_readable(text), text)
	assert(hud._overlay_label.text.contains("Testende"))
	# Centred although it grew.
	var panel := hud._overlay.get_global_rect()
	assert(absf(panel.get_center().x - hud._root.size.x * 0.5) < 2.0)
	WipSettings.set_enabled(WipSettings.SUMMARY, false)
	await process_frame
	assert(hud._overlay.visible and not hud._summary_box.visible)
	WipSettings.set_enabled(WipSettings.SUMMARY, true)


func run() -> void:
	_check_settings()
	_check_texts()
	await _start()
	await _check_menus()
	await _check_discard_stage()
	await _stop()
	await _start()
	await _check_play_animation()
	await _stop()
	await _start()
	await _check_countdown()
	await _stop()
	await _start()
	await _check_hand_preview()
	await _stop()
	await _start()
	await _check_target_hints()
	await _stop()
	await _start()
	await _check_danger()
	await _stop()
	await _start()
	await _check_end_warning()
	await _stop()
	await _start()
	await _check_undo()
	await _stop()
	await _start()
	await _check_turn_indicator()
	await _stop()
	await _start()
	await _check_summary()
	await _stop()
	Engine.time_scale = 15
	await _start_paced()
	await _check_celebration()
	await _stop()
	await _start_paced()
	await _check_overflow(true)
	await _stop()
	await _start_paced("red_skull")
	await _check_overflow(false)
	await _stop()
	Engine.time_scale = 1
	print("WIP_FEATURES_OK")
	quit()
