extends SceneTree
## X-Men First Class: Scarlet Witch & Quicksilver (two figures with their own health,
## two movements, two BAM!s, Reality Warping, Superhuman Speed, the three threats) and
## the three new locations, on real card data.

var db := ContentDB.new()
var original: Dictionary
var games: Array = []


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_test_content()
	_test_setup()
	_test_movement_and_bam()
	_test_damage_and_win()
	_test_threats()
	_test_special_cards()
	_test_ko_and_freeze()
	_test_locations()
	for g: GameController in games:
		g.abandon()
	games.clear()
	print("FIRST_CLASS_OK")
	quit()


func _game(heroes: Array, seed_value := 7, villain := "scarlet_witch_quicksilver", pool: Array = []) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.villain = villain
	db.scenario.heroes = heroes
	if not pool.is_empty():
		db.scenario.location_pool = pool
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
				for j in g.pending.options.size():
					if str(g.pending.options[j].get("label", "")).to_lower().contains(str(word).to_lower()):
						pick = j
						break
			g.resolve_choice(pick)
		elif not g._queue.is_empty():
			g.process()
		else:
			return


## A quiet table: no tokens, no threats in play, every hero with three cards at 0.
func _quiet(g: GameController) -> void:
	_settle(g)
	for loc: LocationState in g.locations:
		loc.tokens.clear()
		if loc.threat != null:
			loc.threat.cleared = true
	for h: HeroState in g.heroes:
		h.ko = false
		h.invulnerable = false
		h.location = 0
		while h.hand.size() < 3 and not h.deck.is_empty():
			h.hand.append(h.deck.draw())
	g.villain_damageable = true
	g.storyline.clear()


func _plan(g: GameController, number: int) -> MasterPlanCard:
	for entry: Dictionary in db.villains.scarlet_witch_quicksilver.master_plan:
		if entry.id == "scarlet_witch_quicksilver_%d" % number:
			return MasterPlanCard.from_dict(entry)
	return null


## Resolves `card` as the next master plan.
func _reveal(g: GameController, card: MasterPlanCard) -> void:
	g.villain.deck.cards.push_front(card)
	g._add_steps([g._play_plan])
	_settle(g)


func _test_content() -> void:
	for id in ["angel", "beast_first_class", "cyclops_first_class", "iceman_first_class", "marvel_girl"]:
		var d: Dictionary = db.heroes[id]
		assert(d.season == "Season 2" and d.expansion == "X-Men First Class", id)
		assert(d.deck.size() == 12 and ResourceLoader.exists("res://assets/heroes/%s/portrait.webp" % id), id)
	var v: Dictionary = db.villains.scarlet_witch_quicksilver
	assert(v.expansion == "X-Men First Class" and v.master_plan.size() == 12 and v.threats.size() == 6)
	for art in [v.dashboard, v.back, "res://assets/textures/scarlet_witch_quicksilver/quicksilver/back.tres",
			"res://assets/textures/scarlet_witch_quicksilver/scarlet_witch/back.tres"]:
		assert(ResourceLoader.exists(art), art)
	for id in ["island_m", "cape_citadel", "xaviers_school"]:
		assert(db.locations[id].expansion == "X-Men First Class" and ResourceLoader.exists(db.locations[id].texture), id)


func _test_setup() -> void:
	for team: Array in [["angel", "marvel_girl"], ["angel", "marvel_girl", "beast_first_class"], ["angel", "marvel_girl", "beast_first_class", "iceman_first_class"]]:
		var g := _game(team)
		var witch: VillainCompanion = g.villain.behaviour.companions(g)[0]
		var expected: Array = {2: [3, 2], 3: [4, 3], 4: [6, 4]}[team.size()]
		assert(g.villain.max_health == expected[0] and witch.max_health == expected[1], str(team.size()))
		assert(g.villain.name == "Quicksilver" and witch.name == "Scarlet Witch")


