extends SceneTree
## Regeln der hochgeladenen Karten, getrennt von der Darstellung testen.
var db := ContentDB.new()
var g: GameController


func _game() -> void:
	g = GameController.new()
	g.setup(db,16)
	assert(g.pending.is_empty())
	for loc in g.locations:
		loc.tokens.clear()
		loc.threat = null
	g.villain.location = 0


func _plan(number: int) -> MasterPlanCard:
	return MasterPlanCard.from_dict(db.villains.ultron.master_plan[number-1])


func _init() -> void:
	db.load_all()
	db.scenario["location_pool"] = preload("res://tests/base_match.gd").LOCATIONS.duplicate()
	var data: Dictionary = db.villains.ultron
	assert(ResourceLoader.exists(data.dashboard) and ResourceLoader.exists(data.threat_back))
	for count in [2,3,4]:
		var villain := VillainState.from_dict(data,count)
		assert(villain.deck.size() == 12 and villain.max_health == [4,8,11][count-2])
	assert(data.threats.size() == 6)
	var counts := {}
	for t in data.threats:
		assert(ResourceLoader.exists(t.art))
		counts[t.name] = counts.get(t.name,0)+1
	assert(counts == {"Duplication":2,"Ultron Virus":2,"Ultron Clone":2})

	for number in range(1,13):
		_game()
		var card := _plan(number)
		assert(ResourceLoader.exists(card.art))
		assert(card.move == [0,0,0,0,0,1,1,2,2,3,4,5][number-1])
		assert(card.bam == (number in [5,8,9,10,11]))
		for h in g.heroes:
			h.location = 1
		g.villain.deck.cards = [card]
		g._add_steps([g._villain_turn])
		g.process()
		assert(g.villain.location == card.move)
		var total := 0
		for l in g.locations:
			total += l.tokens.size()
		if card.bam:
			assert(total == 3 and g.locations[card.move].count(Sym.THUG) == 3)
		elif number <= 2:
			assert(total == 0 and g.pending.kind == "hero")
			g.resolve_choice(1)
			assert(g.crisis_tokens[g.heroes[1]] == 1)
		elif number <= 4:
			assert(total == 5 and g.crisis_tokens.size() == 2)
			assert(g.locations[1].tokens.is_empty())
		elif number in [6,7]:
			var sym := Sym.CIVILIAN if number == 6 else Sym.THUG
			for i in 3:
				assert(g.locations[i].count(sym) == [1,3,1][i])
		else:
			assert(total == 5 and g.locations[5].tokens == [Sym.THUG])
			assert(g.locations[0].tokens == [Sym.THUG,Sym.CIVILIAN])
			assert(g.locations[4].tokens == [Sym.THUG,Sym.CIVILIAN])
		assert(g.pending.is_empty())
	_test_threats()
	_test_cleared_clone()
	_test_damage()
	_test_overflow()
	print("ULTRON_TEST_OK · 12 Masterpläne, 6 Bedrohungen, Krisen, Schaden und Überlauf")
	quit()


func _test_threats() -> void:
	_game()
	var defs: Array = db.villains.ultron.threats
	var hero := g.active_hero()
	var loc: LocationState = g.locations[hero.location]
	loc.threat = ThreatCard.from_dict(defs[1])
	# A shuffled hand is not a stable fixture when the location pool changes.
	# Force two distinct symbols so the Virus must ask instead of auto-selecting.
	var card := HeroCard.from_dict({"id":"virus_test","symbols":[Sym.MOVE,Sym.ATTACK]}, hero.id)
	hero.hand[2] = card
	g.perform({"kind":"play","index":2})
	assert(g.pending.get("kind", "") == "option")
	assert(g.pending.get("options", []).size() == 2)
	var ignored: String = g.pending.options.front().value
	g.resolve_choice(0)
	assert(g.remaining(ignored) == 0)
	assert(g.remaining(Sym.MOVE)+g.remaining(Sym.ATTACK) == 1)
	_game()
	g.locations[0].threat = ThreatCard.from_dict(defs[0])
	g._villain_move(_plan(1))
	g.process()
	assert(g.locations[0].tokens == [Sym.THUG])
	# Ein Klon ohne Helden legt seinen Marker sofort. Am Heldenort gibt es eine Wahl.
	g.locations[0].threat = ThreatCard.from_dict(defs[2])
	g._trigger_threat(g.locations[0])
	g.process()
	assert(g.locations[0].count(Sym.THUG) == 2)
	var index := g.active_hero().location
	var start: LocationState = g.locations[index]
	start.threat = ThreatCard.from_dict(defs[2])
	g._trigger_threat(start)
	g.process()
	g.resolve_choice(0)
	assert(start.tokens == [Sym.THUG])
	g._trigger_threat(start)
	g.process()
	g.resolve_choice(1)
	for h in g.heroes:
		assert(g.pending.kind == "discard" and g.pending.chooser == h)
		g.resolve_choice(0)
	assert(start.tokens == [Sym.THUG] and g.pending.is_empty())


func _test_damage() -> void:
	_game()
	var h := g.active_hero()
	g.add_crisis(h,2)
	var before := h.hand.size()
	g._villain_special(_plan(1))
	g.process()
	for i in 2:
		assert(g.pending.kind == "discard" and g.pending.chooser == h)
		g.resolve_choice(0)
	assert(h.hand.size() == before-2 and g.pending.kind == "hero")
	g.resolve_choice(1)
	assert(g.crisis_tokens[h] == 2 and g.crisis_tokens[g.heroes[1]] == 1)
	h.location = g.villain.location
	g.trigger_bam(true)
	g.process()
	assert(g.locations[0].count(Sym.THUG) == 3 and g.pending.chooser == h)
	g.resolve_choice(0)
	assert(h.hand.size() == before-3 and g.pending.is_empty())


func _test_overflow() -> void:
	_game()
	for loc in g.locations:
		for i in loc.slots:
			if loc.index != 1:
				loc.add_token(Sym.THUG)
	g.place_token(5,Sym.CIVILIAN)
	assert(g.locations[1].tokens == [Sym.CIVILIAN] and not g.game_over)
	while g.locations[1].free_slots() > 0:
		g.place_token(0,Sym.THUG)
	assert(g.game_over and not g.won and "belegt" in g.game_over_reason)


func _test_cleared_clone() -> void:
	_game()
	var loc: LocationState = g.locations[1]
	loc.threat = ThreatCard.from_dict(db.villains.ultron.threats[2])
	for i in 4:
		loc.threat.contribute(Sym.ATTACK)
	assert(not loc.has_active_threat())
	g._trigger_threat(loc)
	g.process()
	assert(loc.tokens.is_empty() and g.pending.is_empty())
	g.queue_effects(loc.threat.effects, {"location": 1, "threat": loc.threat})
	g.process()
	assert(loc.tokens.is_empty() and g.pending.is_empty())
