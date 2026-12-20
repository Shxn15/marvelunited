extends SceneTree
## The setup, action economy, individual pawns and the two campaign routes.
const TEAM := ["apocalypse_hero","lady_deadpool","deadpool_hero","bob_hero"]
const ORDER := ["famine","war","pestilence","death"]
const POOL := ["starlight_citadel","apocalypse_pyramid","shield_hq","stark_labs","central_park","times_square"]
const Bot := preload("res://tests/bot.gd")
var db := ContentDB.new()
var original: Dictionary


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_openers()
	_prelude()
	_race()
	_pawns()
	_unleashed()
	_places()
	_campaigns()
	print("HORSEMEN_OK")
	quit()


func _game(id: String, n := 3, previous := {}, live := false, key := 112) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain":id,"heroes":TEAM.slice(0,n),"location_pool":POOL.duplicate(),"training":not live},true)
	if id == "horsemen":
		db.scenario.challenges = {"deadpool_chaos":true,"secret_identity":true,"endangered_locations":true,"plan_b":true,"difficulty":"hard"}
	if not previous.is_empty():
		db.scenario.horsemen_result = previous.duplicate(true)
	var g := GameController.new()
	g.setup(db,key)
	return g


func _settle(g: GameController) -> void:
	for i in 200:
		if g.game_over:
			return
		if not g.pending.is_empty():
			g.resolve_choice(0)
		elif not g._queue.is_empty():
			g.process()
		else:
			return
	assert(false,"Unfinished choice")


func _openers() -> void:
	for i in 12:
		var g := _game("apocalypse",3,{},false,i+1)
		assert(g.heroes[0].hand.front().name == "Immortality")
		assert(g.heroes[1].hand.front().name == "Regenerative Healing Factor")
		assert(g.heroes[2].hand.front().name == "Regenerative Healing Factor")
		assert(g.villain.health == 0 and g.villain.location == 0 and g.heroes.all(func(h): return h.location == 3))
		assert(g.locations[0].id == "apocalypse_pyramid" and g.locations[3].id == "starlight_citadel")
		assert(g.villain.deck.size() == 12 and g.villain.deck.cards[0].name == "Age of Apocalypse Begins")
		assert(g.locations.filter(func(l): return l.has_active_threat()).size() == 4)
		assert(g.riders.pawns.size() == 4 and g.villain.plot_value == 0 and g.riders.survival == 0)
		g.abandon()
	var result := {"succeeded":["death","pestilence"],"defeated":["famine","war"],"tokens":{"lady_deadpool":{"wild":2}}}
	var final := _game("apocalypse",3,result)
	assert(final.heroes.all(func(h): return h.hand.is_empty()))
	assert(final.heroes[1].tokens.wild == 2 and final.villain.deck.size() == 14)
	assert(final.riders.cards.war.remaining_health() == 4 and final.riders.cards.death.remaining_health() == 6)
	final.resolve_choice(2)
	assert(final.heroes[2].tokens.heroic == 1 and final.heroes[0].hand.is_empty())
	final.resolve_choice(0)
	assert(final.heroes[0].tokens.attack == 1 and final.heroes[0].hand.front().name == "Immortality")
	assert(final.heroes[1].tokens.wild == 2)
	final.abandon()


