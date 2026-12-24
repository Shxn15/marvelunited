extends "res://tests/wip_scene.gd"
## WIP "Ausspielen mit Schwung": the played card starts as it was held, draws back, flies in
## an arc, turns once and becomes the storyline card exactly on its edge, lands in its place,
## and everything around it is still again afterwards. Never waits, never blocks a click.

const STEP := 0.004
var hand: HandView
var bar: StorylineBar
var flights: FlightLayer


func run() -> void:
	root.size = Vector2i(1600, 900)
	Engine.time_scale = 30
	await _start_paced()
	_find()
	await _hand_lies_still()
	await _check_course()
	await _check_landing()
	await _check_click_ahead()
	await _check_full_row()
	await _check_facedown_and_random()
	await _check_undo()
	await _check_modes()
	await _stop()
	print("STORY_PLAY_OK")
	quit()


func _find() -> void:
	hand = hud.hand_view
	bar = hud.story_bar
	flights = hud.flights


## The new hand has swept in; until then it does not answer the pointer.
func _hand_lies_still() -> void:
	while hud.hand_swoosh.busy() or hand._cards.any(func(card: CardView) -> bool: return card.arrival != null):
		await process_frame
	Engine.time_scale = 1


## Nothing moves on its own: the test turns the clock.
func _freeze(on: bool) -> void:
	flights.set_process(not on)


## Raises a card, clicks it and returns its flight; the clock stands still.
func _play(index := 0) -> FlightLayer.Flight:
	var at := await _raise(hand._cards[index])
	_freeze(true)
	var before := g.storyline.size()
	_click(at)
	assert(g.storyline.size() == before + 1 and g.phase == GameController.Phase.HERO_ACTIONS)
	return flights._flights[0]


func _raise(card: CardView) -> Vector2:
	var at := card.get_global_transform() * Vector2(card.size.x * 0.5, 90)
	await _hover(at)
	assert(card.hovering)
	while card.scale.x < 1.12 or (card.paper != null and card.paper.rim < 0.95):
		await process_frame
	return at


func _at_rest() -> void:
	assert(bar.landing == 0)
	for strip: StoryStrip in bar.cards.get_children():
		assert(strip.position.is_equal_approx(bar._place_of(strip)) and strip.modulate.a == 1.0)
		assert(is_zero_approx(strip.rotation) and strip.scale.is_equal_approx(Vector2.ONE))


## From the hand to the storyline in fine steps.
func _check_course() -> void:
	assert(not flights.busy())
	var card: CardView = hand._cards[0]
	await _raise(card)
	var held := card.paper.get_global_transform() * card.paper.pivot_offset
	var front := card.paper.front
	var number := g.storyline.size() + 1
	var flight := await _play(0)
	var paper: PlayedCard = flight.paper
	var values := PlayedCard.studio_profile
	assert(is_equal_approx(flight.duration, values.ausspielen_dauer) and flight.duration + values.nachbarn_ruckeln_dauer <= 0.501)
	# It starts as the card in the hand was: same place, size, lean and light.
	assert(paper.visible and (paper.position + paper.pivot_offset).distance_to(held) < 0.6)
	assert(is_equal_approx(paper.scale.x, card.scale.x) and is_zero_approx(paper.rotation) and is_zero_approx(paper.turn))
	assert(paper.lean.is_equal_approx(card.paper.lean) and paper.rim > 0.8 and paper.front == front)
	var strip := bar.strip_numbered(number)
	var goal := strip.get_global_transform() * (PlayedCard.PLACE * 0.5)
	assert(bar.landing == number and strip.modulate.a == 0.0)
	var pulled := 0.0
	var bulge := 0.0
	var high := INF
	var changes := 0
	var last_turn := 0.0
	var seconds := 0.0
	while seconds < flight.duration:
		seconds = minf(seconds + STEP, flight.duration)
		var was := paper.front
		paper.fly(seconds, flight.duration)
		var middle := paper.position + paper.pivot_offset
		pulled = maxf(pulled, middle.distance_to(goal) - held.distance_to(goal))
		if seconds > values.ausholen_dauer + 0.04:
			var height := paper.whole.y * paper.scale.y
			assert(height < high)
			high = height
			# The arc goes up and over, never below the straight line.
			var across := (goal - held).orthogonal().normalized()
			bulge = maxf(bulge, (middle - held).dot(across * -signf(across.y)))
		if paper.front != was:
			# Between two steps the card has passed its edge: the back before, the front after.
			changes += 1
			assert(cos(last_turn) < 0.0 and cos(last_turn) > -0.2 and cos(paper.turn) >= -0.001 and cos(paper.turn) < 0.2)
		last_turn = paper.turn
	assert(pulled > 15.0 and pulled < 40.0 and bulge > 90.0 and changes == 1)
	# Once around, and exactly in its place.
	assert(is_equal_approx(absf(paper.turn), TAU) and paper.whole == PlayedCard.PLACE)
	assert((paper.position + paper.pivot_offset).distance_to(goal) < 0.01 and is_zero_approx(paper.rotation))
	assert(is_equal_approx(paper.scale.x, strip.get_global_transform().get_scale().x))
	assert(paper.lean.length() < 0.001 and is_zero_approx(paper.shade) and is_zero_approx(paper.lift))


