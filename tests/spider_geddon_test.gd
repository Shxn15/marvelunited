extends SceneTree
## Spider-Geddon: content, equipment, the cards that start on top or at the bottom, heroes who are
## replaced, the four villains, the eight locations, and whole games at random with all of it.

const HEROES := {"silk":["Organic Webbing", "Silk-Sense"], "symbiote_spider_man":["Spider-Sense"], "spider_man_noir":["Black Suit"],
	"peni_parker":["Metal Armor"], "scarlet_spider":["Spider-Sense"], "spider_punk":[],
	"superior_spider_man_hero":["Spider-Bots", "Spider-Bot Decoys"], "anti_venom_hero":["Webbing Generation"]}
const GEAR := {"peni_parker":3, "scarlet_spider":1, "spider_punk":1, "superior_spider_man_hero":2}
const VILLAINS := ["superior_spider_man", "anti_venom", "spot", "morlun"]
const PLACES := ["great_weaver_temple", "horizon_labs", "japan", "las_vegas", "loomworld", "parker_residence", "sims_tower", "spider_island"]
var db := ContentDB.new()
var original: Dictionary


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_content()
	_bottom_card()
	_equipment()
	_battery()
	_guards_in_a_row()
	_superior()
	_anti_venom()
	_spot()
	_morlun()
	_locations()
	_tokens_told()
	_saves()
	_random_games()
	print("SPIDER_GEDDON_OK")
	quit()


func _game(heroes: Array, villain := "ultron", rules := {}, training := true, seed_value := 17) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain":villain, "heroes":heroes, "challenges":rules, "training":training, "location_pool":PLACES.duplicate()}, true)
	var g := GameController.new()
	g.setup(db, seed_value)
	_settle(g)
	return g


func _settle(g: GameController, prefer := []) -> void:
	g.process()
	for i in 300:
		if g.waiting:
			g.resume_presentation()
		elif g.pending.is_empty() or g.game_over:
			return
		else:
			var pick := 0
			for word: String in prefer:
				for k in g.pending.options.size():
					if word in str(g.pending.options[k].label):
						pick = k
			g.resolve_choice(pick)


func _clear(g: GameController) -> void:
	for loc: LocationState in g.locations:
		loc.tokens.clear()
		loc.slots = 8
		loc.threat = null
		loc.shelter = 0
	for h: HeroState in g.heroes:
		h.location = 0


func _step(g: GameController, step: Callable, prefer := []) -> void:
	g._add_steps([step])
	_settle(g, prefer)


func _rule(g: GameController, rule: String, location := -1, extra := {}, prefer := []) -> void:
	var ctx := {"location":location if location >= 0 else g.villain.location}
	ctx.merge(extra)
	_step(g, g.effects.execute.bind(g, {"op":"villain_rule", "rule":rule}, ctx), prefer)


func _play(g: GameController, h: HeroState, title: String) -> void:
	g.current_hero = h.index
	g.turn = {}
	g.phase = GameController.Phase.HERO_PLAY
	for c: HeroCard in h.hand + h.deck.cards:
		if c.name == title:
			h.deck.cards.erase(c)
			h.hand.erase(c)
			h.hand.push_front(c)
			break
	g.perform({"kind":"play", "index":0})
	_settle(g)


func _do(g: GameController, kind: String, prefer := [], extra := {}) -> bool:
	for a: Dictionary in g.get_actions():
		if a.kind == kind and extra.keys().all(func(k: String) -> bool: return a.get(k) == extra[k]):
			g.perform(a)
			_settle(g, prefer)
			return true
	return false


func _content() -> void:
	for id: String in HEROES:
		var d: Dictionary = db.heroes[id]
		assert(d.season == "Season 3" and d.expansion == "Spider-Geddon" and d.deck.size() == 12, id)
		var first: Array = d.deck.filter(func(c: Dictionary) -> bool: return c.get("starting_hand", false))
		assert(first.map(func(c: Dictionary) -> String: return c.name) == HEROES[id], id)
		assert(d.get("equipment", []).size() == GEAR.get(id, 0), id)
		for card: Dictionary in d.get("equipment", []):
			assert(ResourceLoader.exists(card.art) and ResourceLoader.exists(card.back), card.id)
		assert(ResourceLoader.exists("res://assets/heroes/%s/portrait.webp" % id), id)
	for id: String in VILLAINS:
		var v: Dictionary = db.villains[id]
		assert(v.master_plan.size() == 12 and v.threats.size() == 6 and v.super_villain_tokens.size() >= 3, id)
		for card: Dictionary in v.master_plan + v.threats:
			assert(ResourceLoader.exists(card.art), card.id)
	for id: String in PLACES:
		assert(db.locations[id].expansion == "Spider-Geddon" and ResourceLoader.exists(db.locations[id].texture), id)
	for token: String in ["spider_bot", "target", "stunned", "delayed", "accelerated", "random_card", "equipment", "equipment_used", "spot_a", "spot_f"]:
		assert(ResourceLoader.exists("res://assets/textures/tokens/%s.svg" % token), token)


