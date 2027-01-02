extends SceneTree
## X-Force: Stryfe (Dark Riders, BAM!, overflow, Villainous Plot, Psionic Mastery,
## Forcefields, Legacy Virus) and the four new locations, on real card data.

var db := ContentDB.new()
var original: Dictionary
var games: Array = []


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_test_content()
	_test_dark_riders()
	_test_bam_and_overflow()
	_test_plot()
	_test_specials_and_forcefields()
	_test_legacy_virus()
	_test_locations()
	for g: GameController in games:
		g.abandon()
	games.clear()
	print("X_FORCE_OK")
	quit()


func _game(heroes: Array, seed_value := 7, villain := "stryfe", pool: Array = []) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.villain = villain
	db.scenario.heroes = heroes
	db.scenario.location_pool = pool if not pool.is_empty() else preload("res://tests/base_match.gd").pool_before_multiverse(db)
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


## The first option that contains the earliest matching word of `prefer`.
func _pick(options: Array, prefer: Array) -> int:
	for word in prefer:
		for j in options.size():
			if str(options[j].get("label", "")).to_lower().contains(str(word).to_lower()):
				return j
	return 0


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


func _actions(g: GameController, attacks: int) -> void:
	g.phase = GameController.Phase.HERO_ACTIONS
	g.turn = {"pool": {Sym.MOVE: 0, Sym.ATTACK: attacks, Sym.HEROIC: 0, Sym.WILD: 0}, "spent": {}, "pool_spent": {},
		"card": g.active_hero().hand[0], "special_used": true}


func _test_content() -> void:
	for id in ["cable", "cannonball", "domino", "shatterstar"]:
		var d: Dictionary = db.heroes[id]
		assert(d.season == "Season 2" and d.expansion == "X-Force" and d.teams == ["X-Force"], id)
		assert(d.deck.size() == 12 and ResourceLoader.exists("res://assets/heroes/%s/portrait.webp" % id), id)
	var v: Dictionary = db.villains.stryfe
	assert(v.expansion == "X-Force" and v.master_plan.size() == 12 and v.threats.size() == 6)
	for art in [v.dashboard, v.back]:
		assert(ResourceLoader.exists(art), art)
	for id in ["adirondack_mountains", "stryfes_secret_base", "murderworld", "morlock_tunnels"]:
		assert(db.locations[id].expansion == "X-Force" and ResourceLoader.exists(db.locations[id].texture), id)
	var g := _game(["cable", "domino", "shatterstar"])
	assert(g.villain.max_health == 9)


## The first thug of each hero turn takes two attacks, later ones one.
func _test_dark_riders() -> void:
	var g := _game(["cable", "domino"], 3)
	_quiet(g)
	var loc: LocationState = g.locations[0]
	for n in 2:
		loc.add_token(Sym.THUG)
	_actions(g, 1)
	assert(not g.get_actions().any(func(a: Dictionary) -> bool: return a.kind == "attack_thug"))
	g.turn.pool[Sym.ATTACK] = 3
	g.perform(g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == "attack_thug")[0])
	_settle(g)
	assert(loc.count(Sym.THUG) == 1 and g.remaining(Sym.ATTACK) == 1)
	g.perform(g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == "attack_thug")[0])
	_settle(g)
	assert(loc.count(Sym.THUG) == 0 and g.remaining(Sym.ATTACK) == 0)


func _test_bam_and_overflow() -> void:
	var g := _game(["cable", "domino"], 4)
	_quiet(g)
	var rules: VillainBehaviour = g.villain.behaviour
	g.villain.location = 0
	var h: HeroState = g.heroes[0]
	var hand := h.hand.size()
	# BAM!: 1 damage here, then a thug at the next location clockwise with room.
	var next: LocationState = g.locations[1]
	while next.free_slots() > 0:
		next.add_token(Sym.CIVILIAN)
	g.phase = GameController.Phase.VILLAIN
	g.queue_effects(g.villain.bam_effects, {"location": 0})
	_settle(g)
	assert(h.hand.size() == hand - 1)
	assert(g.locations[2].count(Sym.THUG) == 1, "location 1 is full, the thug goes on")
	# Overflow at 2: the next location with civilians (here 3, skipping none) turns them into thugs.
	g.locations[4].add_token(Sym.CIVILIAN)
	g.locations[4].add_token(Sym.CIVILIAN)
	rules.effect(g, "overflow", {"location": 2})
	_settle(g)
	assert(g.locations[4].count(Sym.CIVILIAN) == 0 and g.locations[4].count(Sym.THUG) == 2)