func _prelude() -> void:
	for n in [2,3,4]:
		var g := _game("horsemen",n)
		assert(g.villain_interval == 2 and g.missions.is_empty() and not g.can_damage_villain())
		assert(not g.chaos.enabled and not g.challenges.plan_b and not g.challenges.secret and not g.challenges.endangered)
		assert(g.challenges.difficulty == "hard")
		assert(g.locations.all(func(l): return l.has_active_threat()))
		assert(g.prelude.decks.all(func(d): return d.size() == (2 if n==2 else 3)))
		var tile: LocationState = g.locations[0]
		tile.tokens.resize(tile.slots)
		tile.tokens.fill(Sym.THUG)
		g.locations[1].tokens.clear()
		g.add_crisis(tile)
		assert(g.locations[1].blocked_slots == 1 and not g.crisis_tokens.has(tile))
		g.locations[1].add_token(Sym.THUG)
		g.active_hero().location = 1
		g.perform({"kind":"play","index":0})
		g.turn.pool.attack = 1
		g.perform({"kind":"clear_crisis","symbol":"attack"})
		assert(g.locations[1].blocked_slots == 0)
		for loc: LocationState in g.locations:
			loc.tokens.clear()
		g.storyline.clear()
		var pos := g.villain.location
		var stage: Variant = g.prelude
		g.villain.deck.cards.clear()
		g._villain_turn_end()
		assert(stage.defeated == ["famine"] and g.villain.name == "War" and g.villain.location == pos)
		for i in 3:
			var spot: LocationState = g.locations[i]
			for j in spot.slots:
				spot.add_token(Sym.THUG)
		stage.check_plot(g)
		assert(stage.current == 1)
		g._villain_turn_end()
		assert(stage.current == 2 and stage.succeeded == ["war"])
		g._knock_out(g.heroes[0])
		assert(stage.current == 3 and not g.heroes[0].eliminated)
		g.heroes[0].ko = false
		g.heroes[0].tokens.wild = 2
		g._knock_out(g.heroes[0])
		assert(g.heroes[0].eliminated and g.heroes[0].total_tokens() == 0 and not g.game_over)
		g._knock_out(g.heroes[1])
		assert(g.game_over and stage.finished and stage.succeeded == ["war","pestilence","death"])
		g.abandon()


func _race() -> void:
	var g := _game("apocalypse")
	g.riders.on_villain_turn(g)
	g.damage_hero(g.heroes[0],1)
	g.damage_hero(g.heroes[1],1)
	_settle(g)
	assert(g.villain.plot_value == 0)
	g._villain_turn_end()
	assert(g.villain.plot_value == 1)
	g._knock_out(g.heroes[2])
	assert(g.villain.plot_value == 2)
	var group := {}
	for i in 6:
		g.place_token(3,Sym.THUG,"",group)
	_settle(g)
	assert(g.villain.plot_value == 3)
	g.damage_villain(3)
	assert(g.riders.survival == 0)
	MissionRules.complete_mission(g,g.missions[0])
	_settle(g)
	assert(g.riders.survival == 2 and not g.can_damage_villain())
	g.advance_plot(1)
	MissionRules.complete_mission(g,g.missions[1])
	_settle(g)
	assert(not g.game_over and g.can_damage_villain() and g.riders.survival == 4)
	g.villain.location = 2
	g.damage_villain(1)
	assert(g.game_over and g.won and g.riders.survival == 5)
	g.abandon()
	g = _game("apocalypse")
	g.advance_plot(16)
	assert(g.game_over and not g.won)
	g.abandon()


