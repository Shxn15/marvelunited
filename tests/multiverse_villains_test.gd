extends "res://tests/multiverse_base.gd"
## The four villains of Multiverse: Emperor Doom, Immortus, Maestro and Cosmic Ghost Rider.


func _init() -> void:
	prepare()
	_emperor_doom()
	_purple_man()
	_immortus()
	_immortus_threats()
	_order_of_play()
	_maestro()
	_cosmic_ghost_rider()
	print("MULTIVERSE_VILLAINS_OK")
	quit()


# ---------------------------------------------------------------- Emperor Doom

func _emperor_doom() -> void:
	var g := _game(["ironheart", "captain_carter"], "emperor_doom")
	_clear(g)
	var h: HeroState = g.heroes[0]
	var v := g.villain
	_rule(g, "bam")
	assert(g.effective_villain_interval() == 2)
	g.villain_delay = 0
	g.villain_interval = 2
	h.location = 3
	var hand := h.hand.size()
	_rule(g, "bam")
	assert(h.hand.size() == hand - 1 and g.locations[3].tokens == [Sym.DOOMBOT] and g.effective_villain_interval() == 3)
	_rule(g, "advanced")
	assert(g.locations[3].marked_slots == [0, 1] and g.locations[2].marked_slots == [0] and g.locations[4].tokens == [Sym.DOOMBOT])
	# An armoured one costs 2, the one without a crisis token is taken first.
	g.locations[3].add_token(Sym.DOOMBOT)
	_play(g, h, [Sym.ATTACK, Sym.ATTACK])
	assert(_do(g, "attack_thug") and g.remaining(Sym.ATTACK) == 1 and g.locations[3].tokens.size() == 2)
	assert(g.missions.any(func(m: Dictionary) -> bool: return m.counter == Sym.THUG and m.progress == 1 and m.get("bots", []).is_empty()))
	assert(not _do(g, "attack_thug"))
	assert(HeroEffects._targets(g, 3, 1).is_empty() and not HeroEffects._targets(g, 3, 2).is_empty())
	# Without room the next location gets one Doombot instead, without any room the heroes lose.
	_clear(g)
	g.locations[1].slots = 0
	_step(g, g.place_token.bind(1, Sym.CIVILIAN))
	assert(g.locations[2].tokens == [Sym.DOOMBOT])
	_step(g, g._knock_out.bind(g.heroes[1]))
	assert(g.locations[0].tokens == [Sym.DOOMBOT])
	g.locations[4].tokens = [Sym.CIVILIAN, Sym.THUG]
	v.health = v.max_health - 2
	_rule(g, "hunger")
	assert(v.health == v.max_health - 1)
	_rule(g, "crime")
	assert(g.locations[4].tokens == [Sym.CIVILIAN, Sym.CIVILIAN] and g.locations[2].tokens == [Sym.DOOMBOT])
	_rule(g, "poverty")
	assert(g.locations[4].tokens.size() == 3)
	_rule(g, "wars")
	g.storyline.clear()
	_play(g, h, [Sym.ATTACK, Sym.MOVE])
	assert(g.remaining(Sym.ATTACK) == 0 and g.remaining(Sym.MOVE) >= 1)
	_rule(g, "escape")
	h.location = 2
	_step(g, g.move_hero.bind(h, 3))
	assert(v.location == 0 and h.location == 3)
	for loc: LocationState in g.locations:
		loc.slots = loc.tokens.size()
	_step(g, g.place_token.bind(1, Sym.THUG))
	assert(g.game_over and not g.won)


func _purple_man() -> void:
	var g := _game(["ironheart", "captain_carter"], "emperor_doom")
	_clear(g)
	var h: HeroState = g.heroes[0]
	var loc: LocationState = g.locations[0]
	loc.threat = ThreatCard.from_dict(db.villains.emperor_doom.threats[5], 2)
	assert(loc.threat.remaining_health() == 3 and not g.can_hit_henchman(loc) and g.threat_kept(loc))
	g.missions_completed = 3
	assert(g.can_hit_henchman(loc))
	_step(g, HeroEffects._hit.bind(g, 0, "henchman", 2))
	assert(loc.threat.remaining_health() == 1)
	g.villain.behaviour.after_hero_turn(g, h)
	assert(loc.threat.remaining_health() == 3, "less than all of it counts for nothing")
	_step(g, HeroEffects._hit.bind(g, 0, "henchman", 3))
	assert(g.game_over and g.won)


# ---------------------------------------------------------------- Immortus

