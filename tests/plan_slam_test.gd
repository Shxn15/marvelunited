extends "res://tests/wip_scene.gd"
## WIP "Schurkenkarte mit Wucht": the villain's card leaves the deck exactly where it lay,
## turns over once, comes down on its place and hits it once; darkness, wave and pressure are
## gone afterwards. The turn waits for it less than a second, a skip ends it at once, and
## switched off the old flip is back.

const STEP := 0.004
var values := PlanSlam.studio_profile
var playback: BoardPlayback
var deck: DeckTray
var bar: StorylineBar
var struck := 0


func run() -> void:
	root.size = Vector2i(1600, 900)
	Engine.time_scale = 30
	await _start_paced()
	await _in_real_time()
	playback = main.playback
	deck = hud.villain_deck
	bar = hud.story_bar
	_check_course(g.villain.deck.cards[0])
	await _check_closed_deck()
	_check_without_print()
	_check_square()
	await _check_turn()
	await _check_skip()
	await _check_full_row()
	await _check_off()
	await _stop()
	print("PLAN_SLAM_OK")
	quit()


func _throw(card: MasterPlanCard) -> PlanSlam:
	playback.plan.take(card, g.villain, deck)
	struck = 0
	var slam := PlanSlam.new(playback.plan)
	slam.struck.connect(func() -> void: struck += 1)
	return slam


func _middle(slam: PlanSlam) -> Vector2:
	return slam.get_global_transform() * (slam._paper.position + slam._paper.pivot_offset)


func _high(slam: PlanSlam) -> float:
	return slam._paper.whole.y * slam._paper.scale.y


## All of it in fine steps, on the clock of the test.
func _check_course(card: MasterPlanCard) -> void:
	var slam := _throw(card)
	var plan := playback.plan
	var paper := slam._paper
	var from := deck.draw_origin()
	var home := plan.global_position + plan.size * 0.5
	# On the deck, face down and as large as the cards there; above everything else.
	assert(slam.length() < 1.0 and is_equal_approx(slam.length(), values.aufdecken_dauer + values.aufdecken_nachhall))
	assert(_middle(slam).distance_to(from.get_center()) < 0.01 and is_equal_approx(_high(slam), from.size.y))
	assert(is_equal_approx(paper.turn, -PI) and paper.front == ActionArt.front(card) and paper.lift < 0.001)
	assert(plan.z_index > 50 and plan.thrown and not plan.caption.visible)
	var seconds := 0.0
	var middle := _middle(slam)
	var high := _high(slam)
	var turn := paper.turn
	var largest := 0.0
	var speed := 0.0
	while seconds + STEP < values.aufdecken_dauer:
		seconds += STEP
		slam.at(seconds)
		assert(paper.visible and struck == 0 and plan.deal < 1.0 and slam._wave == 1.0)
		# One turn, always the same way round, and no jump anywhere.
		assert(paper.turn >= turn and _middle(slam).distance_to(middle) < 22.0 and absf(_high(slam) - high) < 18.0)
		speed = high - _high(slam)
		middle = _middle(slam)
		high = _high(slam)
		turn = paper.turn
		largest = maxf(largest, high)
	# It hung large above its place and is at its fastest when it hits.
	assert(largest > plan.size.y * values.aufdecken_groesse * 0.98 and largest <= plan.size.y * values.aufdecken_groesse + 0.01)
	assert(is_zero_approx(paper.turn))
	assert(speed > 4.0 and middle.distance_to(home) < 8.0 and high < plan.size.y * 1.04 and paper.lean.length() < 0.05)
	assert(slam._dark > values.aufdecken_abdunkeln * 0.95)
	# The impact: once, and the view shows the card from here on.
	slam.at(values.aufdecken_dauer)
	assert(struck == 1 and not paper.visible and plan.deal == 1.0 and plan.caption.visible)
	assert(plan.scale.x < 0.96 and plan.self_modulate.r > 1.5 and slam._wave == 0.0)
	var last_dark := slam._dark
	while seconds < slam.length():
		seconds = minf(seconds + STEP, slam.length())
		slam.at(seconds)
		assert(slam._dark <= last_dark and struck == 1 and absf(plan.scale.x - 1.0) <= PlanSlam.PRESS + 0.0001)
		last_dark = slam._dark
	_at_rest(slam)
	slam.done()


func _at_rest(slam: PlanSlam = null) -> void:
	var plan := playback.plan
	assert(plan.deal == 1.0 and plan.scale == Vector2.ONE and plan.self_modulate == Color.WHITE)
	if slam != null:
		assert(slam._dark == 0.0 and slam._wave == 1.0 and not slam._paper.visible)
		return
	assert(not plan.thrown and plan.z_index == 0 and not bar._revealing and board.lens.push == 0.0)
	assert(not plan.get_children().any(func(node: Node) -> bool: return node is PlanSlam and not node.is_queued_for_deletion()))


## A folded deck gives its cards from the handle.
func _check_closed_deck() -> void:
	deck.expanded = false
	var slam := _throw(g.villain.deck.cards[1])
	assert(_middle(slam).distance_to(deck.toggle.get_global_rect().get_center()) < 0.01)
	slam.done()
	assert(struck == 1)
	deck.expanded = true
	await process_frame
	_at_rest()


