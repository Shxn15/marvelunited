extends SceneTree
## Super Villain mode: the setup, the hand of plans, the twelve Super Villain cards, the eight Super
## Hero cards, who decides, saves, and whole games at random with every villain of the mode, also
## against a Commander.

const Commander := preload("res://tests/commander_test.gd")
var db := ContentDB.new()
var original: Dictionary


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_content()
	_setup()
	_hand()
	_villain_cards()
	_turn_end_cards()
	_hero_cards()
	_who_decides()
	_saves()
	_random_games()
	print("SUPER_VILLAIN_OK")
	quit()


func _game(settings := {}, heroes := ["silk", "hulk"], villain := "spot", seed_value := 21) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain":villain, "heroes":heroes, "challenges":{"super_villain":settings}}, true)
	var g := GameController.new()
	g.setup(db, seed_value)
	return g


## A quiet table: nobody at the locations, no threats, the villain at 0, both heroes at 3.
func _bare(cards: Array, hero_cards := {}) -> GameController:
	var g := _game({"cards":cards, "hero_cards":{"silk":hero_cards.get("silk", ["-"]), "hulk":hero_cards.get("hulk", ["-"])}}, ["silk", "hulk"], "sabretooth")
	g.pending = {}
	g._queue.clear()
	for loc: LocationState in g.locations:
		loc.tokens.clear()
		loc.threat = null
	g.villain.location = 0
	for h: HeroState in g.heroes:
		h.location = 3
		h.tokens = {Sym.MOVE:0, Sym.ATTACK:0, Sym.HEROIC:0, Sym.WILD:0}
	return g


static func _plan(move := 0, bam := false, spawn := {}) -> MasterPlanCard:
	return MasterPlanCard.from_dict({"id":"test%d" % move, "name":"Plan %d" % move, "move":move, "bam":bam, "spawn":spawn})


## Plays this plan with this card and answers with the words of `says`, else the first option.
func _play(g: GameController, plan: MasterPlanCard, id: String, says := []) -> void:
	g.super_villain.hand = [plan]
	g.villain.deck.cards = [_plan(9), _plan(9)] if id == "covert_operation" else [_plan(9)]
	g.super_villain.hand[0] = plan
	g._add_steps([g._villain_turn])
	g.process()
	assert(g.pending.kind == SuperVillain.KIND and g.pending.side == "villain")
	var found := false
	for k in g.pending.options.size():
		var value: Dictionary = g.pending.options[k].value
		if g.super_villain.hand[value.plan] == plan and value.card == id:
			g.resolve_choice(k)
			found = true
			break
	assert(found, "%s cannot be played" % id)
	_answer(g, says)


func _answer(g: GameController, says := []) -> void:
	for i in 60:
		if g.pending.is_empty() or g.game_over:
			return
		var pick := 0
		for word: String in says:
			for k in g.pending.options.size():
				if word in str(g.pending.options[k].label):
					pick = k
		g.resolve_choice(pick)


func _content() -> void:
	assert(SuperVillain.data("villain").size() == 12 and SuperVillain.data("hero").size() == 8)
	for side: String in ["villain", "hero"]:
		for id: String in SuperVillain.data(side):
			var card: Dictionary = SuperVillain.card(id)
			assert(ResourceLoader.exists(card.art) and not str(card.text).is_empty() and not str(card.trigger).is_empty(), id)
	var fit: Array = db.villains.keys().filter(func(id: String) -> bool: return SuperVillain.fits(db.villains[id]))
	assert(fit.size() == 16 and not SuperVillain.fits(db.villains.ultron))
	assert(SuperVillain.hero_deal(3) == 4 and SuperVillain.hero_deal(1) == 3 and SuperVillain.hero_share(1) == 2)


func _setup() -> void:
	var places := ["japan", "las_vegas", "nypd", "loomworld", "times_square", "sims_tower"]
	var g := _game({"locations":places, "start":4, "cards":["sabotage", "more_crises", "misdirection"], "hero_cards":{"silk":["get_ready"], "hulk":["shake_it_off"]},
		"tokens":{"silk":{Sym.MOVE:2}, "hulk":{Sym.ATTACK:1}}})
	assert(g.locations.map(func(l: LocationState) -> String: return l.id) == places)
	assert(g.heroes[0].tokens[Sym.MOVE] == 2 and g.heroes[1].tokens[Sym.ATTACK] == 1)
	assert(g.super_villain.cards.size() == 3 and g.super_villain.hero_cards == {0:["get_ready"], 1:["shake_it_off"]})
	assert(g.villain_start.id == "times_square" and g.heroes[0].location in [1, 0, 2])
	# Left to chance: everybody has something, the tokens of the dashboard are dealt out.
	g = _game({}, ["silk", "hulk", "storm"], "magneto")
	assert(g.heroes.reduce(func(sum: int, h: HeroState) -> int: return sum + h.total_tokens(), 0) == 6)
	assert(g.super_villain.cards.size() == 3 and g.super_villain.hero_cards.values().all(func(own: Array) -> bool: return own.size() == 1))
	g = _game({}, ["silk", "hulk"], "scarlet_witch_villain")
	for i in 20:
		if g.storyline.is_empty():
			g.resolve_choice(0)
	assert(g.storyline[0].card.id == "scarlet_witch_villain_1", "the first plan is given")