func _bottom_card() -> void:
	for seed_value in [3, 4, 5]:
		var g := _game(["superior_spider_man_hero", "silk"], "ultron", {}, true, seed_value)
		var h: HeroState = g.heroes[0]
		assert(h.deck.cards.back().name == "Final Understanding")
		assert(HEROES.superior_spider_man_hero.all(func(title: String) -> bool: return h.hand.any(func(c: HeroCard) -> bool: return c.name == title)))
	# In the hand it is the only card that can be played.
	var g := _game(["superior_spider_man_hero", "silk"])
	var h: HeroState = g.heroes[0]
	h.hand.append(h.deck.cards.pop_back())
	assert(g.get_actions().size() == 1 and h.hand[g.get_actions()[0].index].name == "Final Understanding")


func _equipment() -> void:
	var plain := _game(["scarlet_spider", "silk"])
	assert(plain.heroes[0].equipment.is_empty() and plain.heroes[0].hand.size() + plain.heroes[0].deck.size() == 12)
	var g := _game(["scarlet_spider", "silk", "superior_spider_man_hero"], "ultron", {"equipment":true})
	_clear(g)
	var h: HeroState = g.heroes[0]
	var all: Array = h.hand + h.deck.cards
	assert(h.equipment.size() == 1 and all.size() == 11 and not all.any(func(c: HeroCard) -> bool: return c.symbols == [Sym.WILD, Sym.WILD]))
	assert(g.heroes[1].hand.size() + g.heroes[1].deck.size() == 12, "without equipment the deck stays whole")
	_play(g, h, "Great Power")
	g.locations[1].add_token(Sym.CIVILIAN)
	assert(_do(g, "equipment", ["heranziehen"]))
	assert(g.locations[0].count(Sym.CIVILIAN) == 1 and g.locations[1].tokens.is_empty() and not h.equipment[0].faceup)
	assert(not _do(g, "equipment"))
	# Recharge at the start of a turn, for one token of any kind.
	h.tokens[Sym.HEROIC] = 1
	_step(g, g._start_hero_turn, ["Heldentat-Marker"])
	assert(h.equipment[0].faceup and h.total_tokens() == 0)
	_play(g, h, "Great Responsibility")
	assert(_do(g, "equipment", ["Bewegung"]) and g.remaining(Sym.MOVE) == 3)
	# Horizon Labs: his arms for her... for the web-shooters of somebody else.
	var superior: HeroState = g.heroes[2]
	assert(Equipment.can_share(g, superior))
	_step(g, g.effects.execute.bind(g, {"op":"share_equipment"}, {"hero":superior, "location":0}), ["Mechanical"])
	assert(h.equipment[0].faceup and superior.equipment.filter(func(c: EquipmentCard) -> bool: return c.faceup).size() == 1)
	_play(g, superior, "Parker Industries")
	assert(_do(g, "equipment", ["Bewegung"]))


func _battery() -> void:
	var g := _game(["peni_parker", "silk"], "ultron", {"equipment":true})
	_clear(g)
	var peni: HeroState = g.heroes[0]
	_play(g, peni, "Webs")
	assert(_do(g, "battery") and g.remaining(Sym.WILD) == 1 and peni.equipment.size() == 2 and not _do(g, "battery"))
	_play(g, peni, "Safety Net")
	assert(not _do(g, "battery"))
	g.locations[1].add_token(Sym.CIVILIAN)
	assert(_do(g, "battery") and g.rescued_total == 1)
	_play(g, peni, "Robot Strength")
	g.locations[0].threat = ThreatCard.from_dict({"id":"foe", "name":"Foe", "henchman":true, "health":4})
	assert(not _do(g, "battery"), "first she has to hit somebody")
	assert(_do(g, "threat") and _do(g, "battery") and g.locations[0].threat.remaining_health() == 2 and peni.equipment.is_empty())


