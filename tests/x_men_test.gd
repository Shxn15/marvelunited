extends SceneTree
## X-Men (Season 2): starting hands, henchmen health per team size, the four villains'
## own rules (Hunted, Juggernaut's path, Use Cerebro, Senator Kelly) and the new
## locations, on real card data.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
var db := ContentDB.new()
var original: Dictionary
var games: Array = []


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_test_content()
	_test_starting_hand()
	_test_henchman_health()
	_test_blank_specials()
	_test_sabretooth()
	_test_juggernaut()
	_test_magneto()
	_test_mystique()
	_test_locations()
	_test_gold_team()
	_test_blue_team()
	for g: GameController in games:
		g.abandon()
	games.clear()
	print("X_MEN_OK")
	quit()


func _game(villain: String, heroes: Array, seed_value := 7, pool: Array = []) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.villain = villain
	db.scenario.heroes = heroes
	# Without the locations of later seasons, which would change every shuffle.
	db.scenario.location_pool = pool if not pool.is_empty() else preload("res://scripts/core/location_pool.gd").enabled_ids(db, []).filter(
		func(id: String) -> bool: return db.locations[id].get("season") != "Season 3")
	var g := GameController.new()
	games.append(g)
	g.setup(db, seed_value)
	return g


func _settle(g: GameController, prefer: Array = []) -> void:
	for i in 400:
		if g.game_over:
			return
		if g.waiting:
			g.resume_presentation()
		elif not g.pending.is_empty():
			var pick := 0
			for word in prefer:
				var found := -1
				for j in g.pending.options.size():
					if str(g.pending.options[j].get("label", "")).to_lower().contains(str(word).to_lower()):
						found = j
						break
				if found >= 0:
					pick = found
					break
			g.resolve_choice(pick)
		elif not g._queue.is_empty():
			g.process()
		else:
			return


## Ends turns until a hero is about to play a card.
func _to_play(g: GameController) -> void:
	for i in 40:
		_settle(g)
		if g.game_over or g.phase == GameController.Phase.HERO_PLAY:
			return
		if g.phase == GameController.Phase.HERO_ACTIONS:
			g.perform({"kind": "end_turn", "use_location": false})


## Every hero stands with three cards and no protection (the opening turn may differ).
func _reset_heroes(g: GameController) -> void:
	for hero: HeroState in g.heroes:
		hero.ko = false
		hero.invulnerable = false
		while hero.hand.size() < 3 and not hero.deck.is_empty():
			hero.hand.append(hero.deck.draw())


func _test_content() -> void:
	for id in ["wolverine", "beast", "cyclops", "jean_grey", "storm", "professor_x", "magneto_hero", "mystique_hero", "juggernaut_hero"]:
		var d: Dictionary = db.heroes[id]
		assert(d.season == "Season 2" and d.expansion == "X-Men", id)
		assert(ResourceLoader.exists("res://assets/heroes/%s/portrait.webp" % id), id)
	for id in ["sabretooth", "juggernaut", "magneto", "mystique"]:
		var d: Dictionary = db.villains[id]
		assert(d.season == "Season 2" and d.expansion == "X-Men", id)
		for art in [d.dashboard, d.back]:
			assert(ResourceLoader.exists(art), art)
	var xmen: Array = db.locations.keys().filter(func(id: String) -> bool: return db.locations[id].get("expansion") == "X-Men")
	assert(xmen.size() == 8)
	assert(RosterCatalog.season(db.heroes.wolverine) == "Season 2")