func _hand() -> void:
	var g := _game()
	assert(g.super_villain.hand.size() == 3 and g.villain.deck.size() == 9 and g.pending.kind == SuperVillain.KIND)
	_answer(g)
	assert(g.super_villain.hand.size() == 2 and g.storyline.size() == 1)
	# Without a deck he plays on from his hand; without a hand he has won.
	g = _bare([])
	g.villain.deck.cards.clear()
	g.super_villain.hand = [_plan(1)]
	g._add_steps([g._villain_turn])
	g.process()
	assert(not g.game_over and g.super_villain.hand.is_empty() and g._has_normal_plans() == false)
	g._add_steps([g._villain_turn])
	g.process()
	assert(g.game_over and not g.won)
	# Extra plans come face down out of the hand.
	g = _bare([])
	g.super_villain.hand = [_plan(1), _plan(2)]
	var laid := g.storyline.size()
	g.request_plan()
	g.process()
	assert(g.pending.kind == "super_villain_blind")
	g.resolve_choice(1)
	assert(g.storyline.size() == laid + 1 and g.storyline.back().facedown and g.storyline.back().card.move == 2 and g.super_villain.hand.size() == 2)


func _villain_cards() -> void:
	var g := _bare(["more_crises"])
	_play(g, _plan(1), "more_crises", ["Hulk"])
	assert(g.crisis_tokens[g.heroes[1]] == 1 and g.super_villain.cards.is_empty())
	g = _bare(["sabotage"])
	g.heroes[0].tokens = {Sym.MOVE:2, Sym.ATTACK:1, Sym.HEROIC:0, Sym.WILD:0}
	g.heroes[1].tokens = {Sym.MOVE:0, Sym.ATTACK:0, Sym.HEROIC:0, Sym.WILD:1}
	_play(g, _plan(1), "sabotage", ["Joker", "Hulk"])
	assert(g.heroes[0].total_tokens() == 0 and g.heroes[1].tokens == {Sym.MOVE:2, Sym.ATTACK:1, Sym.HEROIC:0, Sym.WILD:0})
	g = _bare(["flexible_plans"])
	_play(g, _plan(1), "flexible_plans", ["5 Orte"])
	assert(g.villain.location == 5)
	g = _bare(["covert_operation"])
	g.super_villain.hand = [_plan(1), _plan(2)]
	_play_from(g, [_plan(1), _plan(2), _plan(4)], "covert_operation", ["Plan 2", "Plan 4"])
	assert(g.super_villain.hand.size() == 2 and g.super_villain.hand.all(func(c: MasterPlanCard) -> bool: return c.move == 9), "both hand cards are new")
	g = _bare(["saw_that_coming"])
	g.heroes[0].tokens[Sym.MOVE] = 3
	_play(g, _plan(1), "saw_that_coming")
	g._add_steps([g._start_hero_turn])
	g.process()
	_answer(g)
	g.perform(g.get_actions()[0])
	_answer(g)
	assert(HeroActions.usable_tokens(g).is_empty() and g.remaining(Sym.MOVE) == int(g.turn.pool[Sym.MOVE]))
	# Where the plan leads decides about these two.
	g = _bare(["caught_alone", "personal_nemesis"])
	g.heroes[1].location = 1
	assert(not SuperVillainCards.fits_plan(g, g.super_villain, "caught_alone", _plan(2)) and not SuperVillainCards.fits_plan(g, g.super_villain, "personal_nemesis", _plan(3)))
	var hand: int = g.heroes[0].hand.size()
	_play(g, _plan(3), "caught_alone")
	assert(g.heroes[0].hand.size() == hand - 2)
	g = _bare(["personal_nemesis"])
	hand = g.heroes[1].hand.size()
	_play(g, _plan(3), "personal_nemesis", ["Hulk"])
	assert(g.heroes[1].hand.size() == hand - 1)
	g = _bare(["now_you_see_me"])
	g.villain.bam_effects = [{"op":"damage_heroes", "where":"villain", "amount":1}]
	assert(not SuperVillainCards.fits_plan(g, g.super_villain, "now_you_see_me", _plan(1)))
	hand = g.heroes[0].hand.size()
	_play(g, _plan(2, true), "now_you_see_me", [g.locations[3].name])
	assert(g.heroes[0].hand.size() == hand - 1 and g.villain.location == 2)
	g = _bare(["misdirection"])
	_play(g, _plan(1, false, {"left":["thug"], "center":["civilian", "thug"], "right":[]}), "misdirection", [g.locations[2].name])
	assert(g.locations[2].tokens.size() == mini(3, g.locations[2].slots) and g.locations[0].tokens.is_empty() and g.locations[1].tokens.is_empty())


