extends SceneTree
## Blink, Boom-Boom, Captain Britain, Cloak and Dagger: content, the bomb token and being out of
## play in every kind of match, and whole games played at random with them.

const TablePage := preload("res://scripts/tv/table_page.gd")
const Media := preload("res://scripts/tv/media.gd")
const IDS := ["blink", "boom_boom", "captain_britain", "cloak", "dagger"]
const START := {"cloak":"Darkforce Teleportation", "dagger":"Lightforce Generation"}
var db := ContentDB.new()
var original: Dictionary


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_content()
	_bomb()
	_bombs_with_special_villains()
	_away()
	_away_on_the_last_card()
	_no_free_location()
	_riders()
	_followers()
	_generation()
	_teleport()
	_blockers()
	_random_games()
	print("X_MEN_PROMOS_OK")
	quit()


func _game(heroes: Array, villain := "ultron", rules := {}, seed_value := 17) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain":villain, "heroes":heroes, "challenges":rules, "training":true}, true)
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
	for h: HeroState in g.heroes:
		h.location = 0


func _play(g: GameController, h: HeroState, title: String, prefer := []) -> void:
	g.current_hero = h.index
	g.turn = {}
	g.phase = GameController.Phase.HERO_PLAY
	var card: HeroCard = null
	for c: HeroCard in h.hand + h.deck.cards:
		if c.name == title:
			card = c
	h.deck.cards.erase(card)
	h.hand.erase(card)
	h.hand.push_front(card)
	g.perform({"kind":"play", "index":0})
	_settle(g, prefer)
	if not g.turn.special_used:
		assert(g.special_unavailable_reason().is_empty(), g.special_unavailable_reason())
		g.perform({"kind":"special"})
		_settle(g, prefer)


func _foe(health := 5) -> ThreatCard:
	return ThreatCard.from_dict({"id":"foe", "name":"Foe", "henchman":true, "health":health, "trigger":"constant"})


func _content() -> void:
	for id: String in IDS:
		var d: Dictionary = db.heroes[id]
		assert(d.season == "Season 2" and d.expansion == "X-Men Promos" and d.deck.size() == 12, id)
		for file: String in ["res://assets/heroes/%s/portrait.webp" % id, "res://assets/figures/masks/%s.png" % id]:
			assert(ResourceLoader.exists(file), file)
		var first: Array = d.deck.filter(func(c: Dictionary) -> bool: return c.get("starting_hand", false))
		assert(first.map(func(c: Dictionary) -> String: return c.name) == ([START[id]] if START.has(id) else []), id)
	assert(ResourceLoader.exists("res://assets/textures/tokens/bomb.svg"))
	var g := _game(["cloak", "dagger"])
	for h: HeroState in g.heroes:
		assert(h.hand[0].name == START[h.id])


