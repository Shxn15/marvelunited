extends "res://tests/wip_scene.gd"
## WIP improvements 0-6 (WipSettings): switches, saved choice, menus, discard mode,
## play animation, countdown, hand preview, target hints and danger, each on and off.
## Off must keep the previous behaviour.
## godot --headless --path . --script res://tests/wip_features_test.gd

const TEST_PATH := "user://wip_settings_test.cfg"

func _check_texts() -> void:
	# The font file tears these apart; TableStyle switches that off for every font of the game.
	for word in ["Wähle", "nächsten", "anschließend", "zurück", "Türen", "größer"]:
		assert(_readable(word), word)
	for feature: Dictionary in WipSettings.FEATURES + WipSettings.FEEL:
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
	for feature: Dictionary in WipSettings.FEATURES + WipSettings.FEEL:
		assert(WipSettings.enabled(feature.key) == (feature.key not in WipSettings.OPT_IN))
	assert(WipSettings.OPT_IN == [WipSettings.FAN, WipSettings.TURN_FRAME, WipSettings.TURN_PLATE, WipSettings.MODEL_PAWNS])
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
	# A choice saved before the turn indicator was split up must not bring back the
	# frame, the plate or the hand-over click.
	var old_choice := ConfigFile.new()
	old_choice.set_value(WipSettings.SECTION, "turn_indicator", true)
	old_choice.set_value(WipSettings.SECTION, WipSettings.UNDO, false)
	assert(old_choice.save(TEST_PATH) == OK)
	loaded = WipSettings.load_values(TEST_PATH)
	assert(not loaded[WipSettings.TURN_FRAME] and not loaded[WipSettings.TURN_PLATE] and loaded[WipSettings.HERO_SWAP])
	assert(not loaded[WipSettings.UNDO] and not loaded.has("turn_indicator"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	WipSettings.use_defaults(false)
	for feature: Dictionary in WipSettings.FEATURES + WipSettings.FEEL:
		assert(not WipSettings.enabled(feature.key))
	WipSettings.use_defaults()

func _check_menus() -> void:
	# The play aids page of the settings switches the same values.
	var screen: Control = preload("res://scripts/view/game_options.gd").show_settings(hud, hud, 4)
	await process_frame
	assert(screen.tab_index == 4)
	var switches := screen.find_children("Aid_*", "Button", true, false)
	assert(switches.size() == WipSettings.FEATURES.size() - 1)
	assert(not hud.hand_view.comic)
	var fan: Button = screen.find_child("Aid_" + WipSettings.FAN, true, false)
	fan.button_pressed = true
	assert(hud.hand_view.comic and hud.hand_view._cards.all(func(c): return c.comic))
	fan.button_pressed = false
	assert(not hud.hand_view.comic)
	var countdown: Button = screen.find_child("Aid_" + WipSettings.COUNTDOWN, true, false)
	countdown.button_pressed = false
	assert(not WipSettings.enabled(WipSettings.COUNTDOWN))
	var speeds := screen.find_children("Speed*", "Button", true, false)
	assert(speeds.size() == 3 and speeds[0].button_pressed)
	speeds[1].pressed.emit()
	assert(WipSettings.play_mode() == WipSettings.PLAY_FAST)
	(screen.find_child("AllOff", true, false) as Button).pressed.emit()
	assert(not WipSettings.enabled(WipSettings.SUMMARY) and WipSettings.play_mode() == WipSettings.PLAY_OFF)
	assert(not countdown.button_pressed and not speeds[0].button_pressed)
	(screen.find_child("AllOn", true, false) as Button).pressed.emit()
	assert(WipSettings.enabled(WipSettings.COUNTDOWN) and WipSettings.play_mode() == WipSettings.PLAY_FULL)
	assert(countdown.button_pressed and speeds[0].button_pressed)
	# The feel of cards, figures and actions has its own page; its "ALLE AUS" stays there.
	screen.open_tab(5)
	await process_frame
	switches = screen.find_children("Aid_*", "Button", true, false)
	assert(switches.size() == WipSettings.FEEL.size())
	for s: Button in switches:
		assert(s.button_pressed == (str(s.name).trim_prefix("Aid_") not in WipSettings.OPT_IN))
	assert(g.flowing == main.animate_turns)
	(screen.find_child("AllOff", true, false) as Button).pressed.emit()
	for feature: Dictionary in WipSettings.FEEL:
		assert(not WipSettings.enabled(feature.key))
	assert(WipSettings.enabled(WipSettings.COUNTDOWN) and WipSettings.play_mode() == WipSettings.PLAY_FULL)
	switches[0].button_pressed = true
	assert(WipSettings.enabled(WipSettings.FEEL[0].key))
	screen.queue_free()
	await process_frame
	WipSettings.use_defaults()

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
	# The strike names the damage, in light or in ink; the hint names a coming K.O.
	main.playback._hero_hit(hero, 2)
	var lights := board.get_children().filter(func(node: Node) -> bool: return node is HoloHit)
	assert(lights.size() == 1 and lights[0].damage_text == "−2")
	WipSettings.set_enabled(WipSettings.HOLO_HIT, false)
	main.playback._hero_hit(hero, 2)
	WipSettings.set_enabled(WipSettings.HOLO_HIT, true)
	var hits := hud._root.get_children().filter(func(node: Node) -> bool: return node is ComicImpact)
	assert(hits.size() == 1 and hits[0].damage_text == "−2" and hits[0].show_damage)
	var fresh: HeroState = g.heroes.filter(func(h: HeroState) -> bool: return not h.ko and h.hand.size() > 0).front()
	assert(main.playback._knock_out_hint(fresh, fresh.hand.size()).contains("K.O.!"))
	assert(main.playback._knock_out_hint(fresh, fresh.hand.size() - 1).is_empty())
	assert(main.playback._knock_out_hint(g.villain, 9).is_empty())

## The straight flight, with STORY_PLAY off (story_play_test looks at the new one).
func _check_play_animation() -> void:
	WipSettings.set_enabled(WipSettings.STORY_PLAY, false)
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
	assert(is_equal_approx(flights[0].duration, 0.45) and flights[0].paper.front == ActionArt.front(card) and flights[0].paper.turn == 0.0)
	for i in card.symbols.size():
		var flight: FlightLayer.Flight = flights[1 + i]
		var icon: TextureRect = hud.dock._icons[card.symbols[i]]
		assert(flight.delay > 0.0 and flight.to == icon.get_global_rect() and flight.from.position.y < 120)
	# Nothing new, nothing flies: a refresh alone starts no flight.
	hud.refresh()
	assert(hud.flights._flights.size() == expected)
	# The flights go on next to a click. Without "Aktionen ohne Wartezeit" the click lands
	# every one of them, and it still reaches its target.
	assert(not hud._log_panel.visible)
	_click(bar.log_button.get_global_rect().get_center())
	await process_frame
	assert(hud.flights._flights.size() == expected and bar.landing == number and hud._log_panel.visible)
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, false)
	_click(bar.log_button.get_global_rect().get_center())
	await process_frame
	assert(not hud.flights.busy() and bar.landing == 0 and bar.strip_numbered(number).modulate.a == 1.0)
	assert(not hud._log_panel.visible)
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, true)
	# A face-down card flies with its back, as a sheet of paper or as a plain picture.
	var entry: Dictionary = g.storyline.back()
	for paper in [true, false]:
		WipSettings.set_enabled(WipSettings.CARD_FEEL, paper)
		entry["facedown"] = true
		hud.play_animator.play(entry, {})
		var hidden: FlightLayer.Flight = hud.flights._flights[0]
		assert(hidden.paper.turn == PI if paper else hidden.texture == null and hidden.painter.is_valid())
		entry.erase("facedown")
		hud.flights.finish_all()
		hud.play_animator.play(entry, {})
		assert((hud.flights._flights[0].texture == null) == paper)
		hud.flights.finish_all()
	WipSettings.set_enabled(WipSettings.CARD_FEEL, true)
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
	WipSettings.set_enabled(WipSettings.STORY_PLAY, true)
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

