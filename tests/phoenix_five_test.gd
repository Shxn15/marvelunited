extends SceneTree
## Phoenix Five: Train Hope, the K.O. rule, every villain's BAM!, overflow, plans and
## threats, the campaign (health, Phoenix Force cards, inherited BAM!s, banned heroes,
## progress) and Hope Summers' Denying, on real card data.

const Campaign := preload("res://scripts/core/phoenix_campaign.gd")
const COLOSSUS := "colossus_phoenix"
const CYCLOPS := "cyclops_phoenix"
const EMMA := "emma_frost_phoenix"
const MAGIK := "magik_phoenix"
const NAMOR := "namor_phoenix"
const SAVE := "user://phoenix_five_test.cfg"

var db := ContentDB.new()
var original: Dictionary
var games: Array = []


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_test_content()
	_test_train_hope()
	_test_knock_out()
	_test_colossus()
	_test_cyclops()
	_test_emma_frost()
	_test_barred_actions()
	_test_magik()
	_test_namor()
	_test_campaign_setup()
	_test_inherited_bams()
	_test_phoenix_force()
	_test_progress()
	_test_denying()
	_test_forecast()
	_test_campaign_games()
	for g: GameController in games:
		g.abandon()
	games.clear()
	print("PHOENIX_FIVE_OK")
	quit()


func _game(villain: String, heroes: Array = ["storm", "hulk"], defeated: Variant = null, seed_value := 7) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.villain = villain
	db.scenario.heroes = heroes
	if defeated != null:
		db.scenario.phoenix = {"defeated": defeated, "team": heroes}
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
			g.resolve_choice(_pick(g.pending.options, prefer))
		elif not g._queue.is_empty():
			g.process()
		else:
			return


func _pick(options: Array, prefer: Array) -> int:
	for word in prefer:
		for j in options.size():
			if str(options[j].get("label", "")).to_lower().contains(str(word).to_lower()):
				return j
	return 0


## A quiet table: no tokens, no threats, villain at 3, every hero with three cards at 0.
func _quiet(g: GameController) -> void:
	_settle(g)
	for loc: LocationState in g.locations:
		loc.tokens.clear()
		loc.end_blocked = false
		if loc.threat != null:
			loc.threat.cleared = true
	g.crisis_tokens.clear()
	for h: HeroState in g.heroes:
		h.ko = false
		h.location = 0
		h.removed.clear()
		while h.hand.size() > 3:
			h.deck.put_bottom(h.hand.pop_back())
		while h.hand.size() < 3 and not h.deck.is_empty():
			h.hand.append(h.deck.draw())
	g.villain.location = 3
	g.villain.behaviour.armored = false
	g.villain_damageable = true
	g.storyline.clear()


func _actions(g: GameController, pool: Dictionary) -> void:
	g.phase = GameController.Phase.HERO_ACTIONS
	g.turn = {"pool": {Sym.MOVE: 0, Sym.ATTACK: 0, Sym.HEROIC: 0, Sym.WILD: 0}, "spent": {}, "pool_spent": {},
		"card": g.active_hero().hand[0], "special_used": true}
	g.turn.pool.merge(pool, true)


func _offer(g: GameController, kind: String) -> Dictionary:
	for a: Dictionary in g.get_actions():
		if a.kind == kind:
			return a
	return {}


func _threat(g: GameController, index: int, villain: String, passive_or_name: String) -> ThreatCard:
	for data: Dictionary in db.villains[villain].threats:
		if data.name == passive_or_name or passive_or_name in data.get("passives", []):
			g.locations[index].threat = ThreatCard.from_dict(data, g.heroes.size())
			return g.locations[index].threat
	assert(false, passive_or_name)
	return null


func _rule(g: GameController, key: String, location := -1) -> void:
	g._add_steps([g.villain.behaviour.effect.bind(g, key, {"location": g.villain.location if location < 0 else location})])
	g.process()


func _hands(g: GameController) -> Array:
	return g.heroes.map(func(h: HeroState) -> int: return h.hand.size())


