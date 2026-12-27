extends SceneTree
## Drive the public decision path through the real HUD, including forced swaps,
## older pages, a second click and a choice dispatched from the phone.
const Fixture := preload("res://tests/base_match.gd")
var scene: Node
var hud: Hud
var g: GameController
var board: BoardView
var hero: HeroState


func _initialize() -> void:
	run.call_deferred()


func _click(control: Control) -> void:
	var pos := control.get_global_rect().get_center()
	var movement := InputEventMouseMotion.new()
	movement.position = pos
	root.push_input(movement, true)
	for pressed in [true, false]:
		var button := InputEventMouseButton.new()
		button.position = pos
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = pressed
		root.push_input(button, true)


func _card(index: int) -> HeroCard:
	return HeroCard.from_dict(g.db.heroes[hero.id].deck[index], hero.id)


func _hover() -> void:
	var reader := hud.inspector
	var ordinary: CardView = hud.hand_view._cards[0]
	var special: CardView = hud.hand_view._cards[1]
	assert(ordinary.tooltip_text.is_empty() and special.tooltip_text.is_empty())
	ordinary.mouse_entered.emit()
	await create_timer(0.24).timeout
	assert(not reader.visible)
	ordinary.mouse_exited.emit()
	special.mouse_entered.emit()
	await create_timer(0.28).timeout
	assert(reader.visible and reader.source == special)
	assert(not reader.get_global_rect().intersects(special.get_global_rect()))
	assert(reader.find_children("*", "Label", true, false).any(func(l): return l.text == special.card.special_text))
	special.mouse_exited.emit()
	assert(not reader.visible)
	g.storyline.append({"type":"hero", "hero":hero, "card":_card(2), "covered":[Sym.MOVE]})
	g.storyline.append({"type":"hero", "hero":hero, "card":_card(3), "facedown":true})
	g.process()
	var strip := hud.story_bar.strip_numbered(g.storyline.size() - 1)
	assert(strip.covered and strip.tooltip_text.is_empty())
	strip.mouse_entered.emit()
	await create_timer(0.26).timeout
	assert(reader.visible and reader.source == strip)
	assert(reader.find_children("*", "", true, false).any(func(n: Node) -> bool: return n is CardPaper and n.front == ActionArt.front(strip.card)))
	strip.mouse_exited.emit()
	hud.story_bar.strip_numbered(g.storyline.size()).mouse_entered.emit()
	await create_timer(0.26).timeout
	assert(not reader.visible and reader.source == null)
	# The window shows what lies there, so one of each kind.
	var place: LocationState = g.locations[hero.location]
	var lay := place.tokens
	place.tokens = [Sym.CIVILIAN, Sym.THUG]
	hud.show_location(hero.location)
	await process_frame
	place.tokens = lay
	var icons := hud._tooltip.find_children("*", "TextureRect", true, false)
	for type in [Sym.CIVILIAN, Sym.THUG]:
		assert(icons.any(func(n): return n.texture == LocationView.TOKENS[type]))
	assert(hud._tooltip.size.y < 800 and hud._tooltip.size.x < 520)
	hud.hide_location(-1)


func _swap() -> void:
	var held: HeroCard = hero.hand[1]
	var old: HeroCard = g.storyline[1].card
	g.queue_effects([{"op":"swap_storyline"}], {"hero":hero})
	g.process()
	assert(hud.decision.visible and not hud._decision.visible)
	hud._discard_index(1)
	var exchange := hud.exchange
	assert(exchange.visible and g.pending.options.size() == 1 and g.pending.swap_hand == 1)
	var count := g.journal.size()
	await create_timer(0.42).timeout
	_click(exchange._cards[0])
	assert(exchange._selected == 0 and g.storyline[1].card == old)
	var incoming: Control = exchange._cards[0]
	var outgoing: Control = exchange._source
	var from_y := incoming.global_position.y
	var hand_y := outgoing.global_position.y
	await create_timer(0.24).timeout
	assert(incoming.global_position.y > from_y and outgoing.global_position.y < hand_y)
	hud.choose_option(0)
	await create_timer(0.55).timeout
	assert(not exchange.visible and g.pending.is_empty())
	assert(hero.hand[1] == old and g.storyline[1].card == held and not g.storyline[1].has("covered"))
	assert(g.journal.size() == count, "Do not add forced picks to replay journals")
	var other: HeroState = g.heroes[1]
	g.storyline.append({"type":"hero", "hero":other, "card":other.deck.draw()})
	for i in 7:
		g.storyline.append({"type":"hero", "hero":hero, "card":_card(i)})
	g.queue_effects([{"op":"swap_storyline"}], {"hero":hero})
	g.process()
	hud._discard_index(0)
	assert(exchange._cards.size() == 5 and g.pending.options.size() == 8)
	exchange._turn_page(1)
	assert(exchange._cards.size() == 3 and exchange._cards.has(7))
	# A phone has all eight as cards, and only one answer counts.
	var phone := preload("res://tests/tv_phone.gd").new(scene._tv.view)
	var cards: Array = phone.state().ask.cards
	assert(cards.size() == 8 and cards.all(func(c: Dictionary) -> bool: return str(c.pic).begins_with("c-")))
	assert(phone.tap(cards[0].k))
	# The first answer counts, whatever is tapped while the cards change places.
	phone.tap(cards[1].k)
	scene._tv.stop()
	hud.choose_option(4)
	await create_timer(0.74).timeout
	assert(g.pending.is_empty() and hero.hand[0] == held)
	assert(hud.story_bar.strip_numbered(2) != null)
	assert(g.storyline[2].facedown and g.storyline[3].hero == other)