func _bomb() -> void:
	var g := _game(["boom_boom", "dagger", "hulk"])
	_clear(g)
	var home: LocationState = g.locations[0]
	for token: String in [Sym.THUG, Sym.THUG, Sym.CIVILIAN]:
		home.add_token(token)
	home.threat = _foe()
	g.heroes[2].location = 3
	g.villain.location = 0
	g.villain_damageable = false
	var life := g.villain.health
	_play(g, g.heroes[0], "Time Bomb", [home.name])
	_play(g, g.heroes[0], "Time Bomb", [g.locations[1].name])
	assert(home.bombs == 1 and g.locations[1].bombs == 1)
	assert(DangerForecast.at_risk(g)[g.heroes[1]].any(func(r: Dictionary) -> bool: return "Zeitbombe" in r.reason))
	# The phones see it lying there.
	var thing: Dictionary = TablePage.new(null).things(g, g.locations[1]).back()
	assert(thing.pic == "bomb" and thing.many == 1 and thing.pic in Media.TOKENS)
	# The bomb is part of the match: an undone turn and a save know it.
	var saved := StateCodec.encode(g)
	var snapshot := StateSnapshot.capture(g)
	home.bombs = 0
	snapshot.restore(g)
	assert(home.bombs == 1 and saved.objects.any(func(o: Dictionary) -> bool: return o.fields.get("bombs", 0) == 1))
	var hands := g.heroes.map(func(h: HeroState) -> int: return h.hand.size())
	# On its own, before any plan.
	g.villain.deck.cards.clear()
	g._add_steps(g.effects.hooks("villain_turn_start")[0].call(g))
	_settle(g)
	assert(g.locations.all(func(l: LocationState) -> bool: return l.bombs == 0))
	assert(home.tokens.is_empty() and home.threat.remaining_health() == 4 and g.rescued_total == 0 and g.defeated_total == 2)
	assert(g.villain.health == life)
	assert(g.heroes.map(func(h: HeroState) -> int: return h.hand.size()) == [hands[0] - 1, hands[1] - 1, hands[2]])
	# In a villain turn it goes off before the plan is drawn.
	g = _game(["boom_boom", "dagger"])
	_clear(g)
	g.locations[0].bombs = 2
	g.locations[0].add_token(Sym.CIVILIAN)
	var from := g.log_lines.size()
	g._add_steps([g._villain_turn])
	_settle(g)
	var lines := g.log_lines.slice(from)
	var blasts := range(lines.size()).filter(func(i: int) -> bool: return "explodiert" in lines[i])
	assert(blasts.size() == 2 and g.storyline.size() >= 1)
	var plan: MasterPlanCard = g.storyline.filter(func(e: Dictionary) -> bool: return e.type == "villain")[0].card
	assert(lines.find_custom(func(l: String) -> bool: return plan.name in l) > blasts[1])


## Every villain's own rules get along with an explosion right beside him.
func _bombs_with_special_villains() -> void:
	for id: String in db.villains:
		if db.villains[id].get("mode", "") in ["days_of_future_past", "phoenix_five"] or db.villains[id].get("campaign_only", false):
			continue
		var g := _game(["boom_boom", "captain_britain", "cloak"], id)
		if g.game_over or g.locations.is_empty():
			continue
		g.villain_damageable = true
		var loc: LocationState = g.locations[g.villain.location]
		loc.bombs = 1
		g.heroes[0].location = loc.index
		g._add_steps([g._villain_turn])
		_settle(g)
		assert(g.game_over or g.locations.all(func(l: LocationState) -> bool: return l.bombs == 0), id)
		g.abandon()


func _away() -> void:
	var g := _game(["cloak", "dagger", "hulk"])
	_clear(g)
	var cloak: HeroState = g.heroes[0]
	var foe := _foe()
	g.locations[0].threat = foe
	g.locations[2].threat = _foe()
	g.villain.location = 0
	_play(g, cloak, "Darkforce Channelling")
	# His turn is over and he is nowhere.
	assert(cloak.away and cloak.away_with == foe and g.active_hero() == g.heroes[1])
	assert(cloak not in g.heroes_at(0) and not cloak.knocked_out() and g.locations[0].threat == null)
	var cards := cloak.hand.size()
	g.damage_hero(cloak, 2)
	g.trigger_bam(true)
	_settle(g)
	assert(cloak.hand.size() == cards and cloak.hand.size() > 0)
	# A save made meanwhile brings both back.
	var other := _game(["cloak", "dagger", "hulk"])
	assert(StateCodec.decode(other, StateCodec.encode(g)))
	assert(other.heroes[0].away and other.heroes[0].away_with.name == "Foe" and other.heroes[0].away_with not in other.locations.map(func(l: LocationState) -> ThreatCard: return l.threat))
	# At the start of his turn: any location without a threat, 2 damage, then the draw.
	g.current_hero = 0
	g.phase = GameController.Phase.VILLAIN
	g._add_steps([g._start_hero_turn])
	g.process()
	assert(g.pending.kind == "location" and g.pending.options.size() == 5)
	assert(not g.pending.options.any(func(o: Dictionary) -> bool: return o.value == 2))
	assert(cloak.away and cloak.hand.size() == cards)
	_settle(g, [g.locations[4].name])
	assert(not cloak.away and not cloak.ko and cloak.location == 4 and cloak.away_with == null)
	assert(g.locations[4].threat == foe and foe.remaining_health() == 3)
	assert(cloak.hand.size() == cards + 1 and g.phase == GameController.Phase.HERO_PLAY and g.active_hero() == cloak)
	# The two damage may finish him: that clears a threat like any other.
	foe.progress[Sym.ATTACK] = 3
	cloak.location = 4
	_play(g, cloak, "Darkforce Channelling")
	assert(cloak.away)
	var progress := _threats_done(g)
	g.current_hero = 0
	g._add_steps([g._start_hero_turn])
	_settle(g)
	assert(foe.cleared and _threats_done(g) == progress + 1)