## Two protections of one hero work one after the other.
func _guards_in_a_row() -> void:
	var g := _game(["peni_parker", "silk"])
	_clear(g)
	var peni: HeroState = g.heroes[0]
	_play(g, peni, "Metal Armor")
	g.locations[0].shelter = 2
	var hand := peni.hand.size()
	g.villain.resolving = true
	_step(g, g.damage_hero.bind(peni, 3), ["Ja", "2 Heldentat"])
	assert(peni.hand.size() == hand and g.locations[0].shelter == 0)
	g.locations[1].threat = ThreatCard.from_dict({"id":"x", "passives":["unpreventable"]})
	g.locations[0].shelter = 2
	peni.invulnerable = true
	_step(g, g.damage_hero.bind(peni, 1))
	assert(peni.hand.size() == hand - 1 and g.locations[0].shelter == 2)


func _superior() -> void:
	var g := _game(["silk", "peni_parker", "spider_punk"], "superior_spider_man")
	var villain: VillainBehaviour = g.villain.behaviour
	assert(g.villain.health == 5)
	for step: int in [-2, 2]:
		assert(g.locations[posmod(g.villain.location + step, 6)].spider_bots == 1)
	_clear(g)
	for loc: LocationState in g.locations:
		loc.spider_bots = 0
	g.villain.location = 2
	g.heroes[0].location = 2
	g.heroes[1].location = 1
	var hands := g.heroes.map(func(h: HeroState) -> int: return h.hand.size())
	g.locations[4].spider_bots = 1
	for token: String in [Sym.CIVILIAN, Sym.CIVILIAN, Sym.THUG]:
		g.locations[4].add_token(token)
	_rule(g, "bam")
	assert(g.heroes.map(func(h: HeroState) -> int: return h.hand.size()) == [hands[0] - 2, hands[1] - 1, hands[2]])
	assert(g.locations[4].tokens == [Sym.CIVILIAN] and villain.done == {Sym.CIVILIAN:1, Sym.THUG:1, "threat":0} and g.rescued_total == 0)
	assert(g.locations[2].spider_bots == 1)
	_rule(g, "army", 2)
	assert(g.locations[3].spider_bots == 1)
	# A place without room fills his missions, piece by piece.
	g.locations[0].slots = 0
	for n in 2:
		_step(g, g.place_token.bind(0, Sym.THUG))
	assert(villain.done[Sym.THUG] == 3)
	# The heroes take a bot away with an action.
	_play(g, g.heroes[2], "Search & Destroy")
	g.heroes[2].location = 3
	assert(_do(g, "remove_spider_bot", [], {"symbol":Sym.ATTACK}) and g.locations[3].spider_bots == 0)
	# Cards turned down by Unparalleled Genius come back when it is cleared.
	assert(not g.storyline.back().get("facedown", false))
	_rule(g, "genius", 3)
	assert(g.storyline.any(func(e: Dictionary) -> bool: return e.get("facedown", false) and e.hero == g.heroes[2]))
	var genius := ThreatCard.from_dict(db.villains.superior_spider_man.threats[3])
	_step(g, villain.on_threat_cleared.bind(g, genius))
	assert(not g.storyline.any(func(e: Dictionary) -> bool: return e.get("facedown", false)))
	# A knock-out brings a threat token, no BAM!; the second full mission ends it.
	var lines := g.log_lines.size()
	g._knock_out(g.heroes[1])
	_settle(g)
	assert(villain.done.threat == 1 and not g.log_lines.slice(lines).any(func(l: String) -> bool: return "BAM!" in l))
	villain.done.threat = 4
	villain.done[Sym.CIVILIAN] = 8
	assert(not g.game_over)
	villain.advance(g, Sym.CIVILIAN)
	assert(g.game_over and not g.won)