func _test_content() -> void:
	var ids := Campaign.villains(db)
	assert(ids == [COLOSSUS, CYCLOPS, EMMA, MAGIK, NAMOR])
	for id: String in ids:
		var v: Dictionary = db.villains[id]
		assert(v.expansion == "Phoenix Five" and v.season == "Season 2" and v.master_plan.size() == 12 and v.threats.size() == 6, id)
		assert(ResourceLoader.exists(v.dashboard) and ResourceLoader.exists(v.back), id)
		assert(v.health == {"2": 4, "3": 4, "4": 4} or v.health == {"2": 4.0, "3": 4.0, "4": 4.0}, id)
		assert(VillainBehaviour.for_villain(id) is PhoenixVillain, id)
		for hero: String in v.get("hero_ids", []):
			assert(db.heroes.has(hero), hero)
	assert(db.heroes.hope_summers.deck.size() == 12 and db.heroes.hope_summers.mutant)
	var force := Campaign.force_cards(db)
	assert(force.size() == 6)
	for card: Dictionary in force:
		assert(int(card.requirements.wild) == 3)
		for passive in card.get("passives", []):
			assert(Passives.known(passive))


## A move plus an attack action place one pair; three pairs complete the first mission.
func _test_train_hope() -> void:
	var g := _game(NAMOR)
	_quiet(g)
	var mission: Dictionary = g.missions.filter(func(m: Dictionary) -> bool: return m.counter == "train_hope")[0]
	assert(mission.slots == 3 and not g.missions.any(func(m: Dictionary) -> bool: return m.counter == Sym.THUG))
	_actions(g, {Sym.MOVE: 2})
	assert(_offer(g, "train_hope").is_empty())
	_actions(g, {Sym.MOVE: 1, Sym.ATTACK: 1})
	g.perform(_offer(g, "train_hope"))
	assert(mission.progress == 1 and g.remaining(Sym.MOVE) == 0 and g.remaining(Sym.ATTACK) == 0 and g.active_hero().location == 0)
	_actions(g, {Sym.WILD: 2})
	g.perform(_offer(g, "train_hope"))
	assert(mission.progress == 2 and g.remaining(Sym.WILD) == 0)
	# A saved attack marker pays before the printed joker.
	_actions(g, {Sym.MOVE: 1, Sym.WILD: 1})
	g.active_hero().tokens[Sym.ATTACK] = 1
	g.perform(_offer(g, "train_hope"))
	assert(mission.complete and g.remaining(Sym.WILD) == 1 and g.active_hero().tokens[Sym.ATTACK] == 0)
	assert(g.villain_interval == 2 and _offer(g, "train_hope").is_empty())
	# Thugs can still be defeated, without progress anywhere.
	g.locations[0].add_token(Sym.THUG)
	_actions(g, {Sym.ATTACK: 1})
	g.perform(_offer(g, "attack_thug"))
	assert(g.locations[0].tokens.is_empty() and g.missions_completed == 1)


## A K.O. adds a face-down plan and no BAM!.
func _test_knock_out() -> void:
	var g := _game(NAMOR)
	_quiet(g)
	g.heroes[1].location = 3
	var other: int = g.heroes[1].hand.size()
	var deck := g.villain.deck.size()
	g._add_steps([g.damage_hero.bind(g.heroes[0], 3)])
	g.process()
	_settle(g)
	assert(g.heroes[0].ko or g.heroes[0].hand.size() > 0)
	assert(g.villain.deck.size() == deck - 1 and g.storyline.any(func(e: Dictionary) -> bool: return e.type == "villain" and e.get("facedown", false)))
	assert(g.heroes[1].hand.size() >= other, "kein BAM! bei K.O.")


func _test_colossus() -> void:
	var g := _game(COLOSSUS)
	_quiet(g)
	g.queue_effects(g.villain.bam_effects, {"location": 3})
	g.process()
	assert(g.villain.behaviour.armored)
	_actions(g, {})
	g.damage_villain(1)
	assert(g.villain.health == 4)
	g.damage_villain(1)
	assert(g.villain.health == 3)
	g.villain.behaviour.on_villain_turn(g)
	assert(not g.villain.behaviour.armored)
	# Avatar of Cyttorak: 2 damage to one hero, 1 to every other one there.
	_quiet(g)
	for h: HeroState in g.heroes:
		h.location = 3
	g.locations[3].threat = ThreatCard.from_dict(db.villains[COLOSSUS].threats[0], 2)
	g._add_steps([g._trigger_threat.bind(g.locations[3])])
	g.process()
	_settle(g, ["hulk"])
	assert(_hands(g) == [2, 1], str(_hands(g)))
	# Restraining Power: the fullest hand shrinks to one card.
	_quiet(g)
	for h: HeroState in g.heroes:
		h.location = 3
	g.heroes[0].hand.append(g.heroes[0].deck.draw())
	_rule(g, "restrain")
	_settle(g)
	assert(_hands(g) == [1, 3], str(_hands(g)))
	# Overflow: one more plan face down.
	var before := g.storyline.size()
	g.queue_effects(g.villain.overflow_effects, {"location": 3})
	g.process()
	assert(g.storyline.size() == before + 1 and g.storyline.back().facedown)