func _threats_done(g: GameController) -> int:
	for m: Dictionary in g.missions:
		if m.counter == "threat":
			return m.progress
	return -1


## Played as his last card: he is knocked out like anybody else and still comes back.
func _away_on_the_last_card() -> void:
	var g := _game(["cloak", "dagger"])
	_clear(g)
	var cloak: HeroState = g.heroes[0]
	g.locations[0].threat = _foe()
	for c: HeroCard in cloak.hand:
		cloak.deck.put_bottom(c)
	cloak.hand.clear()
	_play(g, cloak, "Darkforce Channelling")
	assert(cloak.away and cloak.knocked_out() and g.log_lines.any(func(l: String) -> bool: return "Cloak ist K.O." in l))
	g.current_hero = 0
	g._add_steps([g._start_hero_turn])
	_settle(g)
	assert(not cloak.away and not cloak.ko and cloak.hand.size() == 4)


func _no_free_location() -> void:
	var g := _game(["cloak", "dagger"])
	_clear(g)
	var cloak: HeroState = g.heroes[0]
	var foe := _foe()
	g.locations[0].threat = foe
	_play(g, cloak, "Darkforce Channelling")
	for loc: LocationState in g.locations:
		loc.threat = _foe()
	g.current_hero = 0
	g._add_steps([g._start_hero_turn])
	_settle(g, [g.locations[3].name])
	assert(not cloak.away and cloak.location == 3 and cloak.away_with == foe and foe.remaining_health() == 5)
	g.locations[1].threat = null
	g._add_steps([g._start_hero_turn])
	_settle(g)
	assert(cloak.away_with == null and g.locations[1].threat == foe and foe.remaining_health() == 3 and cloak.location == 3)


## The riders' cards stay on their tiles, only the figure goes with him.
func _riders() -> void:
	var g := _game(["cloak", "dagger"], "apocalypse")
	var cloak: HeroState = g.heroes[0]
	var id: String = g.riders.pawns.keys()[0]
	cloak.location = g.riders.pawns[id]
	_play(g, cloak, "Darkforce Channelling")
	assert(cloak.away and g.riders.pawns[id] == -1 and g.riders.pawns.has(id))
	g.riders.sequence = [id]
	g.riders.ordered_bam(g)
	_settle(g)
	var life: int = g.riders.cards[id].remaining_health()
	g.current_hero = 0
	g._add_steps([g._start_hero_turn])
	_settle(g)
	assert(not cloak.away and g.riders.pawns[id] == cloak.location and g.riders.cards[id].remaining_health() == life - 2)


## Whoever follows a hero stays where he is while the hero is gone.
func _followers() -> void:
	var g := _game(["cloak", "dagger"], "sabretooth")
	var cloak: HeroState = g.heroes[0]
	assert(g.villain.behaviour.hunted_hero(g) == cloak and g.villain.behaviour.movement_target(g, null) == cloak.location)
	cloak.away = true
	assert(g.villain.behaviour.movement_target(g, null) == -1)


