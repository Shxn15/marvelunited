extends SceneTree
## Rules, deck boundaries, campaign transitions and paced vs instant play.
const Campaign := preload("res://scripts/core/gauntlet.gd")
const Pool := preload("res://scripts/core/location_pool.gd")
const FINAL := {"opponents":["black_dwarf","ebony_maw","proxima_midnight"],
	"stones":["stone_mind","stone_power","stone_reality","stone_space","stone_soul"],
	"unlocked":[1,2,3,4,7]}
var db := ContentDB.new()
var original: Dictionary


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_setup_and_markers()
	_progress()
	_specials()
	_finale()
	_opponents()
	_replays()
	print("GAUNTLET_OK")
	quit()


func _game(id: String, state: Dictionary = {}, training := true, seed_value := 32, paced := false) -> GameController:
	db.scenario = original.duplicate(true)
	assert(Campaign.configure(db, state, id))
	db.scenario.training = training
	var g := GameController.new()
	g.paced = paced
	if paced:
		g.presentation.connect(func(_event): pass)
	g.setup(db, seed_value)
	return g


func _setup_and_markers() -> void:
	assert(Campaign.locations(db, true).size() == 6 and Campaign.locations(db, false).size() == 6)
	assert(not Campaign.configure(db, {}, "thanos"))
	assert(not Campaign.configure(db, FINAL, "ultron"))
	assert(not Campaign.configure(db, {"opponents":["black_dwarf"]}, "black_dwarf"))
	assert(Campaign.configure(db, {}, "ultron", Pool.enabled_ids(db, [])))
	assert(not db.scenario.location_pool.has("sanctuary_thanos"))
	var lib := EffectLibrary.new()
	for id in Campaign.CHILDREN + ["thanos"]:
		var definition: Dictionary = db.villains[id]
		assert(definition.master_plan.size() == 12 and definition.threats.size() == 6)
		for card in definition.master_plan + definition.threats:
			assert(ResourceLoader.exists(card.art))
			for effect in card.get("effects", []) + card.get("special", {}).get("effects", []):
				assert(lib.has_op(effect.op))
		for count in [2,3,4]:
			var v := VillainState.from_dict(definition, count)
			assert(v.health == int(definition.health[str(count)]))
	var g := _game("black_dwarf")
	var run := g.gauntlet
	assert(g.locations.all(func(l): return db.locations[l.id].expansion == "Gauntlet"))
	assert(g.villain.deck.size() == 15 and run.gems.size() == 6 and run.powers.size() == 7)
	for i in 15:
		assert(run.marker(g.villain.deck.cards[i]) == (i in [6,11,14]))
	for i in 6:
		g.villain.deck.draw()
	var marker: MasterPlanCard = g.villain.deck.cards.front()
	assert(run.next_marker(g.villain.deck))
	g.effects.execute(g, {"op":"interrogate"}, {"hero":g.active_hero()})
	assert(not marker.name in g.pending.prompt)
	g.resolve_choice(1)
	assert(g.villain.deck.cards.front() == marker and run.marker(g.villain.deck.cards[5]))
	var next: MasterPlanCard = g.villain.deck.cards[1]
	g._add_steps([g._play_plan])
	g.process()
	assert(run.stones == [marker.id] and g.storyline[0].card == next)
	assert(run.mask() == (1 << int(run.gems[marker.id].socket)))
	g._win("Test")
	assert(run.checkpoint(g).stones == [marker.id])
	g.abandon()
	for n in [4,5]:
		var data := {"stones":FINAL.stones.slice(0,n), "opponents":["black_dwarf","ebony_maw"]}
		g = _game("proxima_midnight", data)
		assert(g.villain.deck.size() == 12 + 6 - n)
		assert(g.gauntlet.marker(g.villain.deck.cards[6]))
		if n == 4:
			assert(g.gauntlet.marker(g.villain.deck.cards[11]))
		else:
			g.villain.deck.cards = g.villain.deck.cards.slice(6)
			g._add_steps([g._play_plan])
			g.process()
			assert(g.game_over and not g.won and g.storyline.is_empty())
			assert(g.gauntlet.mask() == 63 and g.gauntlet.checkpoint(g).is_empty())
		g.abandon()


