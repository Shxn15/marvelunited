extends SceneTree
## Echte Kartendaten, deterministische Einzelzüge und Grenzfälle.
var db := ContentDB.new()
var g: GameController


func _init() -> void:
	db.load_all()
	# The fixtures were measured on the locations before Season 2.
	db.scenario.location_pool = preload("res://scripts/core/location_pool.gd").enabled_ids(db, []).filter(
		func(id: String) -> bool: return db.locations[id].get("season", "") != "Season 2")
	for id in ["red_skull","taskmaster"]:
		var definition: Dictionary = db.villains[id]
		var red: bool = id == "red_skull"
		for art in [definition.dashboard, definition.back, definition.threat_back]:
			assert(ResourceLoader.exists(art))
		assert(definition.threats.size() == 6)
		for threat in definition.threats:
			assert(ResourceLoader.exists(threat.art))
		for count in [2,3,4]:
			var v := VillainState.from_dict(definition, count)
			assert(v.deck.size() == 12)
			assert(v.health == ([4,8,11] if red else [2,4,6])[count-2])
		for number in range(1,13):
			_fixture(id)
			var card := _plan(number)
			assert(ResourceLoader.exists(card.art))
			assert(card.move == [0,0,0,0,0,1,1,2,2,3,4,5][number-1])
			assert(card.bam == (number in ([3,4,5,6,8,9,11] if red else [5,6,7,8,9,11])))
			g.villain.deck.cards = [card]
			g._add_steps([g._villain_turn])
			g.process()
			assert(g.villain.location == card.move)
			while not g.pending.is_empty():
				g.resolve_choice(0)
			if number >= 6:
				var copies := 2 if number == 12 else 1
				var marker := Sym.CIVILIAN if number%2 == 0 else Sym.THUG
				for index in g.neighbors(card.move) + [card.move]:
					var multiplier := 2 if red and index == card.move else 1
					assert(g.locations[index].tokens.size() == multiplier * copies)
					assert(g.locations[index].count(marker) == multiplier)
			if red:
				assert(g.villain.plot_value == (2 if card.bam else 0))
			else:
				assert(g.crisis_tokens.has(g.locations[card.move]) == (card.bam or number in [3,4]))
	_test_red_skull()
	_test_taskmaster()
	_test_costs()
	print("VILLAINS_TEST_OK")
	quit()


func _fixture(id: String) -> void:
	g = GameController.new()
	g.setup(db,16)
	assert(g.pending.is_empty())
	g.villain = VillainState.from_dict(db.villains[id], 2)
	for loc in g.locations:
		loc.tokens.clear()
		loc.slots = 5
		loc.threat = null
	for hero in g.heroes:
		hero.location = 4
	g.storyline.clear()
	g.crisis_tokens.clear()


func _plan(n: int) -> MasterPlanCard:
	return MasterPlanCard.from_dict(db.villains[g.villain.id].master_plan[n-1])


func _threat(n: int, index := 0) -> void:
	g.locations[index].threat = ThreatCard.from_dict(db.villains[g.villain.id].threats[n-1])


func _test_red_skull() -> void:
	_fixture("red_skull")
	var h := g.active_hero()
	h.location = 1
	g.locations[1].tokens = [Sym.THUG,Sym.CIVILIAN]
	g.locations[4].tokens = [Sym.CIVILIAN,Sym.CIVILIAN]
	g.locations[5].tokens = [Sym.CIVILIAN]
	g._villain_special(_plan(1))
	g.process()
	for hero in g.heroes:
		assert(g.pending.chooser == hero and g.pending.kind == "discard")
		g.resolve_choice(0)
	assert(g.locations[1].tokens == [Sym.THUG] and g.locations[4].tokens.is_empty())
	assert(g.locations[5].tokens.size() == 1 and g.villain.plot_value == 3)
	assert(g.missions[0].progress == 0)
	_threat(1)
	g._villain_move(_plan(3))
	g.process()
	assert(g.crisis_tokens.get(h) == 1 and not g.crisis_tokens.has(g.heroes[1]))
	_threat(4,1)
	g._add_steps([g._start_hero_turn])
	g.process()
	assert(g.crisis_tokens[h] == 2)
	g.add_crisis(g.locations[0],3)
	g._villain_special(_plan(3))
	g.process()
	assert(g.villain.plot_value == 5)
	_threat(3)
	g.locations[0].tokens = [Sym.CIVILIAN,Sym.THUG,Sym.THUG]
	g._villain_move(_plan(1))
	g.process()
	assert(g.villain.plot_value == 8 and g.locations[0].tokens.is_empty())
	assert(g.missions[1].progress == 0)
	for n in [5,6]:
		_threat(n,1)
		var hp: int = g.locations[1].threat.remaining_health()
		assert(hp == (6 if n == 5 else 5))
		g._trigger_threat(g.locations[1])
		g.process()
		assert(g.pending.options.size() == 3)
		g.resolve_choice(2) # Anderer Held am entfernten Ort verhindert den Schaden.
		assert(g.crisis_tokens[g.heroes[1]] == (2 if n == 5 else 3))
		g._trigger_threat(g.locations[1])
		g.process()
		for i in (2 if n == 5 else 1):
			if i == 0:
				g.resolve_choice(0)
			assert(g.pending.kind == "discard" and g.pending.chooser == h)
			g.resolve_choice(0)
	g.villain.plot_value = 18
	g.locations[0].slots = 0
	g.place_token(0, Sym.THUG)
	g.process()
	assert(g.villain.plot_value == 19 and not g.game_over)
	g.place_token(0, Sym.CIVILIAN)
	g.process()
	assert(g.villain.plot_value == 20 and g.game_over and not g.won)