func _play_from(g: GameController, plans: Array, id: String, says: Array) -> void:
	g.super_villain.hand = plans.slice(1)
	g.villain.deck.cards = [plans[0], _plan(9), _plan(9), _plan(9)]
	g._add_steps([g._villain_turn])
	g.process()
	for k in g.pending.options.size():
		var value: Dictionary = g.pending.options[k].value
		if g.super_villain.hand[value.plan] == plans[0] and value.card == id:
			g.resolve_choice(k)
			break
	for word: String in says:
		_answer_once(g, word)


func _answer_once(g: GameController, word: String) -> void:
	for k in g.pending.options.size():
		if word in str(g.pending.options[k].label):
			g.resolve_choice(k)
			return
	assert(false, "%s: %s" % [word, g.pending])


func _turn_end_cards() -> void:
	var g := _bare(["getting_stronger", "nasty_surprise", "terror_in_the_streets"])
	var s := g.super_villain
	g.heroes[0].draw_cards(9)
	assert(SuperVillainCards.fits_turn(g, s, "getting_stronger") and not SuperVillainCards.fits_turn(g, s, "nasty_surprise") and SuperVillainCards.fits_turn(g, s, "terror_in_the_streets"))
	var life := g.villain.health
	g._exec_step(s.after_hero.bind(g))
	g.process()
	assert(g.pending.kind == "super_villain_card" and g.pending.options.size() == 3)
	_answer_once(g, "Getting Stronger")
	assert(g.villain.health == life + 2 and s.cards.size() == 2)
	var gone: Dictionary = db.villains.sabretooth.threats[0]
	s.cleared = [gone.id]
	g._exec_step(s.after_hero.bind(g))
	g.process()
	_answer_once(g, "Nasty Surprise")
	_answer(g, [g.locations[5].name])
	assert(g.locations[5].threat.id == gone.id and s.cleared.is_empty())
	for loc: LocationState in g.locations.slice(0, 5):
		loc.tokens = [Sym.THUG]
	g._exec_step(s.after_hero.bind(g))
	g.process()
	_answer_once(g, "Terror")
	_answer(g, ["1 Zivilist und"])
	assert(g.locations[5].tokens.size() == 2 and s.cards.is_empty() and g.pending.is_empty())
	# "Nothing" keeps the card.
	g = _bare(["getting_stronger"])
	g.heroes[0].draw_cards(9)
	g._exec_step(g.super_villain.after_hero.bind(g))
	g.process()
	_answer_once(g, "Nichts")
	assert(g.super_villain.cards == ["getting_stronger"])


