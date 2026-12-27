extends "res://tests/wip_scene.gd"
## WIP improvements 7-12, 18 and 19 (WipSettings): end-of-turn warning, undo, hero swap, turn frame
## and name plate, match summary, and with the real playback the mission celebration and
## the overflow explanation, each on and off. Off must keep the previous behaviour.
## godot --headless --path . --script res://tests/wip_flow_test.gd
const TvView := preload("res://scripts/tv/controller_view.gd")
const Fake := preload("res://tests/tv_phone.gd")

## As a window; the speech bubble has a test of its own (end_bubble_test).
func _check_end_warning() -> void:
	WipSettings.set_enabled(WipSettings.END_BUBBLE, false)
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
	WipSettings.set_enabled(WipSettings.END_BUBBLE, true)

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

## Ends the active hero's turn; returns the hero before.
func _pass_turn() -> HeroState:
	var hero := g.active_hero()
	g.perform({"kind": "play", "index": 0})
	hud.flights.finish_all()
	g.perform({"kind": "end_turn", "use_location": false})
	return hero

func _in_place(cards: Array) -> bool:
	return cards.all(func(cv: CardView) -> bool:
		return cv.visible and cv.position.is_equal_approx(cv.base_position) and cv.scale.is_equal_approx(Vector2.ONE))

## The banner flies through by itself and the hand changes with it, as one movement.
## For input the new cards lie at their places from the start.
func _check_hero_swap() -> void:
	var swoosh := hud.hand_swoosh
	var hand := hud.hand_view
	var banner := hud.banner
	var time: float = swoosh.studio_profile.swoosh_dauer
	assert(not swoosh.busy() and not hand.offset_transform_enabled)
	var hero := _pass_turn()
	var next := g.active_hero()
	assert(next != hero and banner.visible and banner._actor == next.id and not banner.held)
	# Under the banner the old hand is still in sight, the new one waits beside the screen.
	assert(swoosh.stage == HandSwoosh.Stage.WAIT and swoosh.get_child_count() > 0)
	assert(swoosh.get_children().all(func(cv: CardView) -> bool: return cv.card.owner_id == hero.id))
	assert(hand._cards.size() == next.hand.size() and hand.offset_transform_position.x <= -hand.size.x)
	var drawn: CardView = hand._pending_draws[0]
	assert(not drawn.visible)
	banner._process(TurnBanner.DURATION - TurnBanner.EXIT - 0.05)
	swoosh._process(0.0)
	assert(swoosh.stage == HandSwoosh.Stage.WAIT)
	# It sets off while the banner still flies out: the old hand ahead, the new one behind.
	banner._process(0.06)
	swoosh._process(0.0)
	assert(banner.visible and swoosh.stage == HandSwoosh.Stage.MOVE)
	swoosh._process(time * 0.35)
	assert(swoosh.offset_transform_position.x > 0.0 and swoosh.offset_transform_scale.x < 1.0)
	assert(hand.offset_transform_position.x < 0.0 and hand.offset_transform_visual_only)
	assert(swoosh._new_look.get_shader_parameter("tint") == next.color and float(swoosh._new_look.get_shader_parameter("flash")) > 0.0)
	assert(float(swoosh._new_look.get_shader_parameter("reach")) > 0.0)
	swoosh._process(time)
	assert(not swoosh.busy() and swoosh.get_child_count() == 0 and drawn.visible)
	assert(not hand.offset_transform_enabled and hand.material == null)
	banner._process(TurnBanner.EXIT)
	assert(not banner.visible)
	# A click on the banner sends only the banner away. The next one ends the flight and
	# still plays the card under the pointer, here the one just drawn.
	hud.hand_view.play_pending_draws(true)
	assert(_in_place(hand._cards))
	_pass_turn()
	_click(Vector2(800, 450))
	assert(not banner.visible and swoosh.stage == HandSwoosh.Stage.WAIT)
	await process_frame
	assert(swoosh.stage == HandSwoosh.Stage.MOVE)
	drawn = hand._pending_draws[0]
	var card := drawn.card
	_click(Rect2(drawn.global_position, drawn.size).get_center() + Vector2(0, -40))
	assert(not swoosh.busy() and g.phase == GameController.Phase.HERO_ACTIONS and g.turn.card == card)
	assert(_in_place(hand._cards))
	hud.flights.finish_all()
	# A villain turn in between: one flight, once the last banner leaves.
	assert(g.active_hero() == hero and g.villain_interval == 3)
	g.perform({"kind": "end_turn", "use_location": false})
	while not g.pending.is_empty():
		g.resolve_choice(0)
	assert(banner._actor == g.villain.id and banner._queue.size() == 1 and not banner.held)
	banner._process(TurnBanner.DURATION - 0.01)
	swoosh._process(0.0)
	assert(not banner.leaving() and swoosh.stage == HandSwoosh.Stage.WAIT)
	banner._process(0.02)
	assert(banner._actor == next.id and swoosh.get_children().all(func(cv: CardView) -> bool: return cv.card.owner_id == hero.id))
	banner.finish()
	await process_frame
	assert(swoosh.stage == HandSwoosh.Stage.MOVE)
	# Space during the flight: everything lies still.
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key, true)
	assert(not swoosh.busy() and _in_place(hand._cards))
	# The same hero again (extra master plan): banner, but no change of hands.
	g.turn_started.emit(next.id, next.name)
	g.changed.emit()
	assert(banner.visible and not swoosh.busy() and not swoosh._armed)
	banner.finish()