func _test_taskmaster() -> void:
	_fixture("taskmaster")
	for symbols in [[Sym.HEROIC, Sym.HEROIC], [Sym.ATTACK,Sym.WILD], [Sym.HEROIC,Sym.ATTACK]]:
		var card := HeroCard.new()
		card.symbols = symbols
		g.storyline.append({"type":"hero","card":card})
		g.storyline.append({"type":"villain","card":_plan(1)})
	g._villain_special(_plan(1))
	g._villain_special(_plan(2))
	g.process()
	assert(g.locations[0].tokens == [Sym.CIVILIAN,Sym.THUG,Sym.THUG])
	var h := g.active_hero()
	h.location = 0
	g._villain_special(_plan(3))
	g.process()
	assert(g.crisis_tokens.is_empty())
	g.locations[0].slots = 3
	g.place_token(0,Sym.THUG)
	g.place_token(0,Sym.CIVILIAN)
	g.process()
	assert(g.crisis_tokens[g.locations[0]] == 2)
	g.villain_damageable = true
	assert(not g.can_damage_villain())
	g.perform({"kind":"play","index":1})
	g.turn.pool = {Sym.HEROIC:1,Sym.WILD:1}
	g.perform({"kind":"clear_crisis","symbol":Sym.ATTACK})
	assert(g.remaining(Sym.WILD) == 1)
	g.locations[0].tokens.clear()
	g.perform({"kind":"clear_crisis","symbol":Sym.HEROIC})
	assert(not g.can_damage_villain())
	g.perform({"kind":"clear_crisis","symbol":Sym.ATTACK})
	assert(g.can_damage_villain() and g.remaining(Sym.WILD) == 0)
	g.add_crisis(h)
	assert(g.can_damage_villain())


func _test_costs() -> void:
	_fixture("taskmaster")
	g.active_hero().location = 0
	g.perform({"kind":"play","index":1})
	_threat(2)
	_threat(5,1)
	g.turn.pool = {Sym.MOVE:3}
	assert(g.move_targets() == {1:2,5:2,4:3})
	g.turn.pool.move = 4
	assert(g.move_targets()[2] == 4)
	g.perform({"kind":"move","to":2})
	assert(g.remaining(Sym.MOVE) == 0)
	for token in [Sym.THUG,Sym.CIVILIAN]:
		var sym := Sym.ATTACK if token == Sym.THUG else Sym.HEROIC
		var kind := "attack_thug" if token == Sym.THUG else "rescue"
		_threat(1 if token == Sym.THUG else 3, 2)
		g.locations[2].tokens = [token]
		g.turn.pool = {sym:1}
		g.perform({"kind":kind})
		assert(g.locations[2].tokens == [token] and g.remaining(sym) == 1)
		g.active_hero().tokens.wild = 1
		g.perform({"kind":kind})
		assert(g.locations[2].tokens.is_empty() and g.remaining(sym) + g.remaining(Sym.WILD) == 0)
	_fixture("red_skull")
	_threat(2)
	g.locations[0].tokens = [Sym.THUG,Sym.THUG]
	HeroEffects._hit(g,0,"thug",1)
	assert(g.locations[0].tokens.size() == 2)
	HeroEffects._attack(g,g.active_hero(),0,2)
	assert(g.locations[0].tokens.size() == 1)
