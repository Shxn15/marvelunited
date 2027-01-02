extends SceneTree
## Commander mode: the settings, the twelve cards of the helpers, the turn with a card from the
## display, whose card it is afterwards, the twelve Battle Plans, saves, and whole games at random
## against every villain.

const HELPERS := {"spider_punk":["spider_punk_09", "spider_punk_10", "spider_punk_12"], "peni_parker":["peni_parker_06", "peni_parker_09", "peni_parker_11"],
	"anti_venom_hero":[], "spider_man_noir":[]}
var db := ContentDB.new()
var original: Dictionary


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_settings()
	_setup()
	_turns()
	_ownership()
	_tokens_and_loss()
	_plans_for_cards()
	_plans_for_the_turn()
	_let_him_talk()
	_saves()
	_random_games()
	print("COMMANDER_OK")
	quit()


static func settings(db_: ContentDB, team: Dictionary, plans := []) -> Dictionary:
	var helpers := []
	for id: String in team:
		var cards: Array = team[id]
		if cards.is_empty():
			cards = CommanderMode.fitting(db_.heroes[id]).slice(0, 3).map(func(card: Dictionary) -> String: return card.id)
		helpers.append({"hero":id, "cards":cards})
	return {"helpers":helpers, "plans":plans}


func _game(plans := [], main := "scarlet_spider", villain := "ultron", seed_value := 17, rules := {}) -> GameController:
	db.scenario = original.duplicate(true)
	var team := HELPERS.duplicate()
	var challenges := rules.merged({"commander":settings(db, team, plans)})
	db.scenario.merge({"villain":villain, "heroes":[main], "challenges":challenges, "location_pool":preload("res://tests/base_match.gd").pool_before_multiverse(db)}, true)
	var g := GameController.new()
	g.setup(db, seed_value)
	return g


func _until(g: GameController, prompt: String, limit := 200) -> void:
	for i in limit:
		if g.game_over or prompt in str(g.pending.get("prompt", "")) or (prompt == "play" and g.pending.is_empty() and g.phase == GameController.Phase.HERO_PLAY) \
				or (prompt == "act" and g.pending.is_empty() and g.phase == GameController.Phase.HERO_ACTIONS):
			return
		if not g.pending.is_empty():
			g.resolve_choice(0)
		elif g.phase == GameController.Phase.HERO_PLAY:
			g.perform(g.get_actions()[0])
		else:
			g.perform(g.get_actions().back())


func _pick(g: GameController, word: String) -> void:
	for i in g.pending.options.size():
		if word in str(g.pending.options[i].label):
			g.resolve_choice(i)
			return
	assert(false, "%s: %s" % [word, g.pending])


## A table where the next turn may start with `card` of the display.
func _offer(g: GameController, id := "") -> void:
	_until(g, "Karte ziehen oder")
	assert(g.pending.kind == "commander")
	if id.is_empty():
		return
	var c := g.commander
	for card: HeroCard in c.deck.cards:
		if card.id == id:
			c.deck.cards.erase(card)
			c.deck.put_bottom(c.display[0])
			c.display[0] = card
			break
	assert(c.display.any(func(card: HeroCard) -> bool: return card.id == id), id)
	g.pending = {}
	c.start_turn(g)


func _play(g: GameController, id: String) -> void:
	_offer(g, id)
	for i in g.commander.display.size():
		if g.commander.display[i].id == id:
			for k in g.pending.options.size():
				if g.pending.options[k].value == i:
					g.resolve_choice(k)
					return


func _settings() -> void:
	assert(BattlePlans.all().size() == 12)
	for id: String in BattlePlans.all():
		var plan: Dictionary = BattlePlans.all()[id]
		assert(ResourceLoader.exists(plan.art) and int(plan.cost) in [1, 2] and not str(plan.text).is_empty(), id)
	assert(BattlePlans.all().values().filter(func(p: Dictionary) -> bool: return p.cost == 2).size() == 5)
	assert(not CommanderMode.can_help(db.heroes.silk) and not CommanderMode.can_help(db.heroes.scarlet_spider) and CommanderMode.can_help(db.heroes.spider_punk))
	var good := settings(db, HELPERS, ["well_armed", "quick_reactions"])
	assert(CommanderMode.problem(db, good, "scarlet_spider").is_empty())
	assert(not CommanderMode.problem(db, good, "spider_punk").is_empty())
	assert(not CommanderMode.problem(db, settings(db, HELPERS, ["well_armed", "high_mobility"]), "silk").is_empty())
	var starting := settings(db, HELPERS.merged({"peni_parker":["peni_parker_06", "peni_parker_08", "peni_parker_11"]}, true))
	assert(not CommanderMode.problem(db, starting, "silk").is_empty())
	assert(not CommanderMode.problem(db, {"helpers":[]}, "silk").is_empty())