func _progress() -> void:
	var g := _game("ebony_maw")
	var run := g.gauntlet
	run.challenge = run.powers[6]
	run.bonus = run.powers[0]
	g.perform({"kind":"play","index":0})
	g.turn.pool = {"move":1, "heroic":0, "attack":0, "wild":1}
	g.active_hero().tokens.attack = 1
	for sym in Sym.ACTIONS:
		g.perform({"kind":"power_up", "symbol":sym, "use_wild":sym == Sym.HEROIC})
	assert(run.filled.size() == 3 and g.remaining(Sym.WILD) == 0)
	g.perform({"kind":"power_up","symbol":"threat"})
	assert(run.filled.size() == 3)
	var loc: LocationState = g.locations[0]
	loc.threat.cleared = true
	g._threat_cleared(loc)
	g.process()
	assert(g.pending.options.size() == 2)
	g.resolve_choice(1)
	assert(run.unlocked == [7] and g.missions[2].progress == 0)
	for m in g.missions:
		m.progress = m.slots-1
		g._mission_progress(m.counter, 0, 0)
		g.process()
	assert(run.unlocked == [7,1])
	g._lose("Test")
	var state := run.checkpoint(g)
	assert(state.stones.size() == 3 and state.unlocked == [7,1])
	assert(g.scenario.gauntlet.is_empty())
	var path := "user://test_gauntlet.cfg"
	assert(Campaign.save_point(state, path) and Campaign.load_point(path) == state)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	g.abandon()
	g = _game("black_dwarf", state)
	assert(not state.unlocked.has(int(g.gauntlet.challenge.id)))
	assert(not state.unlocked.has(int(g.gauntlet.bonus.id)))
	assert(g.gauntlet.filled.is_empty())
	g._lose("Test")
	assert(g.gauntlet.mask() == 63 and not g.gauntlet.can_continue())
	g.abandon()


func _specials() -> void:
	var g := _game("proxima_midnight")
	g.gauntlet.challenge = g.gauntlet.powers[1]
	g.gauntlet.bonus = g.gauntlet.powers[0]
	g.perform({"kind":"play","index":0})
	for loc in g.locations:
		loc.tokens.clear()
		loc.threat = null
	HeroEffects._remote_attack(g, {"amount":2}, {"hero":g.active_hero()})
	g.process()
	assert(g.gauntlet.filled == [Sym.ATTACK,Sym.ATTACK])
	# A partner's portion of a joint attack never pays for a power-up.
	HeroEffects._attack(g, g.heroes[1], 0, 1)
	assert(g.gauntlet.filled.size() == 2)
	g.villain.plot_value = 11
	var here: LocationState = g.locations[g.active_hero().location]
	here.tokens = [Sym.CIVILIAN, Sym.CIVILIAN]
	g.queue_effects([{"op":"hunting_spear"}], {"location":here.index})
	g.process()
	g.resolve_choice(0)
	assert(g.game_over and g._queue.is_empty() and g._staging.is_empty())
	g.abandon()


