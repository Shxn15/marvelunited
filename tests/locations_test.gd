extends SceneTree
## Szenario und alle acht Ortsaktionen über die öffentliche Spielsteuerung testen.
## godot --headless --script res://tests/locations_test.gd

const SETUP := {
	"shield_hq": [4,1,1], "stark_labs": [4,1,2], "central_park": [5,2,2],
	"avengers_mansion": [3,1,0], "times_square": [5,2,1], "avengers_tower": [3,1,0],
	"helicarrier": [4,1,2], "nypd": [4,2,1]
}
var db := ContentDB.new()
var game: GameController
var hero: HeroState
var loc: LocationState


func _init() -> void:
	db.load_all()
	assert(db.locations.size() >= SETUP.size())
	_check_pool()
	_check_expansion_locations()
	# Keep the original eight-location rules/combination regression isolated.
	db.scenario["location_pool"] = SETUP.keys()
	var combinations := {}
	for n in range(1,301):
		var g := GameController.new()
		g.setup(db,n)
		var unique := {}
		for l in g.locations:
			assert(not unique.has(l.id))
			unique[l.id] = true
			assert(l.has_active_threat())
			assert(l.tokens.size() <= l.slots)
		assert(unique.size() == 6)
		var ids := unique.keys()
		ids.sort()
		combinations[",".join(ids)] = true
		# Ein erster BAM! kann eine Entscheidung zum Abwerfen öffnen.
		while not g.pending.is_empty():
			g.resolve_choice(0)
	assert(combinations.size() == 28, "Nicht alle Ortskombinationen erreichbar")
	for id in SETUP:
		var l := LocationState.from_dict(db.locations[id],0)
		assert([l.slots,l.start_tokens.count(Sym.CIVILIAN),l.start_tokens.count(Sym.THUG)] == SETUP[id])
		assert(ResourceLoader.exists(l.texture))
		_prepare(id)
		loc.threat = ThreatCard.from_dict({"id":"test"})
		assert(not _can_use())
		game.perform({"kind":"end_turn","use_location":false})
		assert(game.active_hero() != hero)
	assert(game.heroes[0].name == "Iron Man" and game.heroes[1].name == "Black Widow")
	assert(game.villain.name == "Ultron")
	for actor in game.heroes + [game.villain]:
		assert(actor.model in ["res://assets/models/%s.glb" % actor.id, "res://assets/heroes/%s/model.glb" % actor.id])
		assert(ResourceLoader.exists(actor.model))

	_prepare("times_square")
	_use()
	assert(loc.count(Sym.CIVILIAN) == 1 and game.missions[0].progress == 1)
	_prepare("times_square")
	loc.tokens.clear()
	assert(not _can_use())

	_prepare("nypd")
	game.locations[3].add_token(Sym.THUG)
	_use()
	_pick("location",3)
	assert(loc.count(Sym.THUG) == 1 and game.locations[3].count(Sym.THUG) == 0)
	assert(game.missions[1].progress == 0)

	_prepare("central_park")
	var full: LocationState = game.locations[1]
	while full.free_slots() > 0:
		full.add_token(Sym.THUG)
	_use()
	_pick("token",Sym.CIVILIAN)
	assert(game.pending.options.size() == 4)
	_pick("location",2)
	_pick("token",Sym.THUG)
	_pick("location",3)
	assert(loc.tokens.size() == 2 and game.pending.is_empty())
	assert(game.locations[2].tokens == [Sym.CIVILIAN] and game.locations[3].tokens == [Sym.THUG])
	assert(game.missions[0].progress == 0 and game.missions[1].progress == 0)
	_prepare("central_park")
	_use()
	_pick("token",Sym.THUG)
	_pick("location",1)
	_pick("token","")
	assert(loc.tokens.size() == 3 and game.active_hero() != hero)

	_prepare("avengers_mansion")
	hero.deck.put_bottom(hero.hand.pop_back())
	_use()
	assert(hero.hand.size() == 3)
	_prepare("avengers_mansion")
	assert(hero.hand.size() == 3 and not _can_use())

	_prepare("avengers_tower")
	var before := hero.deck.cards.duplicate()
	_use()
	_pick("deck",3)
	assert(hero.deck.cards.front() == before[3])
	assert(before.size() == hero.deck.size())
	for c in before:
		assert(hero.deck.cards.has(c))
	assert(hero.deck.cards.slice(1) != before.slice(0,3) + before.slice(4))

	_prepare("helicarrier")
	_use()
	assert(game.pending.options.size() == 5)
	_pick("location",4)
	assert(hero.location == 4)

	_prepare("stark_labs")
	var other: HeroState = game.heroes[1]
	var old: HeroCard = game.storyline[1].card
	var replacement: HeroCard = hero.hand[1]
	game.storyline.append({"type":"hero","card":other.deck.draw(),"hero":other})
	game.storyline.append({"type":"hero","card":hero.deck.draw(),"hero":hero})
	_use()
	_pick("hand",1)
	assert(game.pending.options.size() == 2)
	_pick("storyline",1)
	assert(hero.hand[1] == old and game.storyline[1].card == replacement)
	assert(game.storyline.size() == 4 and game.storyline[2].hero == other)

	_prepare("shield_hq")
	assert(not _can_use())
	var plot := game.villain.plot_value
	var cost: HeroCard = hero.hand[0]
	game.queue_effects([{"op":"add_crisis","amount":2}],{"location":4})
	game.process()
	game.add_crisis(game.villain)
	_use()
	_pick("hand",0)
	_pick("crisis",game.locations[4])
	assert(hero.deck.cards.back() == cost and not hero.hand.has(cost))
	assert(game.crisis_tokens[game.locations[4]] == 1 and game.crisis_tokens[game.villain] == 1)
	assert(game.villain.plot_value == plot)
	print("LOCATIONS_TEST_OK · 28 Kombinationen, 8 Ortsaktionen, 3 Modelle")
	quit(0)