func _test_cyclops() -> void:
	var g := _game(CYCLOPS, ["storm", "hulk", "thor"])
	_quiet(g)
	g.heroes[0].location = 2
	g.heroes[1].location = 4
	g.heroes[2].location = 3
	g.trigger_bam(true)
	g.process()
	_settle(g)
	assert(_hands(g) == [2, 2, 3], str(_hands(g)))
	# Only the Guilty Run: 2 damage opposite, none with Cyclops, 1 elsewhere.
	_quiet(g)
	g.heroes[1].location = 1
	g.heroes[2].location = 3
	_rule(g, "guilty")
	_settle(g)
	assert(_hands(g) == [1, 2, 3], str(_hands(g)))
	# Phoenix Power: away from Cyclops, then 1 damage opposite.
	_quiet(g)
	g.heroes[1].location = 1
	g.heroes[2].location = 4
	_rule(g, "phoenix_power")
	_settle(g)
	assert(g.heroes.map(func(h: HeroState) -> int: return h.location) == [0, 0, 5])
	assert(_hands(g) == [2, 2, 3], str(_hands(g)))
	_rule(g, "gain_health")
	assert(g.villain.health == 5 and g.villain.max_health == 5)
	# Mutants and others take extra damage on their own threat only.
	for row: Array in [["extra_damage_humans", 1, 2], ["extra_damage_mutants", 2, 1]]:
		_quiet(g)
		_threat(g, 0, CYCLOPS, row[0])
		assert(HeroDamage.extra_damage(g, g.heroes[0]) + 1 == row[1] and HeroDamage.extra_damage(g, g.heroes[1]) + 1 == row[2], row[0])
	# Building a Better World: one civilian here and at both neighbours.
	_quiet(g)
	_threat(g, 3, CYCLOPS, "Building a Better World")
	g._add_steps([g._trigger_threat.bind(g.locations[3])])
	g.process()
	_settle(g)
	assert(g.locations.map(func(l: LocationState) -> int: return l.count(Sym.CIVILIAN)) == [0, 0, 1, 1, 1, 0])


func _test_emma_frost() -> void:
	var g := _game(EMMA, ["storm", "hulk", "thor"])
	_quiet(g)
	g.heroes[0].location = 3
	g.heroes[1].location = 2
	g.heroes[2].location = 2
	g.trigger_bam(true)
	g.process()
	_settle(g, ["thor"])
	assert(g.crisis_tokens.get(g.heroes[0]) == 1 and g.crisis_tokens.get(g.heroes[2]) == 1 and not g.crisis_tokens.has(g.heroes[1]))
	_quiet(g)
	_threat(g, 3, EMMA, "end_crisis")
	_threat(g, 2, EMMA, "end_crisis")
	_threat(g, 0, EMMA, "end_crisis")
	_rule(g, "hunger")
	assert(g.villain.health == 6)
	var decks := g.heroes.map(func(h: HeroState) -> int: return h.deck.size())
	_rule(g, "sins")
	for h: HeroState in g.heroes:
		assert(h.deck.size() == decks[h.index] - 1 and h.removed.size() == 1)
	# Crisis at the start of the turn: a random card, then all crises are gone.
	_quiet(g)
	g.current_hero = 0
	g.crisis_tokens[g.heroes[0]] = 2
	g._add_steps([g._start_hero_turn])
	g.process()
	_settle(g)
	assert(g.phase == GameController.Phase.HERO_ACTIONS and not g.crisis_tokens.has(g.heroes[0]))
	# Psionic Blasts: down to one card before the draw.
	_quiet(g)
	_threat(g, 0, EMMA, "Psionic Blasts")
	g._add_steps([g._start_hero_turn])
	g.process()
	_settle(g)
	assert(g.phase == GameController.Phase.HERO_PLAY and g.heroes[0].hand.size() == 2, str(_hands(g)))