func _immortus() -> void:
	var g := _game(["ironheart", "captain_carter"], "immortus", {}, false)
	assert(g.storyline[0].card.id == "immortus_5" and not g.can_damage_villain())
	_clear(g)
	var h: HeroState = g.heroes[0]
	var other: HeroState = g.heroes[1]
	g.missions[0].progress = 2
	g.locations[3].tokens = [Sym.THUG, Sym.CIVILIAN, Sym.CIVILIAN]
	_rule(g, "bam")
	assert(g.missions[0].progress == 1 and g.missions[1].progress == 0 and g.locations[3].tokens == [Sym.CIVILIAN])
	var plans := g.villain.deck.size()
	_step(g, g._knock_out.bind(other))
	assert(g.villain.deck.size() == plans - 1 and g.storyline.back().facedown)
	other.ko = false
	_rule(g, "thugs_elsewhere")
	assert(g.locations[3].count(Sym.THUG) == 0 and range(6).all(func(i: int) -> bool: return i == 3 or g.locations[i].count(Sym.THUG) == 1))
	g.storyline = [{"type":"hero", "hero":h, "card":_card(h, [Sym.MOVE])}, {"type":"hero", "hero":other, "card":_card(other, [Sym.WILD])},
		{"type":"hero", "hero":h, "card":_card(h, [Sym.ATTACK])}, {"type":"hero", "hero":h, "card":_card(h, [Sym.HEROIC])}]
	_rule(g, "influence")
	assert(g.storyline.map(func(e: Dictionary) -> String: return e.card.symbols[0]) == [Sym.HEROIC, Sym.WILD, Sym.ATTACK, Sym.MOVE])
	g.storyline[2].facedown = true
	var deck := h.deck.size()
	_rule(g, "timeline")
	assert(g.storyline.size() == 1 and h.deck.size() == deck + 2)
	_rule(g, "phantoms")
	assert(g.villain.behaviour.plays_at_random(g, h))
	g.locations[0].tokens.clear()
	assert(not g.villain.behaviour.plays_at_random(g, h))
	# The third mission wins.
	for m: Dictionary in g.missions:
		m.progress = m.slots - 1
	for counter: String in [Sym.CIVILIAN, Sym.THUG, "threat"]:
		assert(not g.game_over)
		MissionRules._mission_progress(g, counter, 0, 0)
		_settle(g)
	assert(g.game_over and g.won)


func _immortus_threats() -> void:
	var g := _game(["ironheart", "captain_carter"], "immortus")
	_clear(g)
	var h: HeroState = g.heroes[0]
	var threats: Array = db.villains.immortus.threats
	g.locations[1].threat = ThreatCard.from_dict(threats[0], 2)
	g.missions[1].progress = 8
	MissionRules._mission_progress(g, Sym.THUG, 0, 0)
	assert(g.missions[1].progress == 8 and not g.missions[1].complete)
	g.locations[1].threat = ThreatCard.from_dict(threats[1], 2)
	g.storyline = [{"type":"hero", "hero":h, "card":_card(h, [Sym.MOVE, Sym.ATTACK])}]
	_rule(g, "annihilus", 1, ["Angriff"])
	assert(GameController.story_symbols(g.storyline[0]) == [Sym.MOVE])
	# Captain Marvel strikes back once at the second hit.
	g.locations[0].threat = ThreatCard.from_dict(threats[2], 2)
	g.turn = {"hurt":[]}
	var hand := h.hand.size()
	_step(g, HeroEffects._hit.bind(g, 0, "henchman", 1))
	assert(h.hand.size() == hand)
	_step(g, HeroEffects._hit.bind(g, 0, "henchman", 2))
	assert(h.hand.size() == hand - 1)
	g.turn = {}
	h.location = 1
	_step(g, g.effects.execute.bind(g, threats[2].effects[0], {"location":0}))
	assert(h.hand.size() == hand - 3)
	while h.hand.size() < 4:
		h.hand.append(_card(h, [Sym.MOVE]))
	h.location = 4
	g.heroes[1].location = 2
	var theirs: int = g.heroes[1].hand.size()
	g.locations[3].threat = ThreatCard.from_dict(threats[3], 2)
	g.locations[1].threat = null
	_rule(g, "surfer", 3)
	assert(g.locations[3].threat == null and g.locations[4].threat.name == "Silver Surfer" and h.hand.size() == 2 and g.heroes[1].hand.size() == theirs)
	g.locations[2].threat = ThreatCard.from_dict(threats[4], 2)
	_rule(g, "starfox", 0)
	assert(g.can_hit_henchman(g.locations[2]), "nobody was there")
	_rule(g, "starfox", 2)
	assert(not g.can_hit_henchman(g.locations[2]))
	g.villain.behaviour.on_villain_turn(g)
	assert(g.can_hit_henchman(g.locations[2]))
	h.tokens[Sym.MOVE] = 1
	_rule(g, "yondu", 4, ["Marker"])
	assert(h.total_tokens() == 0 and h.hand.size() == 2)


func _order_of_play() -> void:
	var g := _game(["ironheart", "captain_carter", "loki_hero", "mighty_thor"], "immortus", {}, false)
	g.heroes[1].tokens[Sym.MOVE] = 2
	g.heroes[0].tokens[Sym.ATTACK] = 1
	var deck := g.villain.deck.cards
	for plan: MasterPlanCard in deck.duplicate():
		if plan.id == "immortus_3":
			deck.erase(plan)
			deck.push_front(plan)
	var order := []
	for n in 7:
		order.append(g.current_hero)
		if not g.active_hero().ko and g.phase == GameController.Phase.HERO_PLAY:
			g.perform({"kind":"play", "index":0})
			_settle(g)
		if not _do(g, "end_turn", ["Nein"]):
			break
	assert(g.turn_direction == -1, str(order))
	assert(order.slice(0, 5) == [0, 1, 2, 1, 0], str(order))