## Solo mode: all heroes share one hand, so only a villain turn moves it.
func _check_solo_hand() -> void:
	var swoosh := hud.hand_swoosh
	assert(g.solo_mode())
	_pass_turn()
	assert(g.phase == GameController.Phase.HERO_PLAY and hud.banner.visible and hud.banner._actor == "shield")
	assert(not swoosh.busy() and not swoosh._armed and not hud.hand_view.offset_transform_enabled)
	hud.banner.finish()
	g.turn_started.emit(g.villain.id, g.villain.name)
	hud.hand_view.show_hand([], Color.WHITE, "", Callable())
	assert(swoosh.busy() and swoosh.get_child_count() > 0 and not swoosh._arrives)
	g.turn_started.emit("shield", "S.H.I.E.L.D.")
	g.changed.emit()
	assert(swoosh.busy() and swoosh._arrives and hud.hand_view._cards.size() == g.active_hero().hand.size())
	hud.banner.finish()

## Off: as before, a new hero's banner waits for a click and the hand changes at once.
func _check_hand_over_click() -> void:
	WipSettings.set_enabled(WipSettings.HERO_SWAP, false)
	var banner := hud.banner
	var hero := _pass_turn()
	var next := g.active_hero()
	assert(next != hero and banner.visible and banner._actor == next.id and banner.held)
	assert(not hud.hand_swoosh.busy() and not hud.hand_view.offset_transform_enabled)
	banner._process(TurnBanner.DURATION * 3.0)
	assert(banner.visible)
	_click(Vector2(800, 450))
	assert(not banner.visible and hud.hand_view._cards.all(func(cv: CardView) -> bool: return cv.visible))
	# The same hero again (extra master plan) and the villain do not wait.
	banner.announce(next.id, next.name)
	assert(banner.visible and not banner.held)
	banner.finish()
	banner.announce(g.villain.id, g.villain.name)
	assert(not banner.held)
	banner.finish()
	# TV mode: one player steers every hero from the phone, so nothing waits for a
	# click at the PC, and a banner that already waits lets go once the phone pairs.
	var tv: TvView = main._tv.view
	assert(tv.hud == hud and banner.hand_over)
	tv.remote = true
	banner.announce(hero.id, hero.name)
	assert(banner.visible and not banner.held)
	banner.finish()
	tv.remote = false
	banner.announce(next.id, next.name)
	assert(banner.held)
	assert(Fake.new(tv).phone.number == 1)
	assert(tv.remote and not banner.visible and not banner.hand_over)
	main._tv.stop()
	assert(not tv.remote and banner.hand_over)
	# On: nobody waits, at the PC or with a phone.
	WipSettings.set_enabled(WipSettings.HERO_SWAP, true)
	banner.announce(hero.id, hero.name)
	assert(banner.visible and not banner.held)
	banner._process(TurnBanner.DURATION + 0.1)
	assert(not banner.visible)