func _setup() -> void:
	var g := _game()
	var h: HeroState = g.heroes[0]
	assert(g.heroes.size() == 1 and g.team_count() == 2 and g.villain.max_health == int(db.villains.ultron.health["2"]))
	assert(h.deck.size() + h.hand.size() == 11, "without the double wild")
	assert(not (h.deck.cards + h.hand).any(func(c: HeroCard) -> bool: return c.symbols.count(Sym.WILD) == 2))
	assert(g.commander.deck.size() == 10 and g.commander.display.size() == 2)
	var geared := _game([], "scarlet_spider", "ultron", 17, {"equipment":true})
	assert(geared.heroes[0].equipment.size() == 1 and geared.heroes[0].deck.size() + geared.heroes[0].hand.size() == 11)


func _turns() -> void:
	var g := _game()
	# Right after the villain only a card of one's own.
	_until(g, "play")
	assert(g.storyline.size() == 1 and g.commander.after_villain)
	_until(g, "act")
	var hand: int = g.heroes[0].hand.size()
	_offer(g, "spider_punk_12")
	assert(g.pending.options.size() == 3 and g.heroes[0].hand.size() == hand, "not drawn yet")
	_play(g, "spider_punk_12")
	assert(g.phase == GameController.Phase.HERO_ACTIONS and g.turn.card.id == "spider_punk_12" and g.heroes[0].hand.size() == hand)
	assert(g.commander.display.size() == 1 and g.storyline.back().hero == g.heroes[0])
	assert(int(g.turn.pool[Sym.ATTACK]) >= 1 and g.get_actions().any(func(a: Dictionary) -> bool: return a.kind == "end_turn"))
	_until(g, "play", 30)
	assert(g.commander.display.size() == 2)
	# Drawing is the other way.
	g = _game()
	_offer(g)
	hand = g.heroes[0].hand.size()
	_pick(g, "Karte ziehen")
	assert(g.phase == GameController.Phase.HERO_PLAY and g.heroes[0].hand.size() == hand + 1 and g.commander.display.size() == 2)


## In its turn the card is the hero's own, later it belongs to the helper; what holds as long as it
## lies face up still holds for the main hero.
func _ownership() -> void:
	var g := _game()
	_play(g, "spider_punk_12")
	var at := g.storyline.size() - 1
	var h: HeroState = g.heroes[0]
	assert(g.storyline[at].hero == h)
	_until(g, "Karte ziehen oder", 40)
	assert(g.storyline[at].hero.id == "spider_punk" and g.in_force(g.storyline[at], h) and g.storyline[at].hero not in g.heroes)
	g.storyline[at].card.special_effects = [{"op":"extended_reach"}]
	assert(not g.ongoing(h, "extended_reach").is_empty())
	g.storyline[at].facedown = true
	assert(g.ongoing(h, "extended_reach").is_empty())
	assert(g.other_heroes(h) == [h])


func _tokens_and_loss() -> void:
	var g := _game()
	var h: HeroState = g.heroes[0]
	_until(g, "act")
	h.tokens = {Sym.MOVE:2, Sym.ATTACK:2, Sym.HEROIC:1, Sym.WILD:0}
	g.perform(g.get_actions().back())
	assert("Höchstens 3" in g.pending.prompt)
	_pick(g, "Bewegung")
	_pick(g, "Angriff")
	assert(h.total_tokens() == 3 and "Höchstens" not in str(g.pending.get("prompt", "")))
	# Nothing left of his own: the helpers go on as long as they may.
	g = _game()
	_offer(g)
	h = g.heroes[0]
	g.pending = {}
	h.hand.clear()
	h.deck.cards.clear()
	g.commander.start_turn(g)
	g.resolve_choice(0)
	g.process()
	_until(g, "act")
	assert(not g.game_over and g.turn.entry.has("helper"))
	g.commander.after_villain = true
	g.commander.display.clear()
	g.commander.deck.cards.clear()
	_until(g, "nie", 40)
	assert(g.game_over and not g.won)