## Wolverine's Healing Factor and both Metamorph cards are in the opening hand.
func _test_starting_hand() -> void:
	for s in [3, 11, 29]:
		var g := _game("ultron", ["wolverine", "mystique_hero", "juggernaut_hero"], s)
		var names := func(h: HeroState) -> Array: return h.hand.map(func(c: HeroCard) -> String: return c.name)
		assert("Healing Factor" in names.call(g.heroes[0]))
		assert(names.call(g.heroes[1]).count("Metamorph") == 2)
		assert("Protecting the Weaklings" in names.call(g.heroes[2]))
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain": "ultron", "heroes": ["wolverine", "mystique_hero", "beast"], "solo": true}, true)
	var solo := GameController.new()
	games.append(solo)
	solo.setup(db, 5)
	var hand: Array = solo.heroes[0].hand.map(func(c: HeroCard) -> String: return c.name)
	assert("Healing Factor" in hand and hand.count("Metamorph") == 2)


## "#heroes + 2" henchmen (Avalanche, Pyro, Toad) and Destiny "#heroes + 1".
func _test_henchman_health() -> void:
	for t: Dictionary in db.villains.mystique.threats:
		if t.get("henchman", false):
			for n in [2, 3, 4]:
				var card := ThreatCard.from_dict(t, n)
				var extra := 1 if t.id == "mystique_destiny" else 2
				assert(card.remaining_health() == n + extra, t.id)
	var g := _game("mystique", ["storm", "beast", "cyclops"])
	for loc: LocationState in g.locations:
		if loc.threat != null and loc.threat.henchman:
			assert(loc.threat.remaining_health() >= 4)


## Seal of Cyttorak: specials of a hero starting there count as blank.
func _test_blank_specials() -> void:
	var g := _game("juggernaut", ["cyclops", "beast"])
	_settle(g)
	var h := g.active_hero()
	for t: Dictionary in db.villains.juggernaut.threats:
		if "blank_specials" in t.get("passives", []):
			g.locations[h.location].threat = ThreatCard.from_dict(t)
	var card := HeroCard.from_dict(db.heroes.cyclops.deck[8], "cyclops")
	h.hand.insert(0, card)
	g.perform({"kind": "play", "index": 0})
	_settle(g)
	assert(g.turn.special_used, "Seal of Cyttorak blanks the special")


func _test_sabretooth() -> void:
	# Keep the original setup. A changed shuffle can KO the hunted hero before this test starts.
	var pool: Array = preload("res://scripts/core/location_pool.gd").enabled_ids(db, []).filter(
		func(id): return db.locations[id].get("expansion") not in ["Deadpool","The Horsemen of Apocalypse","X-Men First Class","X-Force"] and db.locations[id].get("season") != "Season 3")
	var g := _game("sabretooth", ["wolverine", "beast", "storm"], 7, pool)
	_settle(g)
	var rules: VillainBehaviour = g.villain.behaviour
	rules.hunted = 0
	rules.start_hero = 0
	_reset_heroes(g)
	# Hunter Senses moves to the hunted hero.
	var card := MasterPlanCard.from_dict(db.villains.sabretooth.master_plan[6])
	g.heroes[0].location = 2
	g.villain.location = 4
	g.villain.deck.cards.push_front(card)
	g._play_plan()
	_settle(g)
	assert(g.villain.location == 2)
	# The hunted hero's K.O. passes the token on; the last pass back loses.
	g.heroes[0].hand.clear()
	g._knock_out(g.heroes[0])
	_settle(g)
	assert(rules.hunted == 1 and not g.game_over)
	g.heroes[1].hand.clear()
	g._knock_out(g.heroes[1])
	_settle(g)
	g.heroes[2].hand.clear()
	g._knock_out(g.heroes[2])
	_settle(g)
	assert(g.game_over and not g.won, "the token returned to the starting hero")
	# Regenerative Factor heals at the end of his turn, never above the start.
	g = _game("sabretooth", ["wolverine", "beast"])
	_settle(g)
	g.villain.health = g.villain.max_health - 2
	g.storyline.append({"type": "villain", "card": MasterPlanCard.from_dict(db.villains.sabretooth.master_plan[0])})
	g.storyline.append({"type": "villain", "card": MasterPlanCard.from_dict(db.villains.sabretooth.master_plan[1])})
	g.storyline.append({"type": "villain", "card": MasterPlanCard.from_dict(db.villains.sabretooth.master_plan[3])})
	g._villain_turn_end()
	assert(g.villain.health == g.villain.max_health)