## A card without a picture shows its back all the way.
func _check_without_print() -> void:
	var plain := MasterPlanCard.from_dict({"name": "Ohne Bild", "move": 1})
	assert(ActionArt.front(plain) == null)
	var slam := _throw(plain)
	assert(slam._paper.front == null)
	slam.at(values.aufdecken_dauer * 0.8)
	slam.done()
	assert(struck == 1 and playback.plan.deal == 1.0)


## Without "Karten-Feeling" this card is as square as all others.
func _check_square() -> void:
	assert(CardPaper.corner(256.0) > 10.0)
	WipSettings.set_enabled(WipSettings.CARD_FEEL, false)
	assert(CardPaper.corner(256.0) == 0.0)
	_throw(g.villain.deck.cards[0]).done()
	WipSettings.set_enabled(WipSettings.CARD_FEEL, true)
	playback.plan.clear()


## The last fast frame is over, too.
func _in_real_time() -> void:
	Engine.time_scale = 1
	for i in 2:
		await process_frame


## A harmless plan on an empty table: the match goes on however often the villain plays.
func _empty_table() -> void:
	for loc: LocationState in g.locations:
		loc.threat = null
		loc.tokens.clear()
	var plan: Dictionary = g.db.villains[g.villain.id].master_plan[5]
	assert(plan.move == 1 and not plan.bam and not plan.has("special"))
	g.villain.deck.cards = [MasterPlanCard.from_dict(plan), MasterPlanCard.from_dict(plan)]
	g.process()


## The villain's next turn up to the banner's end; the reveal starts with the next frames.
func _villain_plays() -> void:
	_empty_table()
	g._add_steps([g._villain_turn, g._start_hero_turn])
	g.process()
	assert(g.waiting and bar._revealing and not bar.cards.get_child(-1).visible)
	hud.banner.finish()
	for frame in 20:
		await process_frame
		if playback.plan.visible:
			break
	assert(playback.plan.visible and playback.plan.deal < 1.0)


func _slam() -> PlanSlam:
	for node in playback.plan.get_children():
		if node is PlanSlam and not node.is_queued_for_deletion():
			return node
	return null


## In a real turn: the storyline shows its card at the impact, and the first step follows
## within a second.
func _check_turn() -> void:
	board.lens.clear()
	await _villain_plays()
	var slam := _slam()
	assert(slam != null and playback.can_skip())
	# It is gone when the first step begins.
	var length := slam.length()
	var seconds := 0.0
	var shaken := false
	while playback.plan.active == "":
		assert(bar._revealing == (playback.plan.deal < 1.0))
		shaken = shaken or board.lens._jolt > 0.0
		await process_frame
		seconds += playback.get_process_delta_time()
		assert(seconds < 1.0)
	assert(not is_instance_valid(slam) or slam.is_queued_for_deletion())
	assert(seconds > length - 0.1 and shaken and bar.cards.get_child(-1).visible)
	_at_rest()
	await _finish()


func _finish() -> void:
	Engine.time_scale = 30
	await _settle()
	while not g.pending.is_empty():
		g.resolve_choice(0)
		await _settle()
	await _in_real_time()
	assert(not playback.plan.visible and not g.game_over)


func _space() -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_SPACE
		key.pressed = pressed
		root.push_input(key, true)


## The space bar ends it at once, on the way as well as after the impact.
func _check_skip() -> void:
	for hit: bool in [false, true]:
		await _villain_plays()
		while hit and playback.plan.deal < 1.0:
			await process_frame
		assert(playback.plan.active == "" and _slam() != null)
		_space()
		assert(playback.skipping)
		for frame in 6:
			await process_frame
			if playback.plan.active != "":
				break
		assert(playback.plan.active != "" and not playback.skipping)
		_at_rest()
		await _finish()


## A full storyline makes room in sight for the villain's card, too.
func _check_full_row() -> void:
	while g.storyline.size() < bar._slots + 1:
		await _villain_plays()
		_space()
		await _finish()
	_empty_table()
	g._add_steps([g._villain_turn, g._start_hero_turn])
	g.process()
	var strip: StoryStrip = bar.cards.get_child(0)
	assert(is_equal_approx(strip.position.x, StorylineBar.STEP))
	await create_timer(0.3).timeout
	assert(strip.position.is_equal_approx(bar._place_of(strip)))
	hud.banner.finish()
	await _finish()


## Off: the slow flip, and nothing goes dark.
func _check_off() -> void:
	WipSettings.set_enabled(WipSettings.PLAN_SLAM, false)
	await _villain_plays()
	assert(_slam() == null and not playback.plan.thrown and playback.plan.z_index == 0)
	var seconds := 0.0
	while playback.plan.active == "":
		await process_frame
		seconds += playback.get_process_delta_time()
	assert(seconds > 0.9)
	_at_rest()
	await _finish()
	WipSettings.set_enabled(WipSettings.PLAN_SLAM, true)