## Altering Perceptions: the barred action is gone for this turn, everything else stays.
func _test_barred_actions() -> void:
	for row: Array in [["no_move_actions", "move"], ["no_heroic_actions", "rescue"], ["no_attack_actions", "attack_thug"]]:
		var g := _game(EMMA)
		_quiet(g)
		g.current_hero = 0
		_threat(g, 0, EMMA, row[0])
		g.locations[0].add_token(Sym.CIVILIAN)
		g.locations[0].add_token(Sym.THUG)
		g._add_steps([g._start_hero_turn])
		g.process()
		_settle(g)
		g.perform({"kind": "play", "index": 0})
		_settle(g)
		g.turn.pool = {Sym.MOVE: 1, Sym.ATTACK: 1, Sym.HEROIC: 1, Sym.WILD: 1}
		for other: String in ["move", "rescue", "attack_thug"]:
			assert(_offer(g, other).is_empty() == (other == row[1]), "%s: %s" % row)
		assert(_offer(g, "train_hope").is_empty() == (row[1] != "rescue"))
	var g := _game(EMMA)
	_quiet(g)
	_threat(g, 0, EMMA, "no_wild_actions")
	_actions(g, {Sym.WILD: 3})
	g.turn["barred"] = HeroTurn.barred_symbols(g.locations[0])
	assert(g.remaining(Sym.WILD) == 0 and _offer(g, "move").is_empty() and _offer(g, "threat").is_empty())
	# A marker pays although a printed joker lies in the pool.
	g.active_hero().tokens[Sym.MOVE] = 1
	g.perform(_offer(g, "move"))
	assert(g.active_hero().tokens[Sym.MOVE] == 0 and g.turn.pool[Sym.WILD] == 3)


func _test_magik() -> void:
	var g := _game(MAGIK)
	_quiet(g)
	g.current_hero = 0
	var old: HeroState = g.heroes[0]
	old.tokens[Sym.WILD] = 1
	old.location = 2
	g.damage_hero(old, 3)
	g.process()
	_settle(g, ["Thor"])
	if g.heroes[0] == old:
		g.current_hero = 0
		g._add_steps([g._start_hero_turn])
		g.process()
		_settle(g, ["Thor"])
	assert(old.eliminated and old.tokens[Sym.WILD] == 0 and g.villain.ko_count == 1)
	assert(g.heroes[0].id != old.id and g.heroes[0].location == 2 and g.heroes[0].hand.size() == 4, "%s %s" % [g.heroes[0].id, _hands(g)])
	assert(not g.game_over)
	g.villain.ko_count = 3
	g._knock_out(g.heroes[1])
	assert(g.game_over and not g.won)
	# Limbo Is My Playground hits heroes with a threat only.
	g = _game(MAGIK)
	_quiet(g)
	g.heroes[1].location = 1
	_threat(g, 1, MAGIK, "Limbo Prison")
	_rule(g, "playground")
	_settle(g)
	assert(_hands(g) == [3, 2])
	# Demons Rise returns the cleared demons clockwise from Magik.
	_quiet(g)
	g.villain.behaviour.cleared.clear()
	for i in [0, 1]:
		_threat(g, i, MAGIK, "Limbo Demons")
		g.locations[i].threat.cleared = true
		g._threat_cleared(g.locations[i])
	_threat(g, 4, MAGIK, "Limbo Prison")
	_rule(g, "demons_rise")
	var demons := g.locations.map(func(l: LocationState) -> bool: return l.has_active_threat() and l.threat.name == "Limbo Demons")
	assert(demons == [false, false, false, false, false, true] or demons == [true, false, false, false, false, true], str(demons))
	assert(g.villain.behaviour.cleared.is_empty())