func _anti_venom() -> void:
	for team in [2, 3, 4]:
		var sized := _game(["silk", "peni_parker", "spider_punk", "scarlet_spider"].slice(0, team), "anti_venom", {}, false)
		assert(sized.villain.plot_max == team + 4 and sized.villain.health == team * 2)
		assert(sized.storyline.filter(func(e: Dictionary) -> bool: return e.type == "villain")[0].card.name == "Cleansing")
	var g := _game(["silk", "spider_punk"], "anti_venom")
	_clear(g)
	g.villain.location = 0
	g.villain.plot_value = 0
	var silk: HeroState = g.heroes[0]
	var punk: HeroState = g.heroes[1]
	punk.location = 3
	assert(silk.hand[0].has_special())
	var hand := silk.hand.size()
	_rule(g, "bam")
	assert(silk.hand.size() == hand - 1 and g.villain.plot_value == 1)
	# Without such a card: damage, and one in the storyline is turned over.
	_play(g, silk, "Silk-Sense")
	silk.hand = silk.hand.filter(func(c: HeroCard) -> bool: return not c.has_special())
	while silk.hand.size() < 2:
		silk.hand.append(HeroCard.from_dict({"id":"plain", "symbols":["move"]}, "silk"))
	hand = silk.hand.size()
	_rule(g, "bam")
	assert(silk.hand.size() == hand - 1 and g.storyline.back().facedown and g.villain.plot_value == 2)
	# He takes no token while Body Cleansing lies there; nobody moves in his turn under Power Negation.
	g.locations[2].threat = ThreatCard.from_dict(db.villains.anti_venom.threats[0])
	g.add_crisis(g.villain)
	assert(not g.crisis_tokens.has(g.villain))
	g.locations[2].threat = ThreatCard.from_dict(db.villains.anti_venom.threats[2])
	g.villain.resolving = true
	g.move_hero(silk, 4)
	assert(silk.location == 0)
	g.villain.resolving = false
	# Symbiote Mutation: a cleared threat comes back at his place or behind it.
	g.locations[0].threat = ThreatCard.from_dict(db.villains.anti_venom.threats[1])
	g.villain.behaviour.cleared = ["camouflage_2"]
	_rule(g, "mutation")
	assert(g.locations[1].threat.id == "camouflage_2" and g.villain.behaviour.cleared.is_empty())


func _spot() -> void:
	var g := _game(["silk", "spider_punk", "peni_parker"], "spot")
	var spot: VillainBehaviour = g.villain.behaviour
	assert(spot.holes.size() == 6 and g.crisis_tokens[g.villain] == 4 and g.villain.health == 3)
	_clear(g)
	g.villain_damageable = true
	g.villain.location = spot.holes.E.index
	g.heroes[0].location = spot.holes.F.index
	g.heroes[1].location = spot.holes.F.index
	g.heroes[2].location = spot.holes.B.index
	# Two hits: he flees past the heroes, F to A and then past B to C.
	_step(g, g.damage_villain.bind(2))
	assert(g.crisis_tokens[g.villain] == 2 and g.villain.health == 3 and spot.letter_at(g.villain.location) == "C")
	_step(g, g.damage_villain.bind(3))
	assert(not g.crisis_tokens.has(g.villain) and g.villain.health == 2)
	# Nobody beside him: BAM! reaches the next letter with heroes.
	g.villain.location = spot.holes.C.index
	var hand: int = g.heroes[0].hand.size()
	_rule(g, "bam", -1, {}, ["Silk"])
	assert(g.heroes[0].hand.size() == hand - 1)
	for card: MasterPlanCard in g.villain.deck.cards:
		assert(spot.movement_target(g, card) == spot.holes[card.order[0]].index)
	var plans := g.villain.deck.size()
	g._knock_out(g.heroes[2])
	assert(g.villain.deck.size() == plans - 1 and g.storyline.back().facedown)
	_settle(g)
	g.locations[1].threat = ThreatCard.from_dict(db.villains.spot.threats[3])
	for h: HeroState in g.heroes:
		h.location = 3
	var cards: int = g.heroes[0].hand.size() + g.heroes[1].hand.size()
	_rule(g, "overflow", 1)
	assert(g.heroes[0].hand.size() + g.heroes[1].hand.size() == cards - 1)