func _check_hand_preview() -> void:
	assert(g.phase == GameController.Phase.HERO_PLAY)
	var dock := hud.dock
	var index := -1
	for i in g.active_hero().hand.size():
		if Sym.MOVE in g.active_hero().hand[i].symbols:
			index = i
	assert(index >= 0, "Seed 16 starts with a movement card in hand.")
	var card: CardView = hud.hand_view._cards[index]
	# In the middle of the part that shows above the edge of the screen.
	var spot := card.get_global_transform() * Vector2(card.size.x * 0.5, CardView.REST_HEIGHT * 0.5)
	await _hover(spot)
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
	await _hover(spot)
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
	# Another hero takes this place in the middle of the match (Deadpool, Magik, Gauntlet): the
	# warning stands above the new figure.
	var id := hero.id
	for other: String in ["captain_america", id]:
		hero.id = other
		g.process()
		await process_frame
		mark = board._danger_marks.get(hero.index)
		assert(mark.visible and mark.get_parent() == board.hero_pucks[hero.index])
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


func run() -> void:
	_check_settings()
	_check_texts()
	await _start()
	await _check_menus()
	await _check_discard_stage()
	await _stop()
	for check in [_check_play_animation, _check_countdown, _check_hand_preview, _check_target_hints, _check_danger]:
		await _start()
		await check.call()
		await _stop()
	print("WIP_FEATURES_OK")
	quit()