func _test_namor() -> void:
	var g := _game(NAMOR)
	_quiet(g)
	g.locations[3].add_token(Sym.CIVILIAN)
	g.locations[3].add_token(Sym.CIVILIAN)
	g.locations[3].add_token(Sym.THUG)
	_rule(g, "flood")
	_settle(g)
	assert(g.locations[3].tokens == [Sym.THUG] and g.crisis_tokens.get(g.locations[3]) == 1 and g.locations[3].end_blocked)
	assert(not g.locations[3].end_of_turn_available())
	assert(g.can_damage_villain())
	_threat(g, 3, NAMOR, "underwater")
	assert(not g.can_damage_villain())
	g.heroes[0].location = 3
	assert(HeroDamage.extra_damage(g, g.heroes[0]) == 1)
	g.crisis_tokens.clear()
	assert(g.can_damage_villain() and HeroDamage.extra_damage(g, g.heroes[0]) == 0)
	# Imperius Rex grows with its copies in the storyline.
	_quiet(g)
	g.heroes[0].location = 3
	for card: MasterPlanCard in db.villains[NAMOR].master_plan.slice(8, 10).map(func(d: Dictionary) -> MasterPlanCard: return MasterPlanCard.from_dict(d)):
		g.storyline.append({"type": "villain", "card": card})
	_rule(g, "imperius")
	_settle(g)
	assert(_hands(g) == [1, 3])


func _test_campaign_setup() -> void:
	for seed_value in range(1, 25):
		var g := _game(MAGIK, ["storm", "hulk", "thor"], [NAMOR, EMMA, COLOSSUS], seed_value)
		assert(g.villain.max_health == 7 and g.villain.hero_crisis_play == "random_all")
		var burning := g.locations.filter(func(l: LocationState) -> bool: return l.threat.name == "Phoenix Force")
		assert(burning.size() == 3, "seed %d" % seed_value)
		assert(not burning.any(func(l: LocationState) -> bool: return l.index == g.villain.hero_start), "seed %d" % seed_value)
	var first := _game(MAGIK, ["storm", "hulk"], [])
	assert(first.villain.max_health == 4 and Campaign.battle(first) == 1 and first.villain.behaviour.inherited_bams(first).is_empty())


## All defeated BAM!s follow the villain's own one, the latest first.
func _test_inherited_bams() -> void:
	var g := _game(MAGIK, ["storm", "hulk"], [NAMOR, CYCLOPS, COLOSSUS])
	assert(g.villain.behaviour.inherited_bams(g).map(func(b: Dictionary) -> String: return b.id) == [COLOSSUS, CYCLOPS, NAMOR])
	_quiet(g)
	g.heroes[0].location = 3
	g.heroes[1].location = 2
	var from := g.log_lines.size()
	g.trigger_bam(true)
	g.process()
	_settle(g)
	# Magik 1, Cyclops 1 for the neighbour, Namor 1 for the hero with the villain.
	assert(_hands(g) == [1, 2], str(_hands(g)))
	assert(g.villain.behaviour.armored)
	var order := g.log_lines.slice(from).filter(func(l: String) -> bool: return "BAM!" in l)
	assert(order.size() == 4 and "Colossus" in order[1] and "Cyclops" in order[2] and "Namor" in order[3], str(order))


func _test_phoenix_force() -> void:
	var cards := Campaign.force_cards(db)
	# Special effects are blank for this one turn, on the storyline as well.
	var g := _game(NAMOR, ["storm", "hulk"], [CYCLOPS])
	_quiet(g)
	g.current_hero = 0
	g.locations[0].threat = ThreatCard.from_dict(cards.filter(func(c: Dictionary) -> bool: return "blank_specials_turn" in c.get("passives", []))[0])
	g._add_steps([g._start_hero_turn])
	g.process()
	_settle(g)
	assert(g.specials_blank(g.heroes[0]) and not g.specials_blank(g.heroes[1]))
	g.perform({"kind": "play", "index": 0})
	_settle(g)
	g.heroes[0].location = 1
	assert(g.turn.special_used and g.specials_blank(g.heroes[0]))
	g.perform({"kind": "end_turn", "use_location": false})
	_settle(g)
	assert(not g.heroes[0].specials_blanked_turn)
	# Only jokers clear it.
	_quiet(g)
	g.current_hero = 0
	g.locations[0].threat = ThreatCard.from_dict(cards[0])
	_actions(g, {Sym.HEROIC: 3})
	assert(_offer(g, "threat").is_empty())
	_actions(g, {Sym.WILD: 3})
	for i in 3:
		g.perform(_offer(g, "threat"))
	assert(g.locations[0].threat.cleared)
	assert(g.missions.filter(func(m: Dictionary) -> bool: return m.counter == "threat")[0].progress == 1)