func _prepare(id: String) -> void:
	game = GameController.new()
	game.setup(db,16)  # Kein Virus am Startort, keine offene Schurkenentscheidung.
	hero = game.active_hero()
	game.perform({"kind":"play","index":0})
	for l in game.locations:
		l.tokens.clear()
	loc = LocationState.from_dict(db.locations[id],0)
	loc.tokens = loc.start_tokens.duplicate()
	hero.location = 0
	game.locations[0] = loc


func _can_use() -> bool:
	return game.get_actions().any(func(a): return a.get("use_location",false))


func _use() -> void:
	assert(_can_use())
	game.perform({"kind":"end_turn","use_location":true})


func _pick(kind: String, value) -> void:
	assert(game.pending.get("kind") == kind)
	for i in game.pending.options.size():
		if game.pending.options[i].value == value:
			game.resolve_choice(i)
			return
	assert(false, "Fehlende Option " + kind)


func _check_pool() -> void:
	var catalog := preload("res://scripts/core/location_pool.gd")
	var excluded: Array = []
	var keys := catalog.enabled_ids(db, [])
	assert(keys.size() == db.locations.size() - 6)
	for i in range(keys.size() - 6):
		assert(catalog.set_enabled(db, excluded, keys[i], false))
	var pool: Array = catalog.enabled_ids(db, excluded)
	assert(pool.size() == 6)
	assert(not catalog.set_enabled(db, excluded, pool[0], false))
	var previous: Array = db.scenario.get("location_pool", []).duplicate()
	db.scenario["location_pool"] = pool
	for seed_value in [11, 23, 42]:
		var match_game := GameController.new()
		match_game.setup(db, seed_value)
		assert(match_game.locations.size() == 6)
		for location in match_game.locations:
			assert(pool.has(location.id) and not excluded.has(location.id))
		match_game.abandon()
	db.scenario["location_pool"] = previous
	var path := "user://location_pool_test.cfg"
	assert(catalog.save_excluded(excluded, path))
	assert(catalog.load_excluded(db, path) == excluded)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not excluded.is_empty():
		assert(catalog.set_enabled(db, excluded, excluded[0], true))
		assert(catalog.enabled_ids(db, excluded).size() == 7)


func _check_expansion_locations() -> void:
	var library := EffectLibrary.new()
	var count := 0
	for entry in db.locations.values():
		if not entry.has("expansion"):
			continue
		count += 1
		var l := LocationState.from_dict(entry, 0)
		assert(l.slots >= 2 and l.slots <= 5 and l.start_tokens.size() <= l.slots)
		assert(ResourceLoader.exists(l.texture))
		assert(not l.end_of_turn_effects.is_empty() or l.exchange_after > 0)
		for effect in l.end_of_turn_effects:
			assert(library.has_op(effect.op))
	assert(count == 66)
