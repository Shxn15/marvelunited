extends "res://tests/multiverse_base.gd"
## Multiverse: content, equipment with its ways of recharging, the eight locations, saves, and
## whole games at random with all of it. The specials are in multiverse_specials.gd, the villains in
## multiverse_villains_test.gd.

const HEROES := {"black_panther_shuri":2, "captain_carter":1, "cosmic_ghost_rider_hero":2, "ironheart":0, "loki_hero":1,
	"mighty_thor":1, "spider_man_2099_original":0}
const VILLAINS := ["emperor_doom", "immortus", "maestro", "cosmic_ghost_rider"]


func _init() -> void:
	prepare()
	_content()
	_gear_of_wakanda()
	_shields()
	_hell_cycle()
	_hellfire_chain()
	_scepter()
	_mjolnir()
	_starting_rules()
	_locations()
	_saves()
	_random_games()
	print("MULTIVERSE_OK")
	quit()


func _content() -> void:
	for id: String in HEROES:
		var d: Dictionary = db.heroes[id]
		assert(d.expansion == "Multiverse" and d.season == "Season 3" and d.get("equipment", []).size() == HEROES[id], id)
		for card: Dictionary in d.get("equipment", []):
			assert(ResourceLoader.exists(card.art) and ResourceLoader.exists(card.back) and not str(card.back_text).is_empty(), card.id)
	for id: String in VILLAINS:
		assert(db.villains[id].expansion == "Multiverse" and ResourceLoader.exists(db.villains[id].dashboard_back), id)
	for id: String in PLACES:
		assert(db.locations[id].expansion == "Multiverse", id)
	assert(db.villains.cosmic_ghost_rider.hero_ids == ["cosmic_ghost_rider_hero"] and db.villains.loki.hero_ids == ["loki_hero"])
	assert(db.heroes.spider_man_2099_original.spider_man)


# ---------------------------------------------------------------- equipment

func _gear_of_wakanda() -> void:
	var g := _game(["black_panther_shuri", "captain_carter"], "ultron", {"equipment":true})
	_clear(g)
	var h: HeroState = g.heroes[0]
	assert(h.equipment.size() == 2 and h.hand.size() + h.deck.size() == 11)
	g.locations[1].tokens = [Sym.THUG]
	_play(g, h, [Sym.MOVE])
	assert(_do(g, "equipment", [g.locations[1].name], {"name":"Spear of Bashenga"}))
	assert(g.defeated_total == 1 and g.locations[1].tokens.is_empty() and not h.equipment[0].faceup)
	assert(not _do(g, "equipment"), "the shield is not for her own turn")
	# Move and attack tokens do not pay for the spear.
	h.tokens[Sym.MOVE] = 1
	h.tokens[Sym.ATTACK] = 1
	_turn(g, h)
	assert(not h.equipment[0].faceup and h.total_tokens() == 2)
	h.tokens[Sym.WILD] = 1
	_turn(g, h, ["Joker"])
	assert(h.equipment[0].faceup and h.tokens[Sym.WILD] == 0)


func _shields() -> void:
	var g := _game(["black_panther_shuri", "captain_carter", "ironheart"], "ultron", {"equipment":true})
	_clear(g)
	var shuri: HeroState = g.heroes[0]
	var peggy: HeroState = g.heroes[1]
	var riri: HeroState = g.heroes[2]
	var hand := riri.hand.size()
	# Two shields, one after the other, and only in a villain turn.
	_step(g, g.damage_hero.bind(riri, 1), ["Hard Light"])
	assert(riri.hand.size() == hand - 1 and shuri.equipment[1].faceup)
	g.villain.resolving = true
	assert(Equipment.shields(g, riri))
	_step(g, g.damage_hero.bind(riri, 2), ["Shield"])
	assert(riri.hand.size() == hand - 1 and not shuri.equipment[1].faceup and not peggy.equipment[0].faceup)
	_step(g, g.damage_hero.bind(riri, 1), ["Shield"])
	assert(riri.hand.size() == hand - 2)
	g.villain.resolving = false
	_step(g, g._knock_out.bind(shuri))
	assert(shuri.equipment[1].faceup, "her K.O. recharges the shield")
	# Shield Throw: charge at the end of the turn.
	_play(g, peggy, [Sym.MOVE])
	_step(g, Equipment.charge_later.bind(g, "carter_shield"))
	assert(not peggy.equipment[0].faceup and _do(g, "end_turn") and peggy.equipment[0].faceup)
	g.locations[1].tokens = [Sym.THUG]
	_play(g, peggy, [Sym.MOVE])
	assert(_do(g, "equipment") and g.locations[1].tokens.is_empty() and not peggy.equipment[0].faceup)