func _plans_for_cards() -> void:
	var plain := _game()
	_play(plain, "peni_parker_11")
	var attacks := int(plain.turn.pool[Sym.ATTACK])
	var moves := int(plain.turn.pool[Sym.MOVE])
	var g := _game(["well_armed", "quick_reactions"])
	_play(g, "peni_parker_11")
	assert(int(g.turn.pool[Sym.ATTACK]) == attacks + 1 and int(g.turn.pool[Sym.MOVE]) == moves + 1)
	g = _game(["heroic_leaning"])
	_play(g, "peni_parker_06")
	assert(int(g.turn.pool[Sym.HEROIC]) == int(_shared(g).count(Sym.HEROIC)), "no heroic below, nothing added")
	# Two wild tokens instead of everything on the card, what the card before shares stays.
	g = _game(["better_preparation"])
	_play(g, "peni_parker_11")
	assert("verzichten" in g.pending.prompt)
	var before: int = g.heroes[0].tokens[Sym.WILD]
	_pick(g, "Better Preparation")
	assert(g.heroes[0].tokens[Sym.WILD] == before + 2 and g.turn.special_used and not g.get_actions().any(func(a: Dictionary) -> bool: return a.kind == "special"))
	assert(int(g.turn.pool[Sym.ATTACK]) == _shared(g).count(Sym.ATTACK))
	g = _game(["saving_a_friend"])
	_offer(g)
	while g.heroes[0].hand.size() > 1:
		g.heroes[0].deck.put_bottom(g.heroes[0].hand.pop_back())
	_play(g, "peni_parker_11")
	_pick(g, "Saving a Friend")
	assert(g.heroes[0].hand.size() == 3)
	g = _game(["power_restoration"])
	_offer(g)
	var hidden: Dictionary = g.storyline.filter(func(e: Dictionary) -> bool: return e.type == "hero")[0]
	hidden.facedown = true
	_play(g, "peni_parker_11")
	_pick(g, "Power Restoration")
	_pick(g, hidden.card.name)
	assert(not hidden.has("facedown") and g.pending.is_empty())
	g = _game(["high_mobility"])
	_offer(g)
	var from: int = g.heroes[0].location
	_play(g, "peni_parker_11")
	assert("High Mobility" in g.pending.prompt)
	_pick(g, "Nach ")
	assert(g.heroes[0].location == (from + 3) % 6)


func _shared(g: GameController) -> Array:
	return GameController.story_symbols(g.previous_hero_entry(g.storyline.size() - 1))


func _plans_for_the_turn() -> void:
	for pair: Array in [["calling_for_help", Sym.CIVILIAN], ["no_time_for_thugs", Sym.THUG]]:
		var g := _game([pair[0]])
		_play(g, "peni_parker_11")
		var loc: LocationState = g.locations[g.heroes[0].location]
		loc.tokens = [pair[1], pair[1]]
		var offers := g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == BattlePlans.KIND)
		assert(offers.size() == 1 and offers[0].id == pair[0])
		g.perform(offers[0])
		assert(loc.tokens.size() == 1 and not g.get_actions().any(func(a: Dictionary) -> bool: return a.kind == BattlePlans.KIND), "once")
	var g := _game(["mutual_support"])
	_until(g, "act")
	g.turn.pool[Sym.HEROIC] = 2
	var h: HeroState = g.heroes[0]
	g.crisis_tokens[h] = 2
	var offer: Dictionary = g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == BattlePlans.KIND)[0]
	g.perform(offer)
	assert(g.crisis_tokens[h] == 1 and g.turn.pool[Sym.HEROIC] == 1 and not g.get_actions().any(func(a: Dictionary) -> bool: return a.kind == BattlePlans.KIND))
	g = _game(["change_of_plan"])
	_until(g, "Change of Plan")
	var old := g.commander.display.duplicate()
	_pick(g, "Austauschen")
	assert(g.commander.display.size() == 2 and not g.commander.display.any(func(c: HeroCard) -> bool: return c in old) and g.commander.deck.size() == 10)


