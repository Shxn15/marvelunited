extends SceneTree
## Rules, score, original choices and the two different Deadpools on one board.
const Bot := preload("res://tests/bot.gd")
const TEAM := ["deadpool_hero", "lady_deadpool", "bob_hero"]
const POOL := ["deadpools_apartment", "shield_hq", "stark_labs", "central_park", "avengers_mansion", "times_square"]
var db := ContentDB.new()
var original: Dictionary


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_content()
	for seed_value in 20:
		var table := _game("deadpool", false, true, seed_value + 1)
		for h: HeroState in table.heroes.slice(0, 2):
			assert(h.hand.front().name == "Regenerative Healing Factor")
		table.abandon()
	_score()
	_bob()
	_hero_choices()
	_timing()
	_chaos()
	_matches()
	print("DEADPOOL_OK")
	quit()


func _game(foe := "deadpool", chaos := false, training := true, seed_value := 19) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain":foe, "heroes":TEAM.duplicate(), "training":training,
		"location_pool":POOL.duplicate(), "challenges":{"deadpool_chaos":chaos}}, true)
	var g := GameController.new()
	g.setup(db, seed_value)
	return g


func _idle(g: GameController) -> void:
	for i in 200:
		if g.game_over:
			return
		if not g.pending.is_empty():
			g.resolve_choice(0)
		elif not g._queue.is_empty():
			g.process()
		else:
			return
	assert(false, "Unfinished Deadpool effect")


func _content() -> void:
	var seen := {}
	assert(db.chaos.cards.size() == 24 and db.chaos.expansion == "Deadpool")
	for card in db.chaos.cards:
		assert(not seen.has(card.id) and ResourceLoader.exists(card.art))
		seen[card.id] = true
	for id in TEAM:
		assert(db.heroes[id].deck.size() == 12 and db.heroes[id].expansion == "Deadpool")
		assert(RosterCatalog.new().matches("hero", db.heroes[id], "", "", "Deadpool", false))
	for id in ["deadpool", "bob"]:
		assert(db.villains[id].master_plan.size() == 12 and db.villains[id].threats.size() == 6)
		assert(db.villains[id].expansion == "Deadpool")
	assert(db.locations[POOL[0]].expansion == "Deadpool")


func _score() -> void:
	var g := _game()
	assert(g.villain.health == 6 and g.can_damage_villain() and g.effective_villain_interval() == 2)
	g.damage_villain(7)
	assert(g.villain.health == 6 and g.score.heals == 1 and g.effective_villain_interval() == 3 and not g.game_over)
	var h := g.active_hero()
	var tile: LocationState = g.locations[h.location]
	tile.tokens = [Sym.CIVILIAN, Sym.THUG]
	g.rescue_civilian(h.location)
	g.defeat_thug(h.location)
	assert(g.points() == 2)
	tile.threat = ThreatCard.from_dict(db.villains.deadpool.threats[5])
	h.hand[0] = HeroCard.from_dict({"id":"fixture","symbols":["move","heroic","attack"]}, h.id)
	g.perform({"kind":"play","index":0})
	assert(not g.get_actions().any(func(a): return a.kind == "threat"))
	h.tokens[Sym.WILD] = 4
	for i in 4:
		var action: Array = g.get_actions().filter(func(a): return a.kind == "threat")
		assert(action.size() == 1 and action[0].symbol == Sym.WILD)
		g.perform(action.front())
	assert(h.tokens[Sym.WILD] == 0 and g.points() == 12 and g.score.jackpots == 1)
	tile.threat = ThreatCard.from_dict(db.villains.deadpool.threats[0])
	for sym in Sym.ACTIONS:
		var action: Array = g.get_actions().filter(func(a): return a.kind == "threat" and a.symbol == sym)
		assert(action.size() == 1)
		g.perform(action.front())
	assert(g.points() == 17 and g.score.clears == 2)
	var lost: HeroState = g.heroes[1]
	g._knock_out(lost)
	assert(lost.eliminated and g.points() == 7)
	g.current_hero = lost.index
	g._start_hero_turn()
	assert(g.pending.kind == "reinforce" and not g.pending.options.any(func(a): return a.value in TEAM))
	g.resolve_choice(0)
	assert(g.active_hero().id != lost.id and g.active_hero().hand.size() == 4)
	for pair in [[-1,"EPISCHER FEHLSCHLAG"], [0,"TEILNAHMEURKUNDE"], [9,"TEILNAHMEURKUNDE"], [10,"STRASSENNIVEAU"], [24,"STRASSENNIVEAU"], [25,"GROSSER HELD"], [39,"GROSSER HELD"], [40,"LEGEN… DÄR!"], [49,"LEGEN… DÄR!"], [50,"BETRÜGER"]]:
		g.rescued_total += pair[0] - g.points()
		assert(g.score_rank() == pair[1])
	g.villain.deck.cards.resize(1)
	g.blind_plan()
	assert(g.game_over and not g.won and "50 Punkte" in g.game_over_reason)
	var rows := MatchStats.normalize([{"won":true}, MatchHistory.row(g, false), {"won":true}])
	var t := MatchStats.totals(rows)
	assert(t.matches == 3 and t.losses == 0 and t.rate == 100.0 and t.current_streak == 2)
	assert(rows[1].scored and rows[1].points == 50)
	g.abandon()