func _morlun() -> void:
	var g := _game(["silk", "spider_punk", "peni_parker"], "morlun", {}, false)
	assert(g.locations[0].id == "loomworld" and g.locations[3].id == "sims_tower" and g.villain.location == 0)
	assert(g.storyline[0].card.name == "Life Force Absorption" and g.heroes[0].location == 3)
	g = _game(["silk", "spider_punk", "peni_parker"], "morlun")
	_clear(g)
	g.villain.location = 1
	var silk: HeroState = g.heroes[0]
	var foe := ThreatCard.from_dict(db.villains.morlun.threats[1])
	g.locations[0].threat = foe
	g.crisis_tokens[silk] = 2
	silk.tokens[Sym.WILD] = 1
	g.storyline.append({"type":"villain", "card":MasterPlanCard.from_dict(db.villains.morlun.master_plan[8])})
	g._knock_out(silk)
	_settle(g)
	assert(silk.eliminated and foe.remaining_health() == 5 and g.villain.health == 8 and not g.crisis_tokens.has(silk))
	g.current_hero = 0
	_step(g, g._start_hero_turn, ["Human Torch"])
	var fresh: HeroState = g.heroes[0]
	assert(fresh.id == "human_torch" and fresh.location == g.villain.hero_start and fresh.hand.size() == 4 and fresh.tokens[Sym.WILD] == 1)
	assert("silk" in g.removed_heroes)
	# Fierce Hunting: marked heroes cannot prevent it, afterwards the crises are gone.
	var punk: HeroState = g.heroes[1]
	punk.location = 1
	punk.invulnerable = true
	g.crisis_tokens[punk] = 1
	g.villain.resolving = true
	var hand := punk.hand.size()
	_rule(g, "hunting")
	assert(punk.hand.size() == hand - 2 and not g.crisis_tokens.has(punk))
	g.villain.resolving = false
	# Karn rides on to the heroes, Bora strikes next door.
	g.locations[0].threat = null
	g.locations[2].threat = ThreatCard.from_dict(db.villains.morlun.threats[4])
	g.heroes[2].location = 4
	fresh.location = 3
	hand = fresh.hand.size()
	_rule(g, "karn", 2)
	assert(g.locations[3].threat.name == "Karn" and fresh.hand.size() == hand - 2)
	# People without a place walk on when nobody is there.
	g.locations[5].slots = 0
	_step(g, g.place_token.bind(5, Sym.THUG))
	assert(g.locations[0].count(Sym.THUG) == 1)
	# The fourth hero is the last.
	g.villain.ko_count = 3
	g._knock_out(g.heroes[2])
	assert(g.game_over)


func _locations() -> void:
	var g := _game(["scarlet_spider", "silk"], "red_skull")
	_clear(g)
	var h: HeroState = g.heroes[0]
	var at := {}
	for loc: LocationState in g.locations:
		at[loc.id] = loc
	for id: String in PLACES:
		if not at.has(id):
			var loc := LocationState.from_dict(db.locations[id], 0)
			loc.tokens.clear()
			at[id] = loc
	var clear := func(c: MasterPlanCard) -> bool:
		var all: Array = c.spawn.values().reduce(func(sum: Array, part: Array) -> Array: return sum + part, [])
		return all.count(Sym.THUG) != all.count(Sym.CIVILIAN)
	g.villain.deck.cards = g.villain.deck.cards.filter(clear)
	at.sims_tower.shelter = 2
	for id: String in PLACES:
		var loc: LocationState = at[id]
		loc.index = 0
		g.locations[0] = loc
		h.location = 0
		if id == "spider_island":
			assert(loc.mandatory and not LocationEffects.available(g, loc, h))
			loc.add_token(Sym.THUG)
		if id == "horizon_labs":
			assert(not LocationEffects.available(g, loc, h))
			continue
		if id == "parker_residence":
			h.hand = h.hand.slice(0, 2)
		assert(LocationEffects.available(g, loc, h), id)
		var tokens := h.tokens.duplicate()
		var hand := h.hand.size()
		var top: MasterPlanCard = g.villain.deck.cards[0]
		var people: Array = top.spawn.values().reduce(func(all: Array, part: Array) -> Array: return all + part, [])
		var more := "Handlanger" if people.count(Sym.THUG) > people.count(Sym.CIVILIAN) else "Zivilisten"
		_step(g, g._use_location.bind(loc, h), [Sym.label(Sym.HEROIC)] if id == "japan" else [more] if id == "las_vegas" else ["nehmen"] if id == "sims_tower" else [])
		match id:
			"great_weaver_temple":
				assert(h.tokens[Sym.HEROIC] == tokens[Sym.HEROIC] + 1 and h.tokens[Sym.ATTACK] == tokens[Sym.ATTACK] + 1 and h.hand.size() == hand - 1)
			"japan":
				assert(loc.count(Sym.THUG) == 2 and h.tokens[Sym.HEROIC] == tokens[Sym.HEROIC] + 1)
			"las_vegas":
				assert(h.tokens[Sym.WILD] == tokens[Sym.WILD] + 1 and g.revealed_top_plan() == top)
				assert(not LocationEffects.available(g, loc, h))
				# A wrong guess puts it at the bottom.
				g.open_plan = null
				_step(g, g._use_location.bind(loc, h), ["Zivilisten" if more == "Handlanger" else "Handlanger"])
				assert(g.villain.deck.cards.back() == top and g.revealed_top_plan() == null)
			"loomworld":
				assert(h.location != 0)
			"parker_residence":
				assert(h.hand.size() == hand + 1)
			"sims_tower":
				assert(loc.shelter == 1 and h.tokens[Sym.HEROIC] == tokens[Sym.HEROIC] + 1)
			"spider_island":
				assert(h.hand.size() == hand - 1)


