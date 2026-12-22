extends SceneTree
## The two phases and all three independent challenges, with and without cues.
const TEAM := ["logan", "hulk", "thor", "black_widow"]
var db := ContentDB.new()
var original: Dictionary


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_setup_and_first_play()
	_protocol()
	_targets()
	_track()
	_transition()
	_bam()
	_challenges()
	print("FUTURE_PAST_OK")
	quit()


func _game(count := 3, solo := false, challenge := 0) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain":"nimrod" if challenge == 0 else "ultron",
		"heroes":TEAM.slice(0,count), "training":challenge > 0,
		"challenges":{"solo":solo, "sentinel":challenge}},true)
	var g := GameController.new()
	g.setup(db, 101)
	return g


func _settle(g: GameController) -> void:
	for i in 100:
		if g.game_over:
			return
		if g.waiting:
			g.resume_presentation()
		elif not g.pending.is_empty():
			g.resolve_choice(0)
		elif not g._queue.is_empty():
			g.process()
		else:
			return
	assert(false, "Unfinished Sentinel turn")


func _entry(hero: HeroState, symbols: Array, special := false, down := false) -> Dictionary:
	var card := HeroCard.from_dict({"id":"fixture", "symbols":symbols},hero.id)
	if special:
		card.special_effects.append({"op":"draw"})
	return {"type":"hero", "hero":hero, "card":card, "facedown":down}


func _activate(g: GameController, h: HeroState) -> void:
	g._add_steps([g.sentinels.after_turn.bind(g,h)])
	_settle(g)


func _play(g: GameController, symbols: Array) -> void:
	var h := g.active_hero()
	h.hand[0] = _entry(h,symbols).card
	g.perform({"kind":"play","index":0})
	_settle(g)
	assert(g.phase == GameController.Phase.HERO_ACTIONS)


func _end(g: GameController) -> void:
	g.perform({"kind":"end_turn","use_location":false})
	_settle(g)


func _setup_and_first_play() -> void:
	for n in [2,3,4]:
		var g := _game(n)
		var p := g.sentinels
		assert(g.phase == GameController.Phase.HERO_PLAY and g.storyline.is_empty())
		assert(g.missions.is_empty() and g.hunting() and not g.can_damage_villain())
		assert(g.villain.health == 4 + 2*n and g.villain.deck.is_empty())
		assert(not g.villain_at(p.origin) and g.companions_at(p.origin).is_empty())
		assert(p.units.size() == mini(3,n) and p.targets.size() == p.units.size())
		for i in p.units.size():
			var u: VillainCompanion = p.units[i]
			assert(u == p.targets[i] and u.location == p.origin and g.can_damage_companion(u))
			assert(u.health == (4 if n == 3 else 5))
		assert(g.active_hero().hand[0].name == "Withstanding the Pain")
		_play(g,[Sym.MOVE])
		g.perform({"kind":"end_turn","use_location":false})
		assert(g.pending.kind == "location" and g.pending.options.size() == 2)
		_settle(g)
		assert(g.current_hero == 1 and g.storyline.size() == 1 and g.hero_cards_since_villain == 0)
		assert(p.units[0].location != p.origin and p.units[1].location == p.origin)


func _protocol() -> void:
	var g := _game()
	var h := g.active_hero()
	var unit: VillainCompanion = g.sentinels.units[0]
	unit.health = 1
	h.location = (unit.location + 1) % 6
	var tile: LocationState = g.locations[h.location]
	tile.tokens.clear()
	# Leave both factories in play. Avoid the local extra damage modifier.
	if tile.has_passive("extra_damage"):
		tile.threat = null
	g.storyline = [_entry(h,[Sym.ATTACK,Sym.HEROIC]),_entry(h,[Sym.MOVE,Sym.WILD],true)]
	var events := []
	g.paced = true
	g.presentation.connect(func(event: Dictionary) -> void: events.append(event.kind))
	_activate(g,h)
	assert(events[0] == "notice" and events[1] == "sentinel_move")
	assert(unit.location == h.location and tile.count(Sym.CIVILIAN) == 1)
	assert(h.hand.size() == 2 and unit.health == 3 and g.villain.plot_value == 1)
	# Count slots, never borrow an older face-up card. No special on a hidden card.
	g.storyline = [_entry(h,[Sym.MOVE]),_entry(h,[Sym.WILD,Sym.WILD]),_entry(h,[Sym.ATTACK],true,true)]
	_activate(g,h)
	assert(unit.health == 4 and g.villain.plot_value == 2 and h.hand.size() == 1)
	h.invulnerable = true
	g.storyline = [_entry(h,[Sym.MOVE])]
	_activate(g,h)
	assert(g.villain.plot_value == 3)