func _bob() -> void:
	var g := _game("bob")
	assert(g.villain.health == 1 and not g.can_damage_villain())
	var here := g.villain.location
	for h in g.heroes:
		h.location = (here + 1) % 6
	g.villain.behaviour.effect(g, "bam", {"location":here})
	assert(g.villain.plot_value == 1)
	g.advance_plot(4)
	for h in g.heroes:
		h.location = here
	g.villain.behaviour.effect(g, "bam", {"location":here})
	assert(g.villain.plot_value == 2)
	for m in g.missions:
		g.damage_villain(1)
		assert(not g.game_over and not g.can_damage_villain())
		MissionRules.complete_mission(g, m)
		_idle(g)
		assert(g.effective_villain_interval() == 3)
	assert(g.can_damage_villain())
	g.damage_villain(1)
	assert(g.won)
	g.abandon()
	g = _game("bob")
	g.advance_plot(12)
	assert(g.game_over and not g.won)
	g.abandon()


func _hero_choices() -> void:
	var g := _game()
	var h := g.active_hero()
	g.chaos.pile = [19, 0]
	h.hand[0] = HeroCard.from_dict(db.heroes[h.id].deck[0], h.id)
	g.perform({"kind":"play","index":0})
	assert(g.pending.kind == "chaos_pick" and g.turn.special_used and g.chaos.draws == 2)
	g.resolve_choice(0)
	assert(not g.chaos.enabled and g.chaos.last.id == "nothing")
	var bob: HeroState = g.heroes[2]
	bob.guards.pool_pet = true
	var before := h.hand.size()
	var mine := bob.hand.size()
	g.damage_hero(bob, 1)
	assert(g.pending.options.size() == 2)
	g.resolve_choice(1)
	_idle(g)
	assert(h.hand.size() == before - 1 and bob.hand.size() == mine)
	g.abandon()


func _timing() -> void:
	var g := _game("deadpool", true)
	var h := g.active_hero()
	var loc: LocationState = g.locations[h.location]
	loc.threat = null
	loc.tokens.clear()
	loc.end_of_turn_effects = [{"op":"draw", "amount":1}]
	g.chaos.tile = loc
	g.chaos.pile = [19, 19]
	h.hand[0] = HeroCard.from_dict({"id":"basic","symbols":["heroic"]}, h.id)
	g.perform({"kind":"play","index":0})
	var ending := g.get_actions().filter(func(a): return a.kind == "end_turn")
	assert(ending.size() == 1 and not ending[0].use_location)
	var before := h.hand.size()
	g.perform(ending.front())
	assert(g.chaos.draws == 1 and not g.pending.is_empty() and h.hand.size() == before)
	g.resolve_choice(0)
	assert(h.hand.size() == before + 1)
	var next: LocationState = g.chaos.tile
	next.threat = ThreatCard.from_dict({"id":"test","name":"Ankunft", "trigger":"villain_arrives", "effects":[{"op":"log","text":"Erst ankommen"}]})
	g._arrive(next.index, 1, 1, "Test")
	_idle(g)
	var log_text := "\n".join(g.log_lines)
	assert(g.chaos.draws == 2 and log_text.find("Ankunft") < log_text.rfind("Chaos ·"))
	g.abandon()


func _chaos() -> void:
	for i in db.chaos.cards.size():
		var g := _game("deadpool", true)
		var h := g.active_hero()
		g.chaos.pile = [i, 19, 19]
		g.chaos.tile = g.locations[h.location]
		g.chaos.encounter(g, true, h)
		assert(g.chaos.last.id == db.chaos.cards[i].id)
		_idle(g)
		assert(g.pending.is_empty() and g._queue.is_empty())
		if i == 15:
			g.chaos.arrival(g, (g.chaos.tile.index + 1) % 6, 2)
			assert(h.tokens[Sym.WILD] == 1 and g.chaos.bets.is_empty())
		if i == 17:
			assert(g.chaos.seats == 1)
		g.abandon()
	var game := _game("deadpool", true)
	var data := StateCodec.encode(game)
	var copy := _game("deadpool", true)
	assert(not data.is_empty() and StateCodec.decode(copy, data))
	assert(copy.chaos.tile == copy.locations[game.chaos.tile.index] and copy.chaos.pile == game.chaos.pile)
	copy.abandon()
	game.abandon()


func _matches() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7026
	for i in 25:
		var id: String = ["deadpool", "bob", "ultron", "sinister_six", "deadpool"][i % 5]
		var g := _game(id, true, false, 77 + i)
		for j in 1600:
			if g.game_over:
				break
			if not g.pending.is_empty():
				g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
			else:
				var actions := g.get_actions()
				assert(not actions.is_empty(), id)
				g.perform(Bot.choose(g, actions, rng))
		assert(g.game_over, id)
		if id == "deadpool":
			assert(not g.won and "Punkte" in g.game_over_reason, g.game_over_reason)
		assert(MatchHistory.replay_matches(db, MatchHistory.row(g, g.won).replay), id)
		g.abandon()