func _finale() -> void:
	var g := _game("thanos", FINAL)
	var run := g.gauntlet
	assert(g.locations.all(func(l): return db.locations[l.id].expansion == Campaign.GOLD))
	assert(g.villain.deck.size() == 17 and g.villain.health == 7)
	var pool := {"move":2,"attack":1,"heroic":1,"wild":2}
	run.activate(g,pool)
	assert(pool == {"move":2,"attack":2,"heroic":2,"wild":3})
	assert(run.triggered == [1,2,7])
	g.villain.deck.cards = [MasterPlanCard.from_dict(run.gems.stone_time),
		MasterPlanCard.from_dict(run.gems.stone_soul), MasterPlanCard.from_dict(run.gems.stone_mind)]
	g._add_steps([g._play_plan])
	g.process()
	assert(g.storyline.size() == 3 and g.villain.health == 13 and run.random_cards)
	run.play_stone(g,"space")
	pool = {"move":2,"attack":0,"heroic":0,"wild":0}
	run.activate(g, pool)
	assert(pool.move == 1 and pool.heroic == 1 and pool.attack == 1)
	g.missions[0].complete = true
	g.missions[0].progress = 9
	g.missions[1].progress = 2
	g.villain_damageable = true
	g.villain_interval = 2
	run.play_stone(g,"reality")
	assert(not g.villain_damageable and g.villain_interval == 3)
	assert(g.missions[0].progress == 0 and not g.missions[0].complete and g.missions[1].progress == 2)
	run.play_stone(g,"power")
	g.process()
	for i in 2:
		assert(g.pending.kind == "discard")
		g.resolve_choice(0)
	assert(g.heroes[0].hand.size() == 3 and g.heroes[1].hand.size() == 2)
	run.random_cards = false
	var old := g.active_hero()
	g.storyline.append({"type":"hero", "hero":old, "card":old.hand[0]})
	g._knock_out(old)
	assert(old.eliminated and not g.game_over and g.pending.is_empty())
	g._start_hero_turn()
	assert(g.pending.options.all(func(o): return o.value not in ["iron_man","black_widow"]))
	g.resolve_choice(0)
	g.resolve_choice(4)
	assert(g.active_hero() != old and g.active_hero().hand.size() == 4 and g.active_hero().location == 4)
	assert(g.storyline.back().hero == old)
	g._knock_out(g.active_hero())
	assert(g.game_over and not g.won and not run.can_continue())
	g.abandon()


func _opponents() -> void:
	var g := _game("black_dwarf")
	g.villain_damageable = true
	g.damage_villain(2)
	g.damage_villain(1)
	assert(g.villain.health == 4)
	g._knock_out(g.active_hero())
	assert(g._queue.size() == 2)
	g.abandon()
	g = _game("ebony_maw")
	g.add_crisis(g.active_hero(), 2)
	g._start_hero_turn()
	g.process()
	assert(g.phase == g.Phase.HERO_ACTIONS and g.crisis_tokens[g.active_hero()] == 1)
	g.abandon()
	g = _game("proxima_midnight")
	var loc: LocationState = g.locations[0]
	loc.slots = 2
	loc.tokens = [Sym.THUG,Sym.THUG]
	var seen := {}
	g.place_token(0, Sym.CIVILIAN, "", seen)
	g.place_token(0, Sym.CIVILIAN, "", seen)
	g.process()
	assert(g.villain.plot_value == 2)
	g.abandon()
	g = _game("thanos", FINAL)
	loc = g.locations[0]
	loc.slots = 3
	loc.tokens = [Sym.THUG,Sym.CIVILIAN,Sym.CIVILIAN]
	seen = {}
	g.villain.resolving = true
	for i in 4:
		g._add_steps([g.place_token.bind(0,Sym.THUG,"",seen)])
	g.process()
	assert(loc.tokens == [Sym.THUG,Sym.THUG,Sym.THUG] and g.villain.extra_plans == 1)
	g.abandon()


func _replays() -> void:
	for id in Campaign.CHILDREN + ["thanos", "ultron"]:
		for seed_value in [3,13,35,48]:
			var state := FINAL if id == "thanos" else {}
			var g := _game(id, state, false, seed_value)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			for i in 1600:
				if g.game_over:
					break
				if not g.pending.is_empty():
					g.resolve_choice(rng.randi_range(0, g.pending.options.size()-1))
				else:
					var actions := g.get_actions()
					assert(not actions.is_empty())
					g.perform(actions[rng.randi_range(0, actions.size()-1)])
			assert(g.game_over)
			var replay := _game(id, state, false, seed_value, true)
			for step in g.journal:
				while replay.waiting:
					replay.resume_presentation()
				if step.has("choice"):
					replay.resolve_choice(step.choice)
				else:
					replay.perform(step.action)
			while replay.waiting:
				replay.resume_presentation()
			assert(replay.game_over and replay.log_lines == g.log_lines, id)
			assert(replay.gauntlet.checkpoint(replay) == g.gauntlet.checkpoint(g))
			g.abandon()
			replay.abandon()