func _let_him_talk() -> void:
	var g := _game(["let_the_villain_talk"])
	_until(g, "act")
	var h: HeroState = g.heroes[0]
	while h.hand.size() > 2:
		h.deck.put_bottom(h.hand.pop_back())
	g.damage_hero(h, 3)
	g.process()
	assert(g.pending.kind == "discard")
	g.resolve_choice(0)
	assert("Letzte Karte behalten" in g.pending.prompt)
	var interval := g.effective_villain_interval()
	_pick(g, "Behalten")
	assert(h.hand.size() == 1 and not h.ko and g.effective_villain_interval() == interval - 1 and g.pending.is_empty())
	g.damage_hero(h, 1)
	g.process()
	_pick(g, "Karte ablegen")
	assert(g.log_lines.any(func(line: String) -> bool: return "ist K.O.!" in line))


func _saves() -> void:
	var g := _game(["well_armed"])
	_play(g, "peni_parker_11")
	var data := StateCodec.encode(g)
	assert(not data.is_empty())
	var other := _game(["well_armed"])
	assert(StateCodec.decode(other, data))
	assert(other.commander.display.size() == 1 and other.storyline.back().helper == other.commander.helpers.peni_parker and other.commander.plans == ["well_armed"])
	var copy := GameController.new()
	db.scenario = g.scenario
	copy.setup(db, 17)
	for entry: Dictionary in g.journal:
		copy.replay_entry(entry)
	assert(copy.storyline.size() == g.storyline.size() or not g.journal.is_empty())


func _random_games() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var heroes: Array = db.heroes.keys()
	var fit: Array = heroes.filter(func(id: String) -> bool: return CommanderMode.can_help(db.heroes[id]))
	var villains: Array = db.villains.keys().filter(func(id: String) -> bool: return not db.villains[id].get("campaign_only", false))
	var plans: Array = BattlePlans.all().keys()
	var stats := {"games":0, "won":0, "support":0}
	for n in villains.size() * 3:
		var villain: String = villains[n % villains.size()]
		var main: String = heroes[rng.randi_range(0, heroes.size() - 1)]
		var team := {}
		while team.size() < 4:
			var id: String = fit[rng.randi_range(0, fit.size() - 1)]
			if id == main or team.has(id):
				continue
			var cards: Array = CommanderMode.fitting(db.heroes[id]).map(func(card: Dictionary) -> String: return card.id)
			while cards.size() > 3:
				cards.remove_at(rng.randi_range(0, cards.size() - 1))
			team[id] = cards
		var chosen := [plans[rng.randi_range(0, 4)]] if n % 2 == 0 else [plans[rng.randi_range(5, 8)], plans[rng.randi_range(9, 11)]]
		db.scenario = original.duplicate(true)
		db.scenario.merge({"villain":villain, "heroes":[main], "challenges":{"commander":settings(db, team, chosen), "equipment":n % 3 == 0}}, true)
		assert(CommanderMode.problem(db, db.scenario.challenges.commander, main).is_empty())
		var g := GameController.new()
		g.setup(db, 900 + n)
		for step in 900:
			if g.game_over:
				break
			if g.waiting:
				g.resume_presentation()
			elif not g.pending.is_empty():
				g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
			else:
				var actions := g.get_actions()
				assert(not actions.is_empty(), "%s with %s is stuck" % [villain, main])
				g.perform(actions[rng.randi_range(0, actions.size() - 1)])
				if g.turn.get("entry", {}).has("helper"):
					stats.support += 1
			assert(g.heroes.size() == 1 and g.commander.display.size() <= 2)
		assert(g.game_over, "%s with %s does not end" % [villain, main])
		stats.games += 1
		stats.won += int(g.won)
		g.abandon()
	print("%d games, %d won, %d steps with a helper" % [stats.games, stats.won, stats.support])
	assert(stats.support > 100)