# ---------------------------------------------------------------- Maestro

func _maestro() -> void:
	var g := _game(["ironheart", "captain_carter"], "maestro")
	_clear(g)
	var h: HeroState = g.heroes[0]
	var v := g.villain
	g.villain_damageable = true
	g.missions_completed = 1
	v.behaviour.on_mission(g)
	assert(v.behaviour.rick == -1)
	g.missions_completed = 2
	v.behaviour.on_mission(g)
	assert(v.behaviour.rick == 0 and v.behaviour.board_markers(g)[0].location == 0)
	assert(PlaceTokens.path("rick_jones").ends_with(".webp"))
	var health := v.health
	_step(g, g.damage_villain.bind(1))
	_step(g, g.damage_villain.bind(2))
	assert(v.health == health - 1, "the first 2 damage of a turn are ignored")
	v.behaviour.after_hero_turn(g, h)
	_step(g, g.move_hero.bind(h, 1), ["Mitnehmen"])
	assert(v.behaviour.rick == 1)
	_play(g, h, [Sym.HEROIC])
	assert(_do(g, "send_rick_jones", [g.locations[2].name]) and v.behaviour.rick == 2 and g.remaining(Sym.HEROIC) == 0)
	v.behaviour.rick = 3
	_step(g, g.damage_villain.bind(1))
	assert(v.health == health - 2)
	_step(g, g._knock_out.bind(g.heroes[1]))
	assert(v.health == health - 1)
	g.heroes[1].ko = false
	# The next location with the fewest cards, in both directions.
	h.location = 5
	h.hand.resize(1)
	g.heroes[1].location = 1
	while g.heroes[1].hand.size() < 2:
		g.heroes[1].hand.append(_card(g.heroes[1], [Sym.MOVE]))
	for id: String in ["maestro_5", "maestro_7"]:
		v.location = 3
		var card := _plan(id)
		_step(g, g._villain_move.bind(card))
		assert(v.location == 5 and v.steps_moved == (2 if card.direction == 1 else 4), id)
	# Cleared threats come back at the next free places.
	v.location = 0
	for i: int in [1, 2]:
		g.locations[i].threat = ThreatCard.from_dict(db.villains.maestro.threats[i])
		_step(g, HeroEffects._hit.bind(g, i, "henchman", 3))
		assert(not g.locations[i].has_active_threat())
	g.locations[1].threat = ThreatCard.from_dict(db.villains.maestro.threats[5])
	_rule(g, "unleash")
	assert(g.locations[2].has_active_threat() and g.locations[3].has_active_threat() and v.threat_deck.is_empty())
	g.villain_interval = 3
	g.villain_delay = 0
	var plans := v.deck.size()
	_rule(g, "dystopia")
	assert(g.villain_delay == -1 and v.deck.size() == plans)
	g.villain_interval = 2
	_rule(g, "dystopia")
	assert(g.villain_delay == -1 and v.deck.size() == plans - 1)


func _plan(id: String) -> MasterPlanCard:
	var villain := id.left(id.rfind("_"))
	return MasterPlanCard.from_dict(db.villains[villain].master_plan.filter(func(d: Dictionary) -> bool: return d.id == id)[0])


# ---------------------------------------------------------------- Cosmic Ghost Rider

func _cosmic_ghost_rider() -> void:
	var g := _game(["ironheart", "captain_carter"], "cosmic_ghost_rider")
	_clear(g)
	var h: HeroState = g.heroes[0]
	for i: int in [2, 3, 4, 5]:
		g.locations[i].tokens = [Sym.THUG, Sym.THUG]
	_rule(g, "collect")
	assert(g.villain.plot_value == 3 and g.locations[3].tokens == [Sym.THUG] and g.locations[5].tokens.size() == 2)
	_step(g, g._villain_move.bind(_plan("cosmic_ghost_rider_9")))
	assert(g.villain.location == 5)
	_step(g, g._villain_move.bind(_plan("cosmic_ghost_rider_9")))
	assert(g.villain.location == 5 and g.villain.steps_moved == 6, "once around to the only place")
	# Nothing prevents Cosmic Hellfire, but the end of it is the end of that.
	var hand := h.hand.size()
	h.invulnerable = true
	g.villain.resolving = true
	_rule(g, "hellfire")
	assert(h.hand.size() == hand - 1 and g.locations[0].tokens == [Sym.THUG] and not g.villain.behaviour.burning)
	_step(g, g.damage_hero.bind(h, 1))
	assert(h.hand.size() == hand - 1)
	_rule(g, "fill_thug", 0)
	_rule(g, "fill_civilian", 0)
	assert(g.locations[0].tokens == [Sym.THUG, Sym.CIVILIAN])
	g.locations[0].slots = 2
	_step(g, g.place_token.bind(0, Sym.THUG))
	assert(g.villain.plot_value == 5)
	g.advance_plot(15)
	_settle(g)
	assert(g.game_over and not g.won)