func _pawns() -> void:
	var g := _game("apocalypse")
	var riders: Variant = g.riders
	var home: int = riders.pawns.war
	var dest := (home+1)%6
	for l in g.locations:
		l.tokens.clear()
	g.locations[dest].add_token(Sym.THUG)
	riders._ride(g,"war")
	_settle(g)
	assert(riders.pawns.war == dest and g.locations[home].threat == riders.cards.war)
	assert(not g.can_hit_henchman(g.locations[home]))
	assert(not HeroEffects._targets(g,home,1).any(func(o): return o.value == "rider/war"))
	assert(HeroEffects._targets(g,dest,1).any(func(o): return o.value == "rider/war"))
	var effects := preload("res://scripts/core/expansion_location_effects.gd")
	assert(effects._strike_targets(g).any(func(o): return o.location == dest and o.value.kind == "rider/war"))
	assert(effects._henchmen(g).any(func(o): return o.location == dest and o.value == riders.cards.war))
	assert(not effects._threats(g).any(func(o): return o.location == home and o.value == riders.cards.war))
	g.active_hero().location = dest
	g.perform({"kind":"play","index":0})
	g.turn.pool.attack = 1
	assert(g.get_actions().any(func(a): return a.kind == "attack_rider"))
	g.perform({"kind":"attack_rider"})
	if not g.pending.is_empty():
		var idx := 0
		for option in g.pending.options:
			if option.value == "war":
				break
			idx += 1
		g.resolve_choice(idx)
	assert(riders.cards.war.remaining_health() == 4 and g.turn.pool.attack == 0)
	HeroEffects._hit(g,dest,"rider/war",4)
	assert(not riders.pawns.has("war") and g.locations[home].threat == null)
	riders.sequence = ["war","famine","death","pestilence"]
	riders.ordered_bam(g)
	assert(g._queue.size() == 2 and g._queue[0].get_bound_arguments().back() == "famine" and g._queue[1].get_bound_arguments().back() == "death")
	g._queue.clear()
	riders._resurrect(g)
	assert(riders.cards.war.remaining_health() == 4 and g.locations[riders.pawns.war].threat == riders.cards.war)
	var snapshot := StateCodec.encode(g)
	var copy := GameController.new()
	copy.db = db
	copy.scenario = g.scenario
	assert(StateCodec.decode(copy,snapshot))
	assert(copy.riders == copy.villain.behaviour and copy.riders.pawns == riders.pawns)
	copy.abandon()
	g.abandon()


func _unleashed() -> void:
	var g := _game("apocalypse",3,{"succeeded":ORDER})
	assert(g.villain.deck.size() == 16)
	var d: Variant = g.riders
	d.hit(g,"war",d.pawns.war,5)
	var plan: MasterPlanCard = g.villain.deck.cards.filter(func(c): return c.id == "unleashed_war")[0]
	var death: MasterPlanCard = g.villain.deck.cards.filter(func(c): return c.id == "unleashed_death")[0]
	g.villain.deck.cards = [plan,death,MasterPlanCard.from_dict({"id":"strike","bam":true,"move":3})]
	g._add_steps([g._villain_turn])
	_settle(g)
	assert(g.storyline.size() == 3 and not d.in_turn)
	assert(d.pawns.has("war") and d.cards.war.remaining_health() == 4)
	assert(g.villain.plot_value == 2, "Two separate damaging villain turns")
	g.abandon()


func _places() -> void:
	var g := _game("apocalypse")
	g.perform({"kind":"play","index":0})
	assert(not g.get_actions().any(func(a): return a.kind == "exchange_location"))
	g.missions_completed = 2
	g.advance_plot(4)
	g.villain_damageable = true
	g.damage_villain(1)
	assert(g.riders.survival == 0)
	g.damage_villain(1)
	assert(g.riders.survival == 1)
	var loc: LocationState = g.locations[3]
	loc.add_token(Sym.CIVILIAN)
	g.perform({"kind":"exchange_location"})
	assert(g.pending.options.size()>1)
	g.resolve_choice(0)
	assert(loc.id != "starlight_citadel" and loc.count(Sym.CIVILIAN) == 1 and g.active_hero().location == 3)
	var before: int = g.heroes[0].hand.size()
	g.heroes[0].location = 0
	g.perform({"kind":"end_turn","use_location":false})
	_settle(g)
	assert(g.heroes[0].hand.size() == before-1)
	g.abandon()


func _campaigns() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 974
	for i in 12:
		var g := _game("horsemen",2+i%3,{},true,i+1)
		for battle in 2:
			for step in 1400:
				if g.game_over:
					break
				if not g.pending.is_empty():
					g.resolve_choice(rng.randi_range(0,g.pending.options.size()-1))
				else:
					var actions := g.get_actions()
					assert(not actions.is_empty())
					g.perform(Bot.choose(g,actions,rng))
			assert(g.game_over)
			assert(MatchHistory.replay_matches(db, MatchHistory.row(g, g.won).replay))
			if not g.prelude or not g.prelude.finished:
				g.abandon()
				break
			var result: Dictionary = g.prelude.result(g)
			var n := g.heroes.size()
			g.abandon()
			g = _game("apocalypse",n,result,true,i+1)