func _hell_cycle() -> void:
	var g := _game(["cosmic_ghost_rider_hero", "ironheart"], "ultron", {"equipment":true})
	_clear(g)
	var h: HeroState = g.heroes[0]
	_turn(g, h)
	_play(g, h, [Sym.ATTACK, Sym.ATTACK])
	h.guards["thugs_before"] = g.defeated_total
	assert(_do(g, "equipment", [], {"name":"Hell Cycle"}) and g.remaining(Sym.MOVE) == 1 and not h.equipment[0].faceup)
	g.locations[0].tokens = [Sym.THUG, Sym.THUG]
	assert(_do(g, "attack_thug") and _do(g, "attack_thug") and not h.equipment[0].faceup)
	assert(_do(g, "end_turn") and h.equipment[0].faceup, "two thugs recharge it at the end of the turn")


func _hellfire_chain() -> void:
	var g := _game(["cosmic_ghost_rider_hero", "ironheart"], "ultron", {"equipment":true})
	_clear(g)
	var h: HeroState = g.heroes[0]
	g.villain_damageable = true
	g.villain.location = 0
	g.locations[0].tokens = [Sym.THUG]
	var health := g.villain.health
	_play(g, h, [Sym.MOVE])
	assert(_do(g, "equipment", [], {"name":"Hellfire Chain"}))
	assert(g.locations[0].tokens.is_empty() and g.villain.health == health - 1, "two different targets")
	h.tokens[Sym.ATTACK] = 1
	while h.hand.size() < 3:
		h.hand.append(_card(h, [Sym.MOVE]))
	var hand := h.hand.size()
	_step(g, g.effects.hooks("before_draw")[-1].call(g, h)[0])
	assert(h.equipment[1].faceup and h.hand.size() == hand - 1 and h.tokens[Sym.ATTACK] == 0)


func _scepter() -> void:
	var g := _game(["loki_hero", "ironheart"], "maestro", {"equipment":true})
	_clear(g)
	var h: HeroState = g.heroes[0]
	g.locations[2].tokens = [Sym.THUG, Sym.THUG]
	_play(g, h, [Sym.MOVE])
	assert(_do(g, "equipment", [g.locations[4].name]))
	assert(g.locations[4].count(Sym.THUG) == 2 and g.locations[2].tokens.is_empty() and g.defeated_total == 2)
	h.tokens[Sym.MOVE] = 1
	_turn(g, h)
	assert(not h.equipment[0].faceup and h.total_tokens() == 1, "one token is not enough")
	h.tokens[Sym.HEROIC] = 1
	_turn(g, h)
	assert(h.equipment[0].faceup and h.total_tokens() == 0)


func _mjolnir() -> void:
	var g := _game(["mighty_thor", "ironheart"], "ultron", {"equipment":true})
	_clear(g)
	var h: HeroState = g.heroes[0]
	h.deck.cards = h.hand + h.deck.cards
	h.hand = h.deck.cards.filter(func(c: HeroCard) -> bool: return c.name != "Mjolnir").slice(0, 2)
	for c: HeroCard in h.hand:
		h.deck.cards.erase(c)
	var deck := h.deck.size()
	h.equipment[0].faceup = true
	_turn(g, h, ["Ja"])
	assert(h.hand.size() == 3 and h.hand.back().name == "Mjolnir" and h.deck.size() == deck - 1 and not h.equipment[0].faceup)
	assert(g.turn.drawn_cards.size() == 1)
	_play(g, h, [Sym.MOVE], true)
	assert(_do(g, "end_turn") and not h.equipment[0].faceup, "a card with a special does not recharge it")
	_play(g, h, [Sym.MOVE])
	assert(_do(g, "end_turn") and h.equipment[0].faceup)


# ---------------------------------------------------------------- locations

func _place(g: GameController, id: String) -> LocationState:
	return LocationState.from_dict(db.locations[id], 0)


func _starting_rules() -> void:
	var g := _game(["ironheart", "captain_carter"])
	_clear(g)
	var h: HeroState = g.heroes[0]
	g.locations[0].hero_starts = db.locations.niffleheim.hero_starts
	_turn(g, h)
	h.hand.push_front(_card(h, [Sym.MOVE, Sym.ATTACK]))
	g.storyline.clear()
	g.perform({"kind":"play", "index":0})
	_settle(g, ["Angriff"])
	assert(g.remaining(Sym.MOVE) == 1 and g.remaining(Sym.ATTACK) == 0)
	_play(g, h, [Sym.MOVE])
	g.locations[0].hero_starts = db.locations.muspelheim.hero_starts
	h.hand.resize(2)
	var deck := h.deck.size()
	_turn(g, h)
	assert(h.deck.size() == deck - 1, "two cards: he draws")
	_turn(g, h)
	assert(h.hand.size() == 3 and h.deck.size() == deck - 1, "three cards: he does not")
	for id: String in ["niffleheim", "muspelheim"]:
		var loc := _place(g, id)
		assert(PlaceTokens.at(g, loc).any(func(t: Dictionary) -> bool: return t.name == "Zugbeginn hier"), id)