func _targets() -> void:
	var g := _game(4)
	var p := g.sentinels
	var h: HeroState = g.heroes[3]
	g.storyline = [_entry(h,[Sym.WILD])]
	p.after_turn(g,h)
	assert(g.pending.options.size() == 3 and g.pending.chooser == h)
	g.resolve_choice(2)
	_settle(g)
	assert(not p.targets.has(3) and g.villain.plot_value == 1)
	p.hit(g,p.units[0],5)
	assert(not p.targets.has(0) and p.living().size() == 2)
	p.after_turn(g,g.heroes[0])
	assert(g.pending.options.size() == 2)
	_settle(g)
	g = _game(3,true)
	p = g.sentinels
	assert(p.targets.is_empty() and p.pile.size() == 3)
	var seen := []
	for i in 3:
		_activate(g,g.active_hero())
		assert(p.revealed not in seen)
		seen.append(p.revealed)
	assert(p.pile.size() == 3)
	p.hit(g,p.revealed,4)
	assert(p.revealed == null and p.pile.size() == 2)
	for i in 5:
		_activate(g,g.active_hero())
		assert(p.revealed.health > 0)


func _track() -> void:
	var g := _game()
	g._knock_out(g.heroes[1])
	assert(g.villain.plot_value == 3 and not g.heroes[1].eliminated)
	var tile: LocationState = g.locations[g.sentinels.origin]
	g._threat_cleared(tile)
	assert(g.villain.plot_value == 2)
	while tile.add_token(Sym.THUG):
		pass
	g.storyline = [_entry(g.active_hero(),[Sym.HEROIC,Sym.HEROIC])]
	_activate(g,g.active_hero())
	assert(g.villain.plot_value == 3)
	g.advance_plot(12)
	assert(g.game_over and not g.won)


func _transition() -> void:
	var g := _game(2)
	var p := g.sentinels
	for i in 2:
		g.villain.behaviour.reserved.cards[i] = MasterPlanCard.from_dict({"id":"still"})
	g.active_hero().location = p.origin
	_play(g,[Sym.ATTACK,Sym.ATTACK])
	for unit: VillainCompanion in p.units:
		unit.health = 1
		g.perform({"kind":"attack_companion","id":unit.id})
		assert(unit.health == 0)
	assert(g.hunting() and g.villain.deck.is_empty())
	_end(g)
	assert(g.can_damage_villain() and g.villain.location == p.origin)
	assert(g.villain_interval == 2 and g.villain.deck.size() == 11 and g.storyline.size() == 2)
	g._knock_out(g.heroes[0])
	assert(g.heroes[0].eliminated and not g.game_over)
	_play(g,[Sym.MOVE])
	g.damage_villain(4)
	assert(g.villain.health == 4 and g.villain.location == p.origin)
	_end(g)
	assert(g.villain.location == (p.origin+3)%6 and g.current_hero == 1)
	assert(g.villain.deck.size() == 11)
	_play(g,[Sym.MOVE])
	_end(g)
	assert(g.villain.deck.size() == 10 and g.current_hero == 1)
	g._knock_out(g.heroes[1])
	assert(g.game_over and not g.won)


func _bam() -> void:
	for score in [0,4,5,9,10,14]:
		var g := _game()
		g.villain.behaviour.enter(g)
		var h := g.active_hero()
		h.location = g.villain.location
		g.locations[h.location].threat = null
		g.villain.plot_value = score
		g.trigger_bam(true)
		_settle(g)
		assert(h.hand.size() == 3 - int(score >= 5) - int(score >= 10))
		g.advance_plot(15-score)
		assert(g.game_over and not g.won)


func _challenges() -> void:
	for i in [1,2,3]:
		var g := _game(3,false,i)
		var p := g.sentinels
		var h := g.active_hero()
		var unit: VillainCompanion = p.units[0]
		assert(p.units.size() == 1 and p.targets.is_empty() and unit.health == i+1)
		assert(not g.can_damage_companion(unit))
		g.villain_interval = 2
		assert(g.can_damage_companion(unit))
		g.storyline = [_entry(h,[Sym.MOVE],true),_entry(h,[Sym.WILD])]
		h.location = unit.location
		_activate(g,h)
		match i:
			1:
				assert(unit.health == 3)
				g.storyline = [_entry(h,[Sym.ATTACK])]
				h.location = (p.origin+1)%6
				_activate(g,h)
				assert(unit.location == h.location)
			2:
				assert(g.storyline.front().facedown and not g.storyline.back().facedown)
			3:
				assert(p.captive == h)
				g.storyline = [_entry(g.heroes[1],[Sym.MOVE])]
				_activate(g,g.heroes[1])
				assert(h.location == unit.location and h.location != p.origin)
				g.phase = GameController.Phase.HERO_PLAY
				_play(g,[Sym.MOVE,Sym.ATTACK])
				assert(g.move_targets().is_empty() and g.get_actions().size() == 2)
				g.perform({"kind":"escape"})
				assert(p.captive == null and h.location == unit.location and g._pool_has(Sym.ATTACK))
		p.hit(g,unit,10)
		assert(p.living().is_empty() and not g.game_over)