func _test_plot() -> void:
	var g := _game(["cable", "domino"], 5)
	_quiet(g)
	for loc: LocationState in g.locations:
		while loc.free_slots() > 0:
			loc.add_token(Sym.THUG)
	g.phase = GameController.Phase.HERO_PLAY
	g.villain.behaviour.check_plot(g)
	assert(g.game_over and not g.won)


func _test_specials_and_forcefields() -> void:
	var g := _game(["cable", "domino"], 6)
	_quiet(g)
	var rules: VillainBehaviour = g.villain.behaviour
	# Psionic Mastery: hero specials blank until the next villain turn.
	rules.effect(g, "psionic_mastery", {})
	assert(g.specials_blank(g.heroes[0]))
	rules.on_villain_turn(g)
	assert(not g.specials_blank(g.heroes[0]))
	# Two Forcefields: Stryfe ignores the first 2 damage of a hero turn.
	var data: Array = db.villains.stryfe.threats
	g.locations[1].threat = ThreatCard.from_dict(data[0], 2)
	g.locations[2].threat = ThreatCard.from_dict(data[1], 2)
	g.villain.location = 0
	_actions(g, 0)
	var health := g.villain.health
	g.damage_villain(1)
	g.damage_villain(2)
	assert(g.villain.health == health - 1, "%d" % g.villain.health)
	g.damage_villain(1)
	assert(g.villain.health == health - 2)


## Legacy Virus: the hero chooses to skip the draw or to lose one symbol of the play.
func _test_legacy_virus() -> void:
	for choice in ["keine karte", "symbol"]:
		var g := _game(["cable", "domino"], 8)
		_quiet(g)
		var h := g.active_hero()
		var virus := ThreatCard.from_dict(db.villains.stryfe.threats[3], 2)
		g.locations[h.location].threat = virus
		g.phase = GameController.Phase.VILLAIN
		g.current_hero = h.index
		var hand := h.hand.size()
		g._start_hero_turn()
		_settle(g, [choice])
		assert(g.phase == GameController.Phase.HERO_PLAY)
		if choice == "keine karte":
			assert(h.hand.size() == hand, "no card drawn")
		else:
			assert(h.hand.size() == hand + 1)
			var symbols: int = h.hand[0].symbols.size()
			g.perform({"kind": "play", "index": 0})
			_settle(g)
			var total := 0
			for s in Sym.ALL:
				total += int(g.turn.pool.get(s, 0))
			assert(total == symbols - 1, "%d of %d" % [total, symbols])


func _test_locations() -> void:
	var g := _game(["cable", "domino"], 7, "ultron", ["adirondack_mountains", "stryfes_secret_base", "murderworld", "morlock_tunnels", "genosha", "x_jet"])
	_settle(g)
	var by_id := {}
	for loc: LocationState in g.locations:
		by_id[loc.id] = loc
		loc.threat = null
		loc.tokens.clear()
	var h: HeroState = g.heroes[0]
	var other: HeroState = g.heroes[1]
	for x: HeroState in [h, other]:
		for s in Sym.ALL:
			x.tokens[s] = 0
	# Adirondack Mountains: an attack token, then trade tokens with another hero here.
	var mountains: LocationState = by_id.adirondack_mountains
	h.location = mountains.index
	other.location = mountains.index
	other.tokens[Sym.HEROIC] = 1
	g.queue_effects(mountains.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g, ["von", "fertig", other.name])
	assert(h.tokens[Sym.ATTACK] == 1 and h.tokens[Sym.HEROIC] == 1 and other.tokens[Sym.HEROIC] == 0)
	# Stryfe's Secret Base (mandatory): one action token is lost.
	var base: LocationState = by_id.stryfes_secret_base
	assert(base.mandatory)
	h.location = base.index
	g.queue_effects(base.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g, ["heldentat"])
	assert(h.total_tokens() == 1 and h.tokens[Sym.HEROIC] == 0)
	# Murderworld (mandatory): a hand card under the deck.
	var murder: LocationState = by_id.murderworld
	h.location = murder.index
	var hand := h.hand.size()
	g.queue_effects(murder.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g)
	assert(h.hand.size() == hand - 1)
	# Morlock Tunnels (mandatory): a thug and a civilian join the location.
	var tunnels: LocationState = by_id.morlock_tunnels
	h.location = tunnels.index
	g.queue_effects(tunnels.end_of_turn_effects, {"hero": h, "location": h.location})
	_settle(g)
	assert(tunnels.count(Sym.THUG) == 1 and tunnels.count(Sym.CIVILIAN) == 1)