## What is new on the table survives a save.
func _saves() -> void:
	var g := _game(["scarlet_spider", "silk"], "spot", {"equipment":true})
	g.heroes[0].equipment[0].faceup = false
	g.target_tokens[g.villain] = 2
	g.locations[1].spider_bots = 1
	g.locations[2].shelter = 3
	g.open_plan = g.villain.deck.cards[0]
	var codec := StateCodec.new()
	var data := StateCodec.encode(g, codec)
	assert(not data.is_empty(), codec.error)
	var other := _game(["scarlet_spider", "silk"], "spot", {"equipment":true}, true, 99)
	assert(StateCodec.decode(other, data))
	assert(not other.heroes[0].equipment[0].faceup and other.target_tokens == {other.villain:2})
	assert(other.locations[1].spider_bots == 1 and other.locations[2].shelter == 3 and other.revealed_top_plan() == other.villain.deck.cards[0])
	assert(other.villain.behaviour.holes.A in other.locations and other.crisis_tokens[other.villain] == 3)


func _random_games() -> void:
	var ids := HEROES.keys()
	for n in 96:
		var villain: String = VILLAINS[n % 4] if n < 48 else db.villains.keys()[(n * 7) % db.villains.size()]
		var foes: Array = db.villains[villain].get("hero_ids", [])
		var able := ids.filter(func(id: String) -> bool: return id not in foes)
		var team := range(2 + n % 3).map(func(k: int) -> String: return able[(n + k * 3) % able.size()])
		if n % 6 == 5:
			team = team.slice(0, 2) + [able[(n + 1) % able.size()]]
		var unique := {}
		for id: String in team:
			unique[id] = true
		db.scenario = original.duplicate(true)
		db.scenario.merge({"villain":villain, "heroes":unique.keys(), "challenges":{"equipment":n % 2 == 0, "solo":n % 6 == 5 and unique.size() == 3}}, true)
		var g := GameController.new()
		g.setup(db, 700 + n)
		var rng := RandomNumberGenerator.new()
		rng.seed = n
		var steps := 0
		while not g.game_over and steps < 3000:
			steps += 1
			if not g.pending.is_empty():
				g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
				continue
			var actions := g.get_actions()
			assert(not actions.is_empty(), "%s: nothing to do" % villain)
			var rare := actions.filter(func(a: Dictionary) -> bool: return a.kind in ["special", "equipment", "battery", "place_spider_bot"])
			g.perform(rare[0] if not rare.is_empty() else actions[rng.randi_range(0, actions.size() - 1)])
		assert(g.game_over, "%s does not end" % villain)
		g.abandon()


## The windows and the phones tell what lies at a location and on the enemies there.
func _tokens_told() -> void:
	var g := _game(["silk", "spider_punk"], "superior_spider_man")
	var loc: LocationState = g.locations[g.villain.location]
	loc.spider_bots = 1
	loc.bombs = 2
	g.target_tokens[g.villain] = 2
	g.stunned = [g.villain]
	var names := PlaceTokens.at(g, loc).map(func(token: Dictionary) -> String: return token.name)
	assert("Spider-Bot" in names and "2 Zeitbomben" in names)
	var told := PlaceTokens.on_enemies(g, loc).map(func(marker: Dictionary) -> String: return marker.text)
	assert(told.size() == 2 and "2 Zielmarker" in told[0] and "betäubt" in told[1])
	assert(g.villain.behaviour.own_missions().size() == 3)
	loc.spider_bots = 0
	loc.bombs = 0
	var tower: LocationState = g.locations.filter(func(l: LocationState) -> bool: return l.id == "sims_tower").front()
	if tower != null:
		assert(PlaceTokens.at(g, tower).any(func(token: Dictionary) -> bool: return "Heldentatmarker" in token.name))
	g.abandon()
	g = _game(["silk", "spider_punk"], "spot")
	for place: LocationState in g.locations:
		assert(PlaceTokens.at(g, place).any(func(token: Dictionary) -> bool: return str(token.name).begins_with("Loch ")), place.name)
	g.abandon()