func _test_juggernaut() -> void:
	var g := _game("juggernaut", ["beast", "cyclops", "storm"])
	_settle(g)
	for loc: LocationState in g.locations:
		loc.tokens.clear()
		loc.threat = null
	_reset_heroes(g)
	for i in 3:
		g.heroes[i].location = i + 1
	var before: Array = g.heroes.map(func(h: HeroState) -> int: return h.hand.size())
	g.villain.location = 0
	g.villain.deck.cards.push_front(MasterPlanCard.from_dict(db.villains.juggernaut.master_plan[0]))
	g._villain_turn()
	_settle(g)
	# Moved 0 -> 2: heroes at 1 and 2 are hit, the hero at 3 is not.
	assert(g.villain.location == 2)
	assert(g.heroes[0].hand.size() == before[0] - 1 and g.heroes[1].hand.size() == before[1] - 1)
	assert(g.heroes[2].hand.size() == before[2])
	# A K.O. adds a face-down plan instead of the BAM!.
	var story := g.storyline.size()
	g.heroes[2].hand.clear()
	g._knock_out(g.heroes[2])
	_settle(g)
	assert(g.storyline.size() == story + 1 and g.storyline.back().get("facedown", false))
	# Crimson Cosmo Armor brings a cleared Avatar back clockwise.
	var avatar: Dictionary = db.villains.juggernaut.threats[0]
	g.locations[4].threat = ThreatCard.from_dict(avatar)
	g.locations[4].threat.cleared = true
	g.villain.behaviour.effect(g, "armor_cw", {})
	assert(g.locations[3].has_active_threat() and g.locations[3].threat.id == avatar.id)
	assert(g.locations[4].threat == null)


func _test_magneto() -> void:
	var g := _game("magneto", ["storm", "beast"])
	_settle(g)
	assert(g.missions.any(func(m: Dictionary) -> bool: return m.counter == "cerebro" and m.slots == 3))
	assert(not g.missions.any(func(m: Dictionary) -> bool: return m.counter == Sym.CIVILIAN))
	# Use Cerebro: one heroic plus one move action add a pair.
	_to_play(g)
	var h := g.active_hero()
	h.hand.insert(0, HeroCard.from_dict({"id": "fixture", "name": "Fixture", "symbols": [Sym.MOVE, Sym.HEROIC]}, h.id))
	g.perform({"kind": "play", "index": 0})
	_settle(g)
	var used := false
	for a: Dictionary in g.get_actions():
		if a.kind == "use_cerebro":
			g.perform(a)
			used = true
			break
	_settle(g)
	assert(used and g.missions.filter(func(m: Dictionary) -> bool: return m.counter == "cerebro")[0].progress == 1)
	assert(g.remaining(Sym.MOVE) == 0 and g.remaining(Sym.HEROIC) == 0)
	# No civilian left anywhere: the heroes lose.
	for loc: LocationState in g.locations:
		loc.tokens = loc.tokens.filter(func(t: String) -> bool: return t != Sym.CIVILIAN)
	g.process()
	assert(g.game_over and not g.won)
	# Helmet: hero specials are blank, the first hit each hero turn is ignored.
	g = _game("magneto", ["storm", "beast"])
	_settle(g)
	g.villain.behaviour.helmet = true
	assert(g.specials_blank())
	g.villain_damageable = true
	for loc: LocationState in g.locations:
		loc.threat = null
	var health := g.villain.health
	g.damage_villain(1)
	assert(g.villain.health == health)
	g.damage_villain(1)
	assert(g.villain.health == health - 1)