func _hero_cards() -> void:
	var g := _bare([], {"silk":["to_the_rescue"], "hulk":["shake_it_off"]})
	g.phase = GameController.Phase.VILLAIN
	var silk: HeroState = g.heroes[0]
	var hulk: HeroState = g.heroes[1]
	for guard: String in ["organic", "x"]:
		silk.guards.erase(guard)
	var before := silk.hand.size()
	g.damage_hero(hulk, 1)
	g.process()
	assert("To the Rescue" in g.pending.prompt and g.pending.chooser == silk)
	_answer_once(g, "Karte ausspielen")
	_answer(g)
	assert(silk.hand.size() == before - 1 and silk.tokens[Sym.HEROIC] == 1 and g.super_villain.hero_cards[0].is_empty())
	before = hulk.hand.size()
	g.damage_hero(hulk, 3)
	g.process()
	assert("Shake It Off" in g.pending.prompt)
	_answer_once(g, "Karte ausspielen")
	_answer(g)
	assert(hulk.hand.size() == before - 1)
	# The moments of his arrival.
	g = _bare([], {"silk":["get_ready"], "hulk":["strategic_retreat"]})
	_play(g, _plan(3), "", ["Karte ausspielen", g.locations[5].name])
	assert(g.heroes[0].tokens[Sym.WILD] == 1 and g.heroes[1].location == 5)
	g = _bare([], {"silk":["thwart_the_plan"]})
	g.super_villain.hand = [_plan(4)]
	g.villain.deck.cards = [_plan(3), _plan(6), _plan(7)]
	g._add_steps([g._villain_turn])
	g.process()
	for k in g.pending.options.size():
		if g.super_villain.hand[g.pending.options[k].value.plan].move == 3:
			g.resolve_choice(k)
			break
	_answer_once(g, "Karte ausspielen")
	_answer_once(g, "Plan 4")
	assert(g.super_villain.hand.size() == 1 and g.super_villain.hand[0].move == 6 and g.villain.deck.cards.back().move == 4)
	g = _bare([], {"silk":["eye_of_the_hurricane"], "hulk":["crowd_control"]})
	before = g.heroes[0].hand.size()
	_play(g, _plan(1), "", ["Karte ausspielen"])
	assert(g.heroes[0].hand.size() == before + 1)
	var here: LocationState = g.locations[3]
	here.tokens.clear()
	for i in here.slots:
		here.tokens.append(Sym.THUG)
	g.villain.overflow_clockwise = false
	before = g.heroes[1].hand.size()
	g.villain.overflow_effects = [{"op":"damage_heroes", "where":"here", "amount":1}]
	g.phase = GameController.Phase.VILLAIN
	g._exec_step(g.place_token.bind(3, Sym.THUG))
	g.process()
	assert("Crowd Control" in g.pending.prompt)
	_answer_once(g, "Karte ausspielen")
	assert(g.pending.is_empty() and g.heroes[1].hand.size() == before)
	g = _bare([], {"hulk":["taking_you_with_me"]})
	g.heroes[1].hand.resize(1)
	g.phase = GameController.Phase.VILLAIN
	g.damage_hero(g.heroes[1], 1)
	g.process()
	_answer(g, ["Karte ausspielen"])
	assert(g.villain_delay == 1 and g.heroes[1].ko)


func _who_decides() -> void:
	var g := _game()
	g.bot_heroes = [0, 1]
	assert(g.pending.side == "villain" and not g.bot_decides() and not g.locked(), "the villain player, not the bot")
	assert(not MatchReferee.suits(g.scenario))


func _saves() -> void:
	var g := _game()
	_answer(g)
	for i in 6:
		if g.pending.is_empty() and not g.is_busy():
			break
		_answer(g)
	var data := StateCodec.encode(g)
	assert(not data.is_empty())
	var other := _game()
	assert(StateCodec.decode(other, data))
	assert(other.super_villain.hand.size() == g.super_villain.hand.size() and other.super_villain.cards == g.super_villain.cards and other.super_villain.hero_cards == g.super_villain.hero_cards)
	var copy := _game()
	for entry: Dictionary in g.journal:
		copy.replay_entry(entry)
	assert(copy.log_lines == g.log_lines)


func _random_games() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var villains: Array = db.villains.keys().filter(func(id: String) -> bool: return SuperVillain.fits(db.villains[id]))
	var heroes: Array = db.heroes.keys()
	var stats := {"games":0, "won":0, "played":{}}
	for n in 120:
		var villain: String = villains[n % villains.size()]
		var many := 1 + n % 4
		var team := []
		while team.size() < many:
			var id: String = heroes[rng.randi_range(0, heroes.size() - 1)]
			if id not in team and id not in db.villains[villain].get("hero_ids", []) and id != "spider_punk" and id != "peni_parker":
				team.append(id)
		db.scenario = original.duplicate(true)
		var rules := {"super_villain":{}}
		if many == 1:
			rules.commander = Commander.settings(db, {"spider_punk":[], "peni_parker":[], "storm":[], "hulk":[]} if team[0] not in ["storm", "hulk"] else {"spider_punk":[], "peni_parker":[], "iron_man":[], "thor":[]})
		db.scenario.merge({"villain":villain, "heroes":team, "challenges":rules}, true)
		var g := GameController.new()
		g.setup(db, 400 + n)
		for step in 1500:
			if g.game_over:
				break
			if not g.pending.is_empty():
				# He likes to play his cards.
				var options: Array = g.pending.options
				var pick := rng.randi_range(0, options.size() - 1)
				if g.pending.kind == SuperVillain.KIND and rng.randf() < 0.6:
					for k in options.size():
						if not str(options[k].value.card).is_empty():
							pick = k
				if g.pending.kind == SuperVillain.KIND and not str(options[pick].value.card).is_empty():
					stats.played[options[pick].value.card] = true
				g.resolve_choice(pick)
				continue
			var actions := g.get_actions()
			assert(not actions.is_empty(), "%s is stuck" % villain)
			g.perform(actions[rng.randi_range(0, actions.size() - 1)])
		assert(g.game_over, "%s against %s does not end" % [villain, team])
		stats.games += 1
		stats.won += int(g.won)
		g.abandon()
	print("%d games, %d won, %d kinds of cards with a plan" % [stats.games, stats.won, stats.played.size()])
	assert(stats.played.size() == 9)