func _test_movement_and_bam() -> void:
	var g := _game(["angel", "marvel_girl", "beast_first_class"], 3)
	_quiet(g)
	var rules: VillainBehaviour = g.villain.behaviour
	var witch: VillainCompanion = rules.companions(g)[0]
	g.villain.location = 0
	witch.location = 0
	var hands := g.heroes.map(func(h: HeroState) -> int: return h.hand.size())
	g.heroes[0].location = 1   # Scarlet Witch's neighbour after her move, and on Quicksilver's path
	g.heroes[1].location = 4   # only on Quicksilver's path
	g.heroes[2].location = 5   # away from both
	# Plan 4: Scarlet Witch 2, Quicksilver 3, BAM!, civilians 1/2/1 around Quicksilver.
	_reveal(g, _plan(g, 4))
	assert(witch.location == 2 and g.villain.location == 3, "%d %d" % [witch.location, g.villain.location])
	assert(g.heroes[0].hand.size() == hands[0] - 2, "SW and QS BAM")
	assert(g.heroes[1].hand.size() == hands[1], "not on the path")
	assert(g.heroes[2].hand.size() == hands[2])
	assert(g.locations[3].count(Sym.CIVILIAN) == 2 and g.locations[2].count(Sym.CIVILIAN) == 1 and g.locations[4].count(Sym.CIVILIAN) == 1)


func _test_damage_and_win() -> void:
	var g := _game(["angel", "marvel_girl"], 5)
	_quiet(g)
	var rules: VillainBehaviour = g.villain.behaviour
	var witch: VillainCompanion = rules.companions(g)[0]
	var h := g.active_hero()
	g.villain.location = 0
	witch.location = 0
	g.phase = GameController.Phase.HERO_ACTIONS
	g.turn = {"pool": {Sym.MOVE: 0, Sym.ATTACK: 9, Sym.HEROIC: 0, Sym.WILD: 0}, "spent": {}, "pool_spent": {}, "card": h.hand[0]}
	var attacks := g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == "attack_companion")
	assert(attacks.size() == 1 and attacks[0].id == witch.id)
	# Quicksilver down: the match goes on, he stays on the board and cannot be hit.
	g.damage_villain(g.villain.health)
	_settle(g)
	assert(not g.game_over and g.villain.health == 0 and not g.can_damage_villain())
	# Scarlet Witch down as well: the heroes win.
	for i in witch.max_health:
		g.perform(g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == "attack_companion")[0])
		_settle(g)
	assert(g.game_over and g.won)


func _test_threats() -> void:
	var g := _game(["angel", "marvel_girl"], 6)
	_quiet(g)
	var rules: VillainBehaviour = g.villain.behaviour
	var witch: VillainCompanion = rules.companions(g)[0]
	var data: Array = db.villains.scarlet_witch_quicksilver.threats
	# The shuffled opening plan can be Superhuman Speed. Its protection ends
	# before testing Sibling Bond in isolation on the next villain turn.
	rules.on_villain_turn(g)
	# Sibling Bond: both stay at 1 health while it is in play.
	g.locations[5].threat = ThreatCard.from_dict(data[1], 2)
	assert(g.has_threat_rule("no_win"))
	g.damage_villain(9)
	rules.damage_companion(g, witch, 9)
	assert(g.villain.health == 1 and witch.health == 1 and not g.game_over)
	assert(not g.can_damage_companion(witch))
	g.locations[5].threat.cleared = true
	# Chaos Magic: a hero starting the turn there plays at random and adds a heroic token.
	var chaos := ThreatCard.from_dict(data[0], 2)
	g.locations[0].threat = chaos
	g.queue_effects(chaos.effects, {"location": 0, "threat": chaos, "hero": g.heroes[0]})
	_settle(g)
	assert(chaos.progress[Sym.HEROIC] == 1 and g.locations[0].has_passive("random_play"))
	# Troubled Loyalty: clearing it delays the next villain turn by one card.
	var loyalty := ThreatCard.from_dict(data[2], 2)
	g.locations[1].threat = loyalty
	var delay := g.villain_delay
	loyalty.cleared = true
	g._threat_cleared(g.locations[1])
	assert(g.villain_delay == delay + 1)