func _test_mystique() -> void:
	var g := _game("mystique", ["storm", "beast"])
	_settle(g)
	var rules: VillainBehaviour = g.villain.behaviour
	assert(rules.kelly >= 0 and rules.kelly < 6)
	# A hero takes Kelly along.
	_to_play(g)
	_reset_heroes(g)
	var h := g.active_hero()
	h.location = rules.kelly
	g.move_hero(h, (rules.kelly + 1) % 6)
	_settle(g, ["mitnehmen"])
	assert(rules.kelly == h.location)
	# Damage aimed at Kelly's location with no hero there: the heroes lose.
	for hero: HeroState in g.heroes:
		hero.location = (rules.kelly + 3) % 6
	rules.hit(g, rules.kelly, 1)
	assert(g.game_over and not g.won)
	# A K.O. moves Kelly counter-clockwise and adds a face-down plan, no BAM!.
	g = _game("mystique", ["storm", "beast"])
	_settle(g)
	rules = g.villain.behaviour
	_reset_heroes(g)
	var kelly: int = rules.kelly
	var story := g.storyline.size()
	g.heroes[1].hand.clear()
	g._knock_out(g.heroes[1])
	_settle(g)
	assert(rules.kelly == posmod(kelly - 1, 6) and g.storyline.size() == story + 1)
	# Hiding in Plain Sight: damage to Mystique hits the next henchman clockwise.
	g.villain_damageable = true
	for loc: LocationState in g.locations:
		loc.threat = null
	var threats: Array = db.villains.mystique.threats
	g.locations[g.villain.location].threat = ThreatCard.from_dict(threats[0], 2)
	var next := (g.villain.location + 2) % 6
	g.locations[next].threat = ThreatCard.from_dict(threats[4], 2)
	var health := g.villain.health
	g.damage_villain(1)
	assert(g.villain.health == health and g.locations[next].threat.remaining_health() == 3)


func _test_locations() -> void:
	var g := _game("ultron", ["storm", "beast"], 7, ["sentinel_space_station", "xavier_institute", "genosha", "hangar_bay", "asteroid_m", "muir_island"])
	_settle(g)
	var h: HeroState = g.heroes[0]
	var other: HeroState = g.heroes[1]
	var index := func(id: String) -> int:
		for loc: LocationState in g.locations:
			if loc.id == id:
				return loc.index
		return -1
	for loc: LocationState in g.locations:
		loc.threat = null
	# Hangar Bay: one action token of the player's choice.
	var hangar: LocationState = g.locations[index.call("hangar_bay")]
	h.location = hangar.index
	var tokens: int = h.total_tokens()
	g.queue_effects(hangar.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g, ["angriff"])
	assert(h.total_tokens() == tokens + 1 and h.tokens[Sym.ATTACK] >= 1)
	# Asteroid M: one damage to a thug anywhere.
	var asteroid: LocationState = g.locations[index.call("asteroid_m")]
	var far: LocationState = g.locations[(asteroid.index + 3) % 6]
	far.tokens = [Sym.THUG]
	h.location = asteroid.index
	g.queue_effects(asteroid.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g, [far.name])
	assert(far.count(Sym.THUG) == 0)
	# Muir Island: another hero here or next door draws.
	var muir: LocationState = g.locations[index.call("muir_island")]
	h.location = muir.index
	other.location = g.neighbors(muir.index)[0]
	var hand: int = other.hand.size()
	g.queue_effects(muir.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g)
	assert(other.hand.size() == hand + 1)
	# Sentinel Space Station: a card under the deck pays for a storyline swap.
	var station: LocationState = g.locations[index.call("sentinel_space_station")]
	h.location = station.index
	while h.hand.size() < 3:
		h.hand.append(h.deck.draw())
	var played := HeroCard.from_dict({"id": "fixture", "name": "Fixture", "symbols": [Sym.MOVE]}, h.id)
	g.storyline.append({"type": "hero", "card": played, "hero": h})
	var deck: int = h.deck.size()
	g.queue_effects(station.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g, ["·", "#"])
	assert(h.deck.size() == deck + 1 and played in h.hand)