func _use(g: GameController, id: String, h: HeroState, prefer := []) -> void:
	var loc: LocationState = g.locations[h.location]
	loc.end_of_turn_effects = db.locations[id].end_of_turn.effects.duplicate(true)
	assert(LocationEffects.available(g, loc, h), id)
	_step(g, g._use_location.bind(loc, h), prefer)


func _locations() -> void:
	var g := _game(["ironheart", "captain_carter"], "maestro")
	_clear(g)
	var h: HeroState = g.heroes[0]
	var hand := h.hand.size()
	_use(g, "kun_lun", h, ["ablegen"])
	assert(h.hand.size() == hand - 1 and h.tokens[Sym.WILD] == 1)
	h.hand.resize(1)
	_use(g, "kun_lun", h, ["ziehen"])
	assert(h.hand.size() == 2)
	g.locations[2].threat = ThreatCard.from_dict(db.villains.maestro.threats[0])
	_use(g, "project_pegasus", h)
	assert(g.locations[0].threat.remaining_health() == 2 and g.locations[2].threat == null)
	g.locations[0].threat = null
	g.locations[3].tokens = [Sym.CIVILIAN]
	_use(g, "united_nations_headquarters", h, [g.locations[3].name, g.locations[5].name])
	assert(g.locations[3].tokens.is_empty() and g.locations[5].tokens == [Sym.CIVILIAN])
	g.storyline = [{"type":"hero", "hero":h, "card":_card(h, [Sym.MOVE, Sym.ATTACK])}]
	h.tokens[Sym.WILD] = 0
	_use(g, "alchemax_headquarters", h, ["Angriff"])
	assert(GameController.story_symbols(g.storyline[0]) == [Sym.MOVE] and h.tokens[Sym.WILD] == 1)
	g.storyline.append({"type":"hero", "hero":h, "card":_card(h, [Sym.HEROIC])})
	_use(g, "tva_headquarters", h)
	assert(g.storyline[0].card.symbols == [Sym.HEROIC])
	for id: String in PLACES:
		assert(not _place(g, id).end_of_turn_effects.is_empty() or not _place(g, id).hero_starts.is_empty(), id)


# ---------------------------------------------------------------- all together

func _saves() -> void:
	var g := _game(["loki_hero", "mighty_thor"], "maestro", {"equipment":true})
	g.turn_direction = -1
	g.misleader = g.heroes[0]
	g.heroes[1].guards[HeroDamage.SHELTERS] = [g.heroes[0]]
	g.heroes[1].equipment[0].faceup = false
	g.villain.behaviour.rick = 4
	var codec := StateCodec.new()
	var data := StateCodec.encode(g, codec)
	assert(not data.is_empty(), codec.error)
	var other := _game(["loki_hero", "mighty_thor"], "maestro", {"equipment":true}, true, 99)
	assert(StateCodec.decode(other, data))
	assert(other.turn_direction == -1 and other.misleader == other.heroes[0] and other.villain.behaviour.rick == 4)
	assert(HeroDamage.sheltered(other, other.heroes[0]) and not other.heroes[1].equipment[0].faceup)


func _random_games() -> void:
	var ids := HEROES.keys()
	for n in 120:
		var villain: String = VILLAINS[n % 4] if n < 72 else db.villains.keys()[(n * 7) % db.villains.size()]
		var foes: Array = db.villains[villain].get("hero_ids", [])
		var able := ids.filter(func(id: String) -> bool: return id not in foes)
		var unique := {}
		for k in 2 + n % 3:
			unique[able[(n + k * 3) % able.size()]] = true
		db.scenario = original.duplicate(true)
		db.scenario.merge({"villain":villain, "heroes":unique.keys(), "location_pool":PLACES.duplicate() if n % 2 == 0 else [],
			"challenges":{"equipment":n % 3 != 0, "solo":n % 6 == 1 and unique.size() == 3, "plan_b":n % 11 == 0}}, true)
		var g := GameController.new()
		g.setup(db, 900 + n)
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
			var rare := actions.filter(func(a: Dictionary) -> bool: return a.kind in ["special", "equipment", "remote_possession", "send_rick_jones"])
			g.perform(rare[0] if not rare.is_empty() else actions[rng.randi_range(0, actions.size() - 1)])
		assert(g.game_over, "%s does not end" % villain)
		g.abandon()