func _test_special_cards() -> void:
	var g := _game(["angel", "marvel_girl"], 8)
	_quiet(g)
	var rules: VillainBehaviour = g.villain.behaviour
	var witch: VillainCompanion = rules.companions(g)[0]
	# Superhuman Speed: every hero takes 1 damage, Quicksilver none until the next villain turn.
	g.villain.location = 0
	var hands := g.heroes.map(func(h: HeroState) -> int: return h.hand.size())
	_reveal(g, _plan(g, 11))
	assert(g.villain.location == 0, "6 steps around the ring")
	for h: HeroState in g.heroes:
		assert(h.hand.size() == hands[h.index] - 1)
	assert(not g.can_damage_villain())
	rules.on_villain_turn(g)
	assert(g.can_damage_villain())
	# Reality Warping: facedown plans back into the deck, everyone back at the start,
	# both healed, hands refilled from the start of the storyline.
	g.villain.health = 1
	witch.health = 0
	g.villain.location = 2
	witch.location = 4
	g.storyline.append({"type": "villain", "card": _plan(g, 1), "facedown": true})
	var hero: HeroState = g.heroes[0]
	var early: HeroCard = hero.hand.pop_back()
	g.storyline.push_front({"type": "hero", "card": early, "hero": hero})
	hero.location = 3
	var own := g.storyline.filter(func(e: Dictionary) -> bool: return e.type == "hero" and e.hero == hero).size()
	var refill := mini(3, hero.hand.size() + own)
	var deck := g.villain.deck.cards.size()
	_reveal(g, _plan(g, 9))
	assert(g.villain.health == g.villain.max_health and witch.health == witch.max_health)
	assert(g.villain.location == rules.start and witch.location == rules.start)
	assert(hero.location == rules.hero_start and early in hero.hand and hero.hand.size() == refill)
	assert(g.villain.deck.cards.size() == deck + 1, "facedown plan shuffled back")


func _test_ko_and_freeze() -> void:
	var g := _game(["iceman_first_class", "marvel_girl"], 9)
	_quiet(g)
	var rules: VillainBehaviour = g.villain.behaviour
	var witch: VillainCompanion = rules.companions(g)[0]
	# K.O.: no BAM!, a master plan goes facedown to the storyline instead.
	var before := g.storyline.size()
	g._knock_out(g.heroes[1])
	_settle(g)
	assert(g.storyline.size() == before + 1 and g.storyline.back().get("facedown", false))
	# Freeze! on Scarlet Witch: she skips her next move.
	g.villain.location = 0
	witch.location = 0
	g.storyline.clear()
	var iceman: HeroState = g.heroes[0]
	iceman.location = 0
	g.queue_effects([{"op": "freeze_villain"}], {"hero": iceman, "location": 0})
	_settle(g, ["scarlet"])
	assert(witch.held)
	_reveal(g, _plan(g, 7))
	assert(witch.location == 0 and g.villain.location == 4 and not witch.held)


func _test_locations() -> void:
	var g := _game(["angel", "marvel_girl"], 7, "ultron", ["island_m", "cape_citadel", "xaviers_school", "genosha", "x_jet", "krakoa"])
	_settle(g)
	var by_id := {}
	for loc: LocationState in g.locations:
		by_id[loc.id] = loc
		loc.threat = null
		loc.tokens.clear()
	var h: HeroState = g.heroes[0]
	var other: HeroState = g.heroes[1]
	# Island M: a hand card under the deck for a wild token.
	var island: LocationState = by_id.island_m
	h.location = island.index
	var wild: int = h.tokens[Sym.WILD]
	var hand := h.hand.size()
	g.queue_effects(island.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g)
	assert(h.tokens[Sym.WILD] == wild + 1 and h.hand.size() == hand - 1)
	# Cape Citadel: only with a civilian here, 1 damage to a thug here or next door.
	var cape: LocationState = by_id.cape_citadel
	h.location = cape.index
	var next: int = g.neighbors(cape.index)[0]
	g.locations[next].add_token(Sym.THUG)
	assert(not LocationEffects.Expansion.available(g, cape, h, cape.end_of_turn_effects[0]))
	cape.add_token(Sym.CIVILIAN)
	g.queue_effects(cape.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g)
	assert(g.locations[next].count(Sym.THUG) == 0)
	# Xavier's School: another hero here draws up to 3 cards or takes a token.
	var school: LocationState = by_id.xaviers_school
	h.location = school.index
	other.location = school.index
	while other.hand.size() > 1:
		other.deck.cards.push_front(other.hand.pop_back())
	g.queue_effects(school.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g, [other.name, "karten"])
	assert(other.hand.size() == 3)
	g.queue_effects(school.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g, [other.name, "angriff"])
	assert(other.tokens[Sym.ATTACK] >= 1)
