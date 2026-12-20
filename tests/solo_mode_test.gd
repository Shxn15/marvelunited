extends SceneTree
## S.H.I.E.L.D. solo mode: one shared deck of three hero decks, a five-card hand,
## shared action tokens, free choice of the hero card, K.O. loses; plus bot games
## against every regular villain.

const Bot := preload("res://tests/bot.gd")
const Solo := preload("res://scripts/core/solo_mode.gd")


func _game(db: ContentDB, villain: String, seed_value: int) -> GameController:
	db.scenario.villain = villain
	db.scenario["heroes"] = ["captain_america", "iron_man", "hulk"]
	db.scenario["solo"] = true
	var game := GameController.new()
	game.setup(db, seed_value)
	return game


func _run() -> void:
	var db := ContentDB.new()
	db.load_all()
	var base: Dictionary = db.scenario.duplicate(true)
	var game := _game(db, "ultron", 7)
	assert(game.solo_mode() and game.heroes.size() == 3)
	var a: HeroState = game.heroes[0]
	var b: HeroState = game.heroes[1]
	var c: HeroState = game.heroes[2]
	# One deck, one hand, one token pool for all three heroes.
	assert(is_same(a.hand, b.hand) and is_same(b.hand, c.hand))
	assert(a.deck == b.deck and b.deck == c.deck and is_same(a.tokens, c.tokens))
	var owners := {}
	for card in a.deck.cards + a.hand:
		owners[card.owner_id] = int(owners.get(card.owner_id, 0)) + 1
	assert(owners.size() == 3 and owners.values().all(func(n: int) -> bool: return n == 12))
	# Five cards at setup, then the first turn draws one more.
	while not game.pending.is_empty():
		game.resolve_choice(0)
	assert(game.phase == GameController.Phase.HERO_PLAY and a.hand.size() == 6)
	assert(game.log_lines.any(func(l: String) -> bool: return l.begins_with("S.H.I.E.L.D.-Solomodus")))
	# Playing a card of any hero makes that hero active.
	var pick := -1
	for i in a.hand.size():
		if a.hand[i].owner_id == c.id:
			pick = i
	if pick < 0:
		a.hand.append(HeroState.from_dict(db.heroes[c.id], 2).deck.cards[0])
		pick = a.hand.size() - 1
	var played: HeroCard = a.hand[pick]
	var size := a.hand.size()
	game.perform({"kind": "play", "index": pick})
	assert(game.active_hero() == c and game.turn.card == played and c.hand.size() == size - 1)
	# Shared tokens: a token given to one hero is usable by all.
	a.tokens[Sym.WILD] = 1
	assert(c.tokens[Sym.WILD] == 1)
	a.tokens[Sym.WILD] = 0
	# The next turn keeps the hero choice open: the same hero may act again.
	while game.phase == GameController.Phase.HERO_ACTIONS and not game.is_busy():
		game.perform({"kind": "end_turn", "use_location": false})
	while not game.pending.is_empty():
		game.resolve_choice(0)
	assert(game.game_over or game.phase == GameController.Phase.HERO_PLAY)
	game.abandon()
	# Any K.O. loses at once.
	var ko := _game(db, "ultron", 11)
	ko.heroes[1].hand.clear()
	ko._knock_out(ko.heroes[1])
	assert(ko.game_over and not ko.won and "Solomodus" in ko.game_over_reason)
	ko.abandon()
	# Chosen as a challenge, like Plan B or Secret Identity.
	db.scenario = base.duplicate(true)
	db.scenario["heroes"] = ["captain_america", "iron_man", "hulk"]
	db.scenario["challenges"] = {"solo": true, "difficulty": "moderate"}
	var picked := GameController.new()
	picked.setup(db, 5)
	assert(picked.solo_mode() and is_same(picked.heroes[0].hand, picked.heroes[1].hand))
	assert(Solo.chosen(db.scenario) and not Solo.chosen({"challenges": {"plan_b": true}}))
	picked.abandon()
	# The regular game is untouched.
	db.scenario = base.duplicate(true)
	db.scenario["heroes"] = ["captain_america", "iron_man", "hulk"]
	var normal := GameController.new()
	normal.setup(db, 7)
	assert(not normal.solo_mode() and not is_same(normal.heroes[0].hand, normal.heroes[1].hand))
	normal.abandon()
	# Bot games against every regular villain.
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var villains: Array = db.villains.keys().filter(func(id: String) -> bool:
		return not db.villains[id].get("campaign_only", false) and not id.begins_with("synthetic_"))
	villains.sort()
	var wins := 0
	var games := 0
	for v in villains:
		for s in 4:
			db.scenario = base.duplicate(true)
			var g := _game(db, v, 1000 + s * 17 + games)
			var steps := 0
			while not g.game_over and steps < 4000:
				steps += 1
				if not g.pending.is_empty():
					g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
					continue
				var actions := g.get_actions()
				assert(not actions.is_empty(), "%s: keine Aktionen" % v)
				g.perform(Bot.choose(g, actions, rng))
			assert(g.game_over, "%s: Solo-Partie endet nicht" % v)
			assert(is_same(g.heroes[0].hand, g.heroes[2].hand))
			if not g.won:
				assert(g.game_over_reason != "")
			wins += 1 if g.won else 0
			games += 1
	print("Solo: %d Partien gegen %d Schurken, %d Siege" % [games, villains.size(), wins])
	print("SOLO_MODE_OK")
	quit()


func _initialize() -> void:
	_run.call_deferred()