func _generation() -> void:
	var g := _game(["dagger", "cloak"])
	_clear(g)
	var dagger: HeroState = g.heroes[0]
	_play(g, dagger, "Lightforce Generation")
	g.locations[0].add_token(Sym.CIVILIAN)
	g.phase = GameController.Phase.VILLAIN
	for hand: int in [1, 2]:
		while dagger.hand.size() > hand:
			dagger.deck.put_bottom(dagger.hand.pop_back())
		while dagger.hand.size() < hand:
			dagger.draw_cards(1)
		g._add_steps([g._start_hero_turn])
		_settle(g, ["Verzichten"])
		assert(g.locations[0].count(Sym.CIVILIAN) == 1)
	while dagger.hand.size() > 1:
		dagger.deck.put_bottom(dagger.hand.pop_back())
	g._add_steps([g._start_hero_turn])
	g.process()
	assert(g.pending.is_empty(), "one card in hand is not enough")
	g._add_steps([g._start_hero_turn])
	g.process()
	assert(g.pending.options.size() == 2 and dagger.hand.size() == 2, "before the draw")
	g.resolve_choice(0)
	assert(g.locations[0].count(Sym.CIVILIAN) == 0 and g.rescued_total == 1 and dagger.hand.size() == 3)


func _teleport() -> void:
	var g := _game(["cloak", "dagger"])
	_clear(g)
	var cloak: HeroState = g.heroes[0]
	_play(g, cloak, "Darkforce Teleportation")
	g.turn.pool[Sym.MOVE] = 2
	assert(g.move_targets().size() == 5 and g.move_targets().values().all(func(cost: int) -> bool: return cost == 1))
	g.perform({"kind":"move", "to":3})
	_settle(g, ["Hier lassen"])
	assert(cloak.location == 3 and g.heroes[1].location == 0 and g.remaining(Sym.MOVE) == 1)
	# Face down it does nothing any more.
	g.turn.entry.facedown = true
	assert(g.move_targets().size() == 2)
	g.turn.entry.facedown = false
	g.heroes[1].location = 3
	g.perform({"kind":"move", "to":0})
	_settle(g, ["Mitnehmen"])
	assert(cloak.location == 0 and g.heroes[1].location == 0)


func _blockers() -> void:
	var g := _game(["cloak", "dagger"])
	_clear(g)
	var library := g.effects
	var cloak: HeroState = g.heroes[0]
	var bond := {"op":"bond", "partner":"dagger", "limit":3}
	assert("kann keine Karte" in library.blocked_reason(g, bond, cloak))
	g.heroes[1].hand.pop_back()
	assert(library.blocked_reason(g, bond, cloak).is_empty())
	g.heroes[1].location = 2
	assert("nicht an deinem Ort" in library.blocked_reason(g, bond, cloak))
	assert(not library.blocked_reason(g, {"op":"darkforce_channelling"}, cloak).is_empty())
	assert(not library.blocked_reason(g, {"op":"lightforce_purge"}, cloak).is_empty())
	assert(not library.blocked_reason(g, {"op":"lightforce_daggers"}, cloak).is_empty())


## Whole matches against every villain, once also alone with three heroes, always with somebody new.
func _random_games() -> void:
	var n := 0
	for id: String in db.villains:
		for solo: bool in [false, true]:
			db.scenario = original.duplicate(true)
			db.scenario.merge({"villain":id, "heroes":[IDS[n % 5], IDS[(n + 1) % 5], IDS[(n + 2) % 5]] if solo or n % 2 else ["cloak", "dagger"],
				"challenges":{"solo":solo}}, true)
			n += 1
			var g := GameController.new()
			g.setup(db, 400 + n)
			var rng := RandomNumberGenerator.new()
			rng.seed = n
			var steps := 0
			while not g.game_over and steps < 3000:
				steps += 1
				if not g.pending.is_empty():
					g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
					continue
				var actions := g.get_actions()
				assert(not actions.is_empty(), "%s: nothing to do" % id)
				var special := actions.filter(func(a: Dictionary) -> bool: return a.kind == "special")
				g.perform(special[0] if not special.is_empty() else actions[rng.randi_range(0, actions.size() - 1)])
			assert(g.game_over, "%s does not end" % id)
			g.abandon()