## Frame and plate are off until asked for, each on its own switch.
func _check_frame_and_plate() -> void:
	var indicator := hud.turn_indicator
	var hero := g.active_hero()
	assert(not indicator.visible and board.screen_margin_top == Hud.TOP_H)
	WipSettings.set_enabled(WipSettings.TURN_FRAME, true)
	assert(indicator.visible and indicator._framed and not indicator._plate.visible)
	assert(board.screen_margin_top == Hud.TOP_H)
	WipSettings.set_enabled(WipSettings.TURN_PLATE, true)
	WipSettings.set_enabled(WipSettings.TURN_FRAME, false)
	await process_frame
	assert(indicator.visible and not indicator._framed and indicator._plate.visible)
	assert(indicator.hero == hero and indicator._name.text == hero.name.to_upper())
	# Headless text layout differs from the rendered one; the plate's height is checked
	# on screenshots, the reserved space here.
	assert(indicator._plate.get_global_rect().position.y >= Hud.TOP_H)
	assert(board.screen_margin_top == Hud.TOP_H + TurnIndicator.PLATE_SPACE)
	_pass_turn()
	assert(indicator.hero == g.active_hero() and indicator.hero != hero)
	WipSettings.set_enabled(WipSettings.TURN_PLATE, false)
	assert(not indicator.visible and board.screen_margin_top == Hud.TOP_H)

func _check_summary() -> void:
	var hero := g.active_hero()
	g.damage_hero(hero, 1)
	g.process()
	while not g.pending.is_empty():
		g.resolve_choice(0)
	g._lose("Testende: alle Orte sind belegt.")
	g.changed.emit()
	await process_frame
	assert(hud._overlay.visible)
	var button := hud._overlay.find_child("TeamDetails", true, false) as Button
	assert(button != null)
	button.pressed.emit()
	await process_frame
	var summary := hud._overlay.find_child("TeamReport", true, false) as Control
	assert(summary.visible and summary.get_child_count() > 0)
	var texts := summary.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	assert(texts.has(hero.name.to_upper()) and texts.has("SCHADEN") and texts.has("STATISTIK"))
	assert(texts.any(func(t: String) -> bool: return t.begins_with(g.missions[0].name)))
	assert(texts.any(func(t: String) -> bool: return t.begins_with("DAUER")))
	var row := texts.find(hero.name.to_upper())
	assert(texts[row + 1] == "1", "The hero's damage follows the name.")
	for text in texts:
		assert(_readable(text), text)
	assert(hud._overlay.find_children("*", "Label", true, false).any(func(l): return "Testende" in l.text))
	# Centred although it grew.
	var panel := hud._overlay.get_global_rect()
	assert(absf(panel.get_center().x - hud._root.size.x * 0.5) < 2.0)
	WipSettings.set_enabled(WipSettings.SUMMARY, false)
	hud._overlay.present(g)
	await process_frame
	await process_frame
	assert(hud._overlay.visible and not hud._overlay.find_child("TeamDetails", true, false))
	WipSettings.set_enabled(WipSettings.SUMMARY, true)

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
	assert(party != null and not g.waiting and g.missions_completed == 1 and party.passive)
	assert(party._name.text == g.missions[0].name.to_upper())
	assert(party._reward.text == MissionRules.reward_text(g, 1) and party._reward.text.begins_with("Der Schurke"))
	# The game goes on below it; the next click closes it.
	assert(not g.get_actions().is_empty())
	_click(Vector2(800, 450))
	assert(party._closing >= 0.0)
	await _settle()
	assert(hud._root.get_node_or_null("MissionCelebration") == null)
	# Off: the mission completes without the celebration.
	WipSettings.set_enabled(WipSettings.MISSION_CELEBRATION, false)
	g.missions[1].progress = 8
	g.perform({"kind": "attack_thug"})
	for frame in 900:
		assert(hud._root.get_node_or_null("MissionCelebration") == null)
		if not g.waiting and not g.flow_open:
			break
		await process_frame
	assert(g.missions_completed == 2 and not g.waiting and not g.flow_open)
	WipSettings.set_enabled(WipSettings.MISSION_CELEBRATION, true)
	# Without "Aktionen ohne Wartezeit" the rules wait until it is closed.
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, false)
	g.locations[hero.location].tokens = [Sym.CIVILIAN]
	g.missions[0].complete = false
	g.missions[0].progress = 8
	g.turn.pool[Sym.HEROIC] = 3
	g.process()
	g.perform({"kind": "rescue"})
	assert(g.waiting)
	for frame in 600:
		party = hud._root.get_node_or_null("MissionCelebration")
		if party != null:
			break
		await process_frame
	assert(party != null and g.waiting and not party.passive)
	_click(Vector2(800, 450))
	await _settle()
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, true)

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


func run() -> void:
	WipSettings.use_defaults()
	for check in [_check_end_warning, _check_undo, _check_hero_swap, _check_hand_over_click,
			_check_frame_and_plate, _check_summary]:
		await _start()
		await check.call()
		await _stop()
	await _start(16, ["captain_america", "iron_man", "hulk"])
	_check_solo_hand()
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
	print("WIP_FLOW_OK")
	quit()