func _test_progress() -> void:
	var state := {"defeated": [NAMOR], "team": ["storm", "hulk"]}
	assert(Campaign.candidates(db, state) == [COLOSSUS, CYCLOPS, EMMA, MAGIK])
	assert(Campaign.banned(db, state) == ["colossus", "cyclops", "cyclops_first_class"])
	assert(Campaign.banned(db, {"defeated": [CYCLOPS]}) == ["colossus"])
	db.scenario = original.duplicate(true)
	assert(not Campaign.configure(db, state, NAMOR, ["storm", "hulk"], []))
	assert(not Campaign.configure(db, state, MAGIK, ["storm", "colossus"], []))
	assert(Campaign.configure(db, state, MAGIK, ["storm", "hulk"], []))
	assert(db.scenario.villain == MAGIK and db.scenario.phoenix.defeated == [NAMOR])
	var g := _game(MAGIK, ["storm", "hulk"], [NAMOR])
	_settle(g)
	assert(Campaign.checkpoint(g).is_empty())
	g._win("Test")
	var next := Campaign.checkpoint(g)
	assert(next == {"defeated": [NAMOR, MAGIK], "team": ["storm", "hulk"]})
	assert(Campaign.save_point(next, SAVE) and Campaign.load_point(SAVE) == next)
	assert(Campaign.save_point({}, SAVE) and Campaign.load_point(SAVE).is_empty())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	# A defeat ends the campaign, and so does the fifth win.
	g = _game(MAGIK, ["storm", "hulk"], [NAMOR])
	g._lose("Test")
	assert(Campaign.checkpoint(g).is_empty())
	g = _game(MAGIK, ["storm", "hulk"], [NAMOR, EMMA, CYCLOPS, COLOSSUS])
	assert(g.villain.max_health == 8)
	g._win("Test")
	assert(Campaign.checkpoint(g).is_empty())


## Denying: the next plan lies face down, the top one is gone, Hope's card is flipped.
func _test_denying() -> void:
	var g := _game(NAMOR, ["hope_summers", "hulk"])
	_quiet(g)
	g.current_hero = 0
	g.phase = GameController.Phase.HERO_PLAY
	g.turn = {}
	var card := HeroCard.from_dict(db.heroes.hope_summers.deck[8], "hope_summers")
	g.heroes[0].hand.insert(0, card)
	g.perform({"kind": "play", "index": 0})
	_settle(g)
	g.perform({"kind": "special"})
	assert(g.skip_next_plan)
	var plans := g.villain.deck.size()
	var at := g.villain.location
	g._add_steps([g._play_plan])
	g.process()
	_settle(g)
	assert(g.villain.deck.size() == plans - 2 and g.villain.location == at)
	assert(g.storyline.back().facedown and g.storyline.filter(func(e: Dictionary) -> bool: return e.card == card)[0].facedown)


func _test_forecast() -> void:
	var g := _game(NAMOR, ["storm", "hulk"], [CYCLOPS])
	_quiet(g)
	g.heroes[0].location = 2
	var risks := DangerForecast.totals(DangerForecast.at_risk(g))
	assert(risks.get(g.heroes[0]) == 1 and not risks.has(g.heroes[1]))


## Whole bot games of every battle: each ends by the rules, with all inherited effects.
func _test_campaign_games() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ids := Campaign.villains(db)
	for i in ids.size():
		for count in range(1, 5):
			var older := []
			for k in count:
				older.append(ids[(i + 1 + k) % ids.size()])
			var g := _game(ids[i], ["hope_summers", "storm", "hulk"].slice(0, 2 + count % 2), older, 40 + i * 7 + count)
			for step in 1500:
				if g.game_over:
					break
				if not g.pending.is_empty():
					g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
				else:
					g.perform(preload("res://tests/bot.gd").choose(g, g.get_actions(), rng))
			assert(g.game_over, "%s nach %s" % [ids[i], older])