## The thud: the card shows, the neighbours jump and come to rest, the table shakes a little.
func _check_landing() -> void:
	var paper := flights._flights[0].paper
	var strip: StoryStrip = bar.cards.get_child(-1)
	var beside: StoryStrip = bar.cards.get_child(-2)
	board.lens.clear()
	# A slow clock: one long frame of a busy machine must not skip the whole jump.
	Engine.time_scale = 0.15
	_fly(1.0)
	assert(paper not in flights._flights.map(func(f: FlightLayer.Flight) -> CardPaper: return f.paper))
	assert(strip.modulate.a == 1.0 and board.lens._jolt > 0.0 and board.lens._jolt < 0.1)
	await process_frame
	assert(not is_instance_valid(paper))
	var jumped := 0.0
	for i in 600:
		await process_frame
		jumped = maxf(jumped, beside.position.distance_to(bar._place_of(beside)))
		if i > 20 and jumped > 0.0 and beside.position == bar._place_of(beside):
			break
	Engine.time_scale = 1.0
	assert(jumped > 5.0)
	for i in 20:
		await process_frame
	_at_rest()
	flights.finish_all()
	_freeze(false)


## The next action goes while the card is still in the air, and does not disturb it.
func _check_click_ahead() -> void:
	await _next_turn()
	var flight := await _play(0)
	# The frame in which a print is loaded is a long one. It does not swallow the start.
	flights._process(0.3)
	assert(flight.elapsed > 0.0 and flight.elapsed <= FlightLayer.FIRST)
	_fly(0.1)
	assert(flight.elapsed > 0.1 and not g.waiting)
	var action: Dictionary = g.get_actions()[0]
	var done := g.journal.size()
	g.perform(action)
	assert(g.journal.size() == done + 1 and not flight.finished and bar.landing == g.storyline.size())
	# Turning the pages of the history does not stop it either.
	bar.page(-1)
	bar._rebuild()
	_fly(1.0)
	assert(flight.finished)
	await _rest()


func _rest() -> void:
	flights.finish_all()
	_freeze(false)
	for i in 40:
		await process_frame
	_at_rest()


func _next_turn() -> void:
	Engine.time_scale = 30
	await _settle()
	g.perform({"kind": "end_turn", "use_location": false})
	await _settle()
	while not g.pending.is_empty():
		g.resolve_choice(0)
		await _settle()
	hud.flights.finish_all()
	assert(g.phase == GameController.Phase.HERO_PLAY)
	await _hand_lies_still()


## A full history moves up in sight and makes room.
func _check_full_row() -> void:
	while g.storyline.size() < bar._slots:
		await _next_turn()
		await _play(0)
		await _rest()
	await _next_turn()
	var entries := g.storyline.size()
	if entries < bar._slots:
		await _play(0)
		await _rest()
		await _next_turn()
	assert(g.storyline.size() >= bar._slots)
	await _play(0)
	var first: StoryStrip = bar.cards.get_child(0)
	assert(first.position.x > bar._place_of(first).x + 100.0)
	for i in 60:
		await process_frame
	assert(first.position.is_equal_approx(bar._place_of(first)))
	_fly(1.0)
	await _rest()


## Played face down it never shows its front, and without a click it starts in the fan.
func _check_facedown_and_random() -> void:
	var entry: Dictionary = g.storyline.back()
	entry["facedown"] = true
	hud.play_animator.play(entry, {})
	_freeze(true)
	var flight: FlightLayer.Flight = flights._flights[0]
	var paper: PlayedCard = flight.paper
	assert(paper.front == null and hand.get_global_rect().grow(40).has_point(paper.position + paper.pivot_offset))
	for i in 100:
		paper.fly(flight.duration * i / 99.0, flight.duration)
		assert(paper.front == null or paper.whole == PlayedCard.PLACE)
	assert(paper.front != null)
	entry.erase("facedown")
	await _rest()


## Taking the card back while it flies leaves nothing behind.
func _check_undo() -> void:
	await _next_turn()
	var before := g.storyline.size()
	await _play(0)
	_fly(0.12)
	assert(flights.busy() and TurnUndo.can_undo(g))
	hud.undo_last()
	assert(g.storyline.size() == before and not flights.busy() and g.phase == GameController.Phase.HERO_PLAY)
	await _rest()


func _check_modes() -> void:
	# Without the paper cards of "Karten-Feeling" it flies all the same.
	WipSettings.set_enabled(WipSettings.CARD_FEEL, false)
	await process_frame
	assert((await _play(0)).paper is PlayedCard)
	await _rest()
	WipSettings.set_enabled(WipSettings.CARD_FEEL, true)
	# "Schnell" takes two thirds of the time.
	WipSettings.set_play_mode(WipSettings.PLAY_FAST)
	var entry: Dictionary = g.storyline.back()
	hud.play_animator.play(entry, {})
	assert(is_equal_approx(flights._flights[0].duration, PlayedCard.studio_profile.ausspielen_dauer / 1.5))
	await _rest()
	WipSettings.set_play_mode(WipSettings.PLAY_FULL)
	# Without "Aktionen ohne Wartezeit" the next click lands it at once.
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, false)
	hud.play_animator.play(entry, {})
	_click(Vector2(5, 450))
	assert(not flights.busy() and bar.landing == 0)
	await _rest()
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, true)
	# Off: the straight flight and the old bounce.
	WipSettings.set_enabled(WipSettings.STORY_PLAY, false)
	hud.play_animator.play(entry, {})
	var flight: FlightLayer.Flight = flights._flights[0]
	assert(not flight.paper is PlayedCard and not flight.steer.is_valid() and is_equal_approx(flight.duration, 0.45))
	# Its clock is the old one, too: a long first frame counts in full.
	flights._process(0.1)
	assert(is_equal_approx(flight.elapsed, 0.1))
	flights.finish_all()
	assert(bar.cards.get_child(-1).scale.x > 1.1)
	WipSettings.set_enabled(WipSettings.STORY_PLAY, true)
	await _rest()