## X-Men Gold Team: Colossus' starting hand, Sebastian Shaw, Stunned and the new locations.
func _test_gold_team() -> void:
	for id in ["archangel", "bishop", "colossus", "forge", "iceman"]:
		assert(db.heroes[id].expansion == "X-Men Gold Team" and db.heroes[id].season == "Season 2", id)
	assert(db.villains.sebastian_shaw.expansion == "X-Men Gold Team")
	var g := _game("sebastian_shaw", ["colossus", "iceman", "forge"], 13)
	assert("Organic Steel Body" in g.heroes[0].hand.map(func(c: HeroCard) -> String: return c.name))
	_settle(g)
	_reset_heroes(g)
	# At most 1 damage per hero turn; the hero who hits him takes 2.
	_to_play(g)
	var h := g.active_hero()
	h.invulnerable = false
	h.hand.insert(0, HeroCard.from_dict({"id": "fixture", "name": "Fixture", "symbols": [Sym.MOVE]}, h.id))
	g.perform({"kind": "play", "index": 0})
	_settle(g)
	g.villain_damageable = true
	for loc: LocationState in g.locations:
		loc.threat = null
	var hand := h.hand.size()
	var health := g.villain.health
	g.damage_villain(2)
	_settle(g)
	assert(g.villain.health == health - 1 and h.hand.size() == hand - 2)
	g.damage_villain(1)
	assert(g.villain.health == health - 1)
	# Hellfire Club Power heals a hurt henchman.
	var rook := ThreatCard.from_dict(db.villains.sebastian_shaw.threats[2], 3)
	g.locations[1].threat = rook
	rook.progress[Sym.ATTACK] = 2
	g.villain.behaviour.effect(g, "power", {})
	assert(rook.remaining_health() == 3)
	# A stunned henchman skips its BAM! in the villain turn.
	g.phase = GameController.Phase.VILLAIN
	g.stunned.append(rook)
	assert(VillainTurn.stunned(g, rook) and not VillainTurn.stunned(g, g.villain))
	g._villain_turn_end()
	assert(g.stunned.is_empty())
	# Crisis: a random card, then every crisis token is gone.
	g = _game("sebastian_shaw", ["bishop", "archangel"], 21)
	_settle(g)
	_reset_heroes(g)
	_to_play(g)
	var next := g.active_hero()
	g.add_crisis(next, 2)
	g._random_card()
	_settle(g)
	assert(not g.crisis_tokens.has(next), "crises are dropped after the random card")
	# Locations: Limbo delays the villain, Hellfire Club Building defeats a henchman.
	g = _game("sebastian_shaw", ["bishop", "archangel"], 7, ["chandilar", "krakoa", "limbo", "hellfire_club_building", "genosha", "x_jet"])
	_settle(g)
	_reset_heroes(g)
	var by_id := {}
	for loc: LocationState in g.locations:
		by_id[loc.id] = loc
	h = g.heroes[0]
	var limbo: LocationState = by_id.limbo
	h.location = limbo.index
	limbo.threat = null
	var delay := g.villain_delay
	g.queue_effects(limbo.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g, ["·"])
	assert(g.villain_delay == delay + 1)
	var club: LocationState = by_id.hellfire_club_building
	h.location = club.index
	var target: LocationState = by_id.krakoa
	target.threat = ThreatCard.from_dict(db.villains.sebastian_shaw.threats[0], 2)
	var threats := g.missions.filter(func(m: Dictionary) -> bool: return m.counter == "threat")[0].progress as int
	g.queue_effects(club.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g, [target.name, "·"])
	assert(not target.has_active_threat())
	assert(g.missions.filter(func(m: Dictionary) -> bool: return m.counter == "threat")[0].progress == threats)


