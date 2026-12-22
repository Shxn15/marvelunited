extends "res://tests/wip_scene.gd"
## WIP "Karten-Feeling" (CardPaper, CardFoil, DrawnCard): paper cards that lean and shimmer,
## the drawn card that turns over in the air, the same sheets in decks, flights and the
## reader. Clicks reach a card that is still in the air, and with the switch off everything
## is the old print again.
## godot --headless --path . --script res://tests/card_feel_test.gd

static var studio_profile := preload("res://design/studio.tres")


func _look(cv: CardView, key: String) -> Variant:
	return cv.paper.material.get_shader_parameter(key)


## A point of the card on the screen, `part` 0 to 1 over what is shown of it now.
func _spot(cv: CardView, part: Vector2) -> Vector2:
	return cv.get_global_transform() * (Vector2(cv.size.x, cv.height_at(cv._expanded)) * part)


## Exactly as it lies in the fan: nothing of a movement is left over.
func _flat(cv: CardView) -> bool:
	var paper := cv.paper
	return cv.arrival == null and paper.visible and paper.turn == 0.0 and paper.lean == Vector2.ZERO and paper.shine == 0.0 \
		and paper.gleam == 0.0 and paper.lift == 0.0 and paper.rim == 0.0 and paper.unfolded == 0.0 \
		and paper.rotation == 0.0 and paper.scale == Vector2.ONE \
		and (paper.position + paper.pivot_offset).is_equal_approx(Vector2(cv.size.x, cv._rest()) * 0.5)