func _decision() -> void:
	var loc: LocationState = g.locations[hero.location]
	loc.tokens.clear()
	g.heroes[1].ko = true
	g.queue_effects([{"op":"clone_spawn"}], {"location":loc.index})
	g.process()
	assert(hud.decision.visible and not hud._decision.visible)
	assert(g.pending.prevent_spawn.heroes == [hero])
	assert(hud.decision.has_node("Prevent") and hud.decision.has_node("Allow"))
	await create_timer(0.3).timeout
	_click(hud.decision.get_node("Allow"))
	assert(g.pending.is_empty() and loc.count(Sym.THUG) == 1)
	await _settle()
	g.heroes[1].ko = false


func _settle() -> void:
	for frame in 600:
		if not g.waiting:
			break
		await process_frame
	assert(not g.waiting and not scene.playback.running)


## The hero's strike. A card with pieces has none (threat_pieces_test.gd).
func _combat() -> void:
	WipSettings.set_enabled(WipSettings.THREAT_STONES, false)
	g.perform({"kind":"play","index":0})
	hud.flights.finish_all()
	hero.location = g.villain.location
	g.villain_damageable = true
	g.turn.pool = {Sym.ATTACK:5, Sym.HEROIC:2}
	var loc: LocationState = g.locations[hero.location]
	loc.threat = ThreatCard.from_dict(g.db.villains.ultron.threats[0])
	loc.threat.henchman = false
	loc.threat.requirements = {Sym.ATTACK:1, Sym.HEROIC:1}
	loc.threat.progress = {Sym.ATTACK:0, Sym.HEROIC:0}
	g.process()
	board._place_pucks(false)
	var tile: LocationView = board.location_views[hero.location]
	var old_health := g.villain.health
	var pawn: Puck = board.hero_pucks[hero.index]
	var rest := pawn.global_position
	for target in ["attack_villain", "threat"]:
		var enemy: Node3D = board.villain_puck if target == "attack_villain" else tile.threat_card
		var origin := enemy.global_position
		var moved := false
		var reacted := false
		g.perform({"kind":target,"symbol":Sym.ATTACK})
		assert(g.waiting)
		if target == "attack_villain":
			assert(g.villain.health == old_health - 1)
			assert(hud.story_bar._life.text.begins_with(str(old_health) + "/"))
		else:
			assert(not tile._stamps[0].visible)
		for frame in 400:
			await process_frame
			moved = moved or pawn.global_position.distance_to(rest) > 0.06
			reacted = reacted or enemy.global_position.distance_to(origin) > 0.035
			if not g.waiting:
				break
		assert(moved and reacted and not g.waiting, target)
		assert(pawn.global_position.is_equal_approx(rest) and enemy.global_position.is_equal_approx(origin))
	assert(hud.story_bar._life.text.begins_with(str(g.villain.health) + "/"))
	assert(tile._stamps[0].visible and loc.threat.progress[Sym.ATTACK] == 1)


func run() -> void:
	WipSettings.use_defaults()
	# The rules wait for each strike here; action_flow_test.gd has the way without waiting.
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, false)
	root.size = Vector2i(1600, 900)
	Fixture.prepare(root)
	root.get_node("ReleaseSession").restart_ids = ["captain_america", "iron_man"]
	root.get_node("ReleaseSession").restart_training = true
	scene = load("res://scenes/main.tscn").instantiate()
	scene.setup_seed = 16
	root.add_child(scene)
	g = scene.game
	hud = scene.hud
	board = scene.board
	hud.banner.finish()
	hero = g.active_hero()
	hero.hand = [_card(0), _card(9), _card(1)]
	g.turn.erase("drawn_cards")
	g.storyline = [{"type":"villain","card":g.villain.deck.cards.front()}]
	g.process()
	await process_frame
	var pawn: Puck = board.hero_pucks[hero.index]
	assert(pawn.has_node("ModelRoot/PortraitStand/Turn/Bezel/Portrait"))
	assert(board.hero_pucks[1].has_node("ModelRoot/PortraitStand/Turn/Bezel/Portrait"))
	await _hover()
	await _swap()
	await _decision()
	await _combat()
	scene.queue_free()
	await process_frame
	print("TABLE_UI_OK")
	quit()