## X-Men Blue Team: Mister Sinister (villain and hero) and the new locations.
func _test_blue_team() -> void:
	for id in ["banshee", "gambit", "jubilee", "psylocke", "rogue", "mister_sinister_hero"]:
		assert(db.heroes[id].expansion == "X-Men Blue Team" and db.heroes[id].season == "Season 2", id)
	var hero_game := _game("ultron", ["mister_sinister_hero", "rogue"], 4)
	assert("Master Geneticist" in hero_game.heroes[0].hand.map(func(c: HeroCard) -> String: return c.name))
	# The pool of the Blue Team release, so later sets do not change the shuffle.
	var pool: Array = preload("res://scripts/core/location_pool.gd").enabled_ids(db, []).filter(
		func(id): return db.locations[id].get("expansion") not in ["Deadpool","The Horsemen of Apocalypse","X-Men First Class","X-Force"] and db.locations[id].get("season") != "Season 3")
	var g := _game("mister_sinister", ["gambit", "jubilee", "banshee"], 9, pool)
	_settle(g)
	var rules: VillainBehaviour = g.villain.behaviour
	for hero: HeroState in g.heroes:
		assert(rules.samples(hero) == 4, "12 samples shared by three heroes")
	# A hero without DNA samples has blank specials.
	var h: HeroState = g.heroes[0]
	rules.dna[h] = 0
	assert(g.specials_blank(h) and not g.specials_blank(g.heroes[1]))
	rules.dna[h] = 2
	# BAM!: everyone steps one location closer, then one sample is taken there.
	_reset_heroes(g)
	g.villain.location = 0
	h.location = 2
	g.heroes[1].location = 5
	g.heroes[2].location = 0
	var before: int = rules.collected
	rules.effect(g, "bam", {})
	_settle(g)
	assert(h.location == 1 and g.heroes[1].location == 0 and g.heroes[2].location == 0)
	assert(rules.collected == before + 1)
	# Nine samples: the heroes lose.
	rules.collected = 8
	rules.dna[g.heroes[2]] = 1
	rules.take(g, g.heroes[2])
	assert(g.game_over and not g.won)
	# Telepathy threat: specials stay blank until the hero's next turn.
	g = _game("mister_sinister", ["gambit", "jubilee"], 11, pool)
	_settle(g)
	_to_play(g)
	var active := g.active_hero()
	assert(not active.specials_blanked or g.locations[active.location].has_passive("blank_specials_lasting"))
	# Master Manipulator (hero): the chooser picks the other hero's next card.
	g.forced_pick[g.heroes[(g.current_hero + 1) % 2]] = active
	g.perform({"kind": "play", "index": 0})
	_settle(g)
	_to_play(g)
	assert(g.forced_pick.is_empty())
	# Locations.
	g = _game("ultron", ["gambit", "jubilee"], 7, ["excalibur_lighthouse", "savage_land", "madripoor", "mojoverse", "genosha", "x_jet"])
	_settle(g)
	_reset_heroes(g)
	var by_id := {}
	for loc: LocationState in g.locations:
		by_id[loc.id] = loc
		loc.threat = null
	h = g.heroes[0]
	var savage: LocationState = by_id.savage_land
	h.location = savage.index
	var tokens: int = h.total_tokens()
	g.queue_effects(savage.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g, ["·"])
	assert(h.total_tokens() == tokens + 2 and h.tokens[Sym.ATTACK] >= 1 and h.tokens[Sym.MOVE] >= 1)
	var madripoor: LocationState = by_id.madripoor
	h.location = madripoor.index
	var hand: int = h.hand.size()
	var deck: int = h.deck.size()
	g.queue_effects(madripoor.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g)
	assert(h.hand.size() == hand and h.deck.size() == deck)
	var mojo: LocationState = by_id.mojoverse
	h.location = mojo.index
	g.turn = {"performed_at": {mojo.index: 3}}
	var wild: int = h.tokens[Sym.WILD]
	g.queue_effects(mojo.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g)
	assert(h.tokens[Sym.WILD] == wild + 1)
	g.turn = {}
	hand = h.hand.size()
	g.queue_effects(mojo.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g)
	assert(h.hand.size() == hand - 1)
	g.turn = {}