func _run(cv: CardView, seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		cv._process(1.0 / 60.0)


## Lean, rim and shimmer follow the pointer and leave no trace.
func _check_hover() -> void:
	var hand := hud.hand_view
	# The last card: none lies on top of its right edge.
	var cv: CardView = hand._cards.back()
	assert(hand._cards.all(func(card: CardView) -> bool: return card.paper != null and _flat(card)))
	assert(cv.paper.front == ActionArt.front(cv.card) and cv.paper.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(is_equal_approx(_look(cv, "radius"), studio_profile.karten_ecken) and cv._shine == null)
	await _hover(_spot(cv, Vector2(0.5, 0.5)))
	assert(cv.hovering and not hand._cards[0].hovering)
	for i in 30:
		await process_frame
	_run(cv, 1.0)
	assert(is_equal_approx(cv.scale.x, 1.12) and cv.paper.unfolded == 1.0)
	assert(cv.paper.rim > 0.98 and cv.paper.shine > 0.98 and cv.paper.lift == 1.0)
	var most := deg_to_rad(studio_profile.karten_neigung)
	for corner: Vector2 in [Vector2(0.06, 0.06), Vector2(0.94, 0.06), Vector2(0.94, 0.94), Vector2(0.06, 0.94)]:
		await _hover(_spot(cv, corner))
		assert(cv.hovering)
		_run(cv, 1.0)
		assert(signf(cv.paper.lean.x) == signf(corner.x - 0.5) and signf(cv.paper.lean.y) == -signf(corner.y - 0.5))
		assert(cv.paper.lean.abs().x > most * 0.8 and cv.paper.lean.abs().x <= most + 0.0001)
		assert(_look(cv, "lean") == cv.paper.lean)
	await _hover(Vector2(800, 300))
	assert(not cv.hovering)
	for i in 30:
		await process_frame
	_run(cv, 1.5)
	assert(_flat(cv) and not cv.is_processing())
	# The danger of the discard mode is on the rim.
	cv.danger = true
	assert(cv.paper.rim_color == DiscardStage.RED and cv.paper.rim > 0.0)
	cv.danger = false
	assert(_flat(cv))


## Every kind of shimmer works with the same sheet; the profile decides which one is worn.
func _check_foils() -> void:
	var before: String = studio_profile.karten_schimmer_art
	var cv: CardView = hud.hand_view._cards[0]
	assert(CardFoil.KINDS.size() >= 2 and CardFoil.KINDS.has(before))
	for kind: String in CardFoil.KINDS:
		studio_profile.karten_schimmer_art = kind
		studio_profile.emit_changed()
		assert(CardFoil.chosen() == kind and cv.paper.material.shader == CardFoil.KINDS[kind].shader)
		assert("vec3 foil(" in CardFoil.shader().code and "card_paper.gdshaderinc" in CardFoil.shader().code)
		assert(_readable(CardFoil.KINDS[kind].label))
	studio_profile.karten_schimmer_art = "gibt es nicht"
	assert(CardFoil.chosen() == CardFoil.SILK)
	studio_profile.karten_schimmer_art = before
	studio_profile.emit_changed()


## The drawn card: face down out of the deck, turned over shortly before the hand, and
## exactly at rest in the end. Meanwhile it can be clicked.
func _check_draw() -> void:
	var hand := hud.hand_view
	var hero := g.active_hero()
	var before := hero.hand.size()
	hero.draw_cards(2)
	g.process()
	assert(hand._cards.size() == before + 2)
	var first: CardView = hand._cards[before]
	var second: CardView = hand._cards[before + 1]
	assert(first.arrival != null and second.arrival != null and hand._cards.slice(0, before).all(_flat))
	assert(second.arrival.time < first.arrival.time and not hand.dealing(), "one after the other, and nothing waits")
	assert(first.position.is_equal_approx(first.base_position), "the card itself lies at its place")
	var deck: Rect2 = hud.hero_decks.draw_origin(hero.index)
	# The first two frames count little: loading the prints makes them long ones.
	first._process(0.0)
	first._process(0.0)
	var middle: Vector2 = first.get_global_transform() * (first.paper.position + first.paper.pivot_offset)
	assert(middle.distance_to(deck.get_center()) < 1.0 and absf(first.paper.turn) == PI, "out of the deck, face down")
	assert(is_equal_approx(first.paper.scale.x * first.paper.whole.x, deck.size.x))
	assert(not second.paper.visible, "still in the deck")
	var length := first.arrival.duration()
	var flip: float = studio_profile.ziehen_umdrehen
	first._process(length * (1.0 - DrawnCard.SINK) - flip - 0.01)
	assert(absf(first.paper.turn) == PI)
	first._process(0.01 + flip * 0.5)
	assert(is_equal_approx(absf(first.paper.turn), PI * 0.5), "edge-on in the middle of the turn")
	first._process(flip * 0.5 + 0.001)
	assert(first.paper.turn == 0.0 and first.arrival != null and first.paper.gleam > 0.0)
	# Another hand around it (the hero may play now) does not cut the flight off.
	hand.show_hand(hero.hand, hero.color, "Ausspielen", func(_i: int) -> void: pass)
	hero.hand.remove_at(0)
	hand.show_hand(hero.hand, hero.color, "Ausspielen", func(_i: int) -> void: pass)
	var again: CardView = hand._cards[before - 1]
	assert(again != first and again.card == first.card and again.arrival != null and again.arrival.time > length * 0.7)
	again._process(length)
	assert(_flat(again))
	# A click on its place reaches the card in the air.
	var late: CardView = hand._cards[before]
	assert(late.arrival != null and late.card == second.card)
	var hit := []
	hand._callback = func(i: int) -> void: hit.append(i)
	_click(_spot(late, Vector2(0.5, 0.6)))
	assert(hit == [before] and late.arrival != null)
	_run(late, 2.0)
	assert(late.arrival == null and late.paper.turn == 0.0)
	await _hover(Vector2(800, 300))
	# A closed tray gives its handle.
	hud.hero_decks._toggle()
	assert(hud._pile_of(late.card) == hud.hero_decks.toggle.get_global_rect())
	hud.hero_decks._toggle()
	g.process()
	for i in 30:
		await process_frame


## The hand of the next hero: its drawn card sets off when the hand has arrived.
func _check_turn() -> void:
	var hand := hud.hand_view
	g.perform({"kind": "play", "index": 0})
	hud.flights.finish_all()
	g.perform({"kind": "end_turn", "use_location": false})
	assert(hud.hand_swoosh.busy() and hand._pending_draws.size() == 1)
	var drawn: CardView = hand._pending_draws[0]
	assert(not drawn.visible and drawn.arrival == null)
	hud.banner.finish()
	await process_frame
	hud.hand_swoosh._process(0.0)
	hud.hand_swoosh._process(HandSwoosh.studio_profile.swoosh_dauer * (HandSwoosh.DEAL_AT + 0.02))
	assert(drawn.visible and drawn.arrival != null)
	# A press ends the change of hands at once, but not the card in the air.
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key, true)
	assert(not hud.hand_swoosh.busy() and drawn.arrival != null)
	_run(drawn, 2.0)
	assert(_flat(drawn))


## Decks, flights and the reader show the same sheet.
func _check_elsewhere() -> void:
	hud.decision.hide()
	var hero := g.active_hero()
	g.damage_hero(hero, 1)
	g.process()
	assert(g.pending.kind == "discard")
	hud._discard_index(0)
	var flight: FlightLayer.Flight = hud.flights._flights.back()
	assert(flight.paper != null and flight.paper.get_parent() == hud.flights and flight.texture == null)
	assert(flight.paper.front != null and flight.paper.turn == 0.0)
	_fly(flight.duration * 0.5)
	assert(flight.paper.scale.x < 1.0 and flight.paper.visible)
	hud.flights.finish_all()
	await process_frame
	assert(not is_instance_valid(flight.paper))
	var holder := Control.new()
	root.add_child(holder)
	const UI := preload("res://scripts/view/match_ui.gd")
	var shown := UI.print_card(holder, hero.hand[0], Rect2(0, 0, 200, 280), UI.GOLD)
	var paper := shown.get_child(0) as CardPaper
	assert(paper != null and paper.front == ActionArt.front(hero.hand[0]) and paper.whole.x <= 200.0 and paper.whole.y <= 280.5)
	WipSettings.set_enabled(WipSettings.CARD_FEEL, false)
	shown = UI.print_card(holder, hero.hand[0], Rect2(0, 0, 200, 280), UI.GOLD)
	assert(shown.find_children("*", "TextureRect", true, false).any(func(n: TextureRect) -> bool: return n.texture == ActionArt.front(hero.hand[0])))
	WipSettings.set_enabled(WipSettings.CARD_FEEL, true)
	holder.queue_free()


## Off: the framed print, the sweeping foil and the card dealt in face up, as before.
func _check_off() -> void:
	WipSettings.set_enabled(WipSettings.CARD_FEEL, false)
	await process_frame
	var hand := hud.hand_view
	assert(not hand.feel and hand._cards.all(func(cv: CardView) -> bool: return cv.paper == null and not cv.is_processing()))
	var cv: CardView = hand._cards[0]
	cv.mouse_entered.emit()
	assert(cv._shine.visible and cv._shine.material.shader.resource_path.ends_with("hand_foil.gdshader"))
	cv.mouse_exited.emit()
	assert(not cv._shine.visible and not cv.is_processing())
	hand._pending_draws.append(cv)
	hand.play_pending_draws()
	assert(cv.dealing and cv.arrival == null and hand.dealing() and not cv.position.is_equal_approx(cv.base_position))
	hand.play_pending_draws(true)
	assert(not cv.dealing and cv.position.is_equal_approx(cv.base_position))
	# Cards drawn by an effect simply lie there, as before.
	g.active_hero().draw_cards(1)
	g.process()
	assert(hand._cards.all(func(card: CardView) -> bool: return card.visible and not card.dealing))
	WipSettings.set_enabled(WipSettings.CARD_FEEL, true)
	await process_frame
	assert(hand.feel and hand._cards.all(func(card: CardView) -> bool: return card.paper != null and _flat(card)))


func run() -> void:
	WipSettings.use_defaults()
	root.size = Vector2i(1600, 900)
	await _start()
	hud.hand_view.play_pending_draws()
	for card: CardView in hud.hand_view._cards:
		_run(card, 2.0)
	await _hover(Vector2(800, 300))
	for comic in [false, true]:
		WipSettings.set_enabled(WipSettings.FAN, comic)
		for i in 30:
			await process_frame
		if not comic:
			await _check_hover()
	await _check_draw()
	WipSettings.set_enabled(WipSettings.FAN, false)
	_check_foils()
	await _check_turn()
	await _check_elsewhere()
	await _check_off()
	await _stop()
	print("CARD_FEEL_OK")
	quit()
