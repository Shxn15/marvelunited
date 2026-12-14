extends SceneTree
## Printed setup, targeted rule examples and paced vs. instant replays.
const IDS := ["baron_zemo", "bullseye", "carnage", "corvus_glaive", "dormammu",
	"green_goblin", "hela", "kang", "killmonger", "kingpin", "loki", "modok",
	"rhino", "ronan", "venom"]
const BACKS := ["dormammu", "green_goblin", "hela", "kingpin", "modok", "rhino"]
const TEAM := ["iron_man", "black_widow", "hulk", "thor"]
var db := ContentDB.new()
var g: GameController


func _init() -> void:
	db.load_all()
	_catalog()
	_kingpin()
	_goblin()
	_hela()
	_dormammu()
	_modok()
	_rhino()
	_zemo()
	_zemo_locations()
	_carnage()
	_killmonger()
	_kang()
	_corvus()
	_loki()
	_ronan()
	_bullseye()
	_venom()
	_replays()
	print("EXPANSION_VILLAINS_OK · 15 Gegner, 180 Masterpläne, 90 Gefahren, 45 Wiederholungen")
	quit()


func _start(id: String, count := 2, seed_value := 27, training := true, paced := false) -> GameController:
	db.scenario = db.scenario.duplicate(true)
	db.scenario.heroes = TEAM.slice(0, count)
	db.scenario.villain = id
	db.scenario.training = training
	var game := GameController.new()
	game.paced = paced
	if paced:
		game.presentation.connect(func(_event): pass)
	game.setup(db, seed_value)
	return game


func _settle() -> void:
	g.process()
	for i in 200:
		if g.waiting:
			g.resume_presentation()
		elif not g.pending.is_empty():
			g.resolve_choice(0)
		else:
			return
	assert(false, "Unerwartete Entscheidungsschleife")


func _fixture(id: String, count := 2) -> void:
	g = _start(id, count)
	_settle()
	for loc in g.locations:
		loc.tokens.clear()
		loc.slots = 4
		loc.threat = null
	for h in g.heroes:
		h.location = 0
		h.draw_cards(4 - h.hand.size())
	g.villain.location = 0


func _plan(n: int) -> MasterPlanCard:
	return MasterPlanCard.from_dict(db.villains[g.villain.id].master_plan[n-1])


func _threat(n: int, index := 0) -> ThreatCard:
	var card := ThreatCard.from_dict(db.villains[g.villain.id].threats[n-1])
	g.locations[index].threat = card
	return card


func _actions(pool: Dictionary) -> void:
	g.perform({"kind":"play", "index":0})
	_settle()
	g.turn.pool = pool


func _full(index: int, n := 2) -> void:
	assert(g.villain.location == index)
	var loc: LocationState = g.locations[index]
	while loc.free_slots() > 0:
		loc.add_token(Sym.THUG)
	var card := MasterPlanCard.new()
	card.spawn = {"center":[]}
	for i in n:
		card.spawn.center.append(Sym.THUG)
	g._add_steps([g._villain_spawn.bind(card)])
	_settle()


func _catalog() -> void:
	var lib := EffectLibrary.new()
	for id in IDS:
		var data: Dictionary = db.villains[id]
		assert(ResourceLoader.exists(data.dashboard) and ResourceLoader.exists(data.back))
		assert(data.has("dashboard_back") == BACKS.has(id))
		if id in BACKS:
			assert(ResourceLoader.exists(data.dashboard_back) and not data.setup_text.is_empty())
		assert(data.master_plan.size() == 12 and data.threats.size() == 6)
		var unique := {}
		for card in data.master_plan + data.threats:
			assert(not unique.has(card.id) and ResourceLoader.exists(card.art))
			unique[card.id] = true
		for source in [data.bam, data.overflow] + data.threats + data.master_plan.map(func(c): return c.get("special", {})):
			for effect in source.get("effects", []):
				assert(lib.has_op(effect.op), id + " · " + effect.op)
		for count in [2,3,4]:
			g = _start(id, count)
			_settle()
			assert(g.villain.health == int(data.health[str(count)]))
			assert(g.villain.deck.size() == (8 + count if id == "dormammu" else 12))
			if id == "dormammu":
				assert(g.villain.deck.cards.filter(func(c): return c.name == "Ritual").size() == count)
			if id == "venom":
				assert(g.villain.crisis_limit == [8,6,4][count-2])
			if id in ["bullseye", "corvus_glaive"]:
				assert(g.villain.ko_limit == count)
			if data.has("first_card"):
				assert(g.villain.deck.cards.front().id == data.first_card)
			for loc in g.locations:
				assert(loc.has_active_threat() == (id != "green_goblin"))


func _kingpin() -> void:
	g = _start("kingpin")
	var plans := g.villain.plans.duplicate()
	plans.sort()
	assert(plans == [1,2,3,4,5,6])
	for loc in g.locations:
		assert(loc.plan_number == g.villain.plans[loc.index])
		if loc.has_passive("corrupt"):
			assert(loc.count(Sym.CIVILIAN) == 0)
			loc.tokens.clear()
			loc.add_token(Sym.CIVILIAN)
			assert(loc.tokens == [Sym.THUG] and g._person_cost(loc, Sym.THUG) == 2)
	assert(not g._mission_progress(Sym.THUG,0,0))
	assert(not g._mission_progress(Sym.CIVILIAN,0,0))
	for n in range(1,7):
		var target := g.villain.plans.find(n)
		g._villain_move(_plan(6+n))
		assert(g.villain.location == target and g.locations[target].plan_number == 0)
		assert(g.game_over == (n == 6))
	_fixture("kingpin")
	_actions({Sym.MOVE:1})
	g.villain.deck.cards = [_plan(2)]
	g._knock_out(g.heroes[1])
	_settle()
	assert(g.phase == GameController.Phase.HERO_ACTIONS and g.remaining(Sym.MOVE) == 1)
	assert(g.storyline.size() == 2 and g.locations[2].count(Sym.THUG) == 3)
	_full(1)
	assert(g.heroes[0].hand.size() == 3)
	g.heroes[0].location = 1
	_full(1)
	assert(g.heroes[0].hand.size() == 2)


func _goblin() -> void:
	_fixture("green_goblin")
	assert(g.villain.threat_deck.size() == 6)
	g.villain.threat_deck.sort_custom(func(a,b): return a.id < b.id)
	g.trigger_bam(true)
	_settle()
	var loc: LocationState = g.locations[1]
	assert(loc.has_active_threat() and loc.count(Sym.THUG) == 1)
	loc.threat.cleared = true
	g._threat_cleared(loc)
	assert(g.villain.threat_deck.size() == 6 and g.missions[2].progress == 1)
	g.locations[0].add_token(Sym.CIVILIAN)
	g._villain_special(_plan(5))
	_settle()
	g.villain_damageable = true
	assert(g.villain.hostages == 1 and not g.can_damage_villain())
	_actions({Sym.HEROIC:1, Sym.WILD:1})
	g.perform({"kind":"free_hostage"})
	assert(g.villain.hostages == 0 and g.can_damage_villain() and g.missions[0].progress == 1)
	assert(g.remaining(Sym.WILD) == 0 and g.remaining(Sym.HEROIC) == 0)
	for n in 6:
		_full(0)
		assert(g.game_over == (n == 5))
	_fixture("green_goblin")
	g.villain_damageable = true
	_actions({Sym.ATTACK:g.villain.health})
	_defeat()


func _hela() -> void:
	g = _start("hela")
	assert(not g.villain.in_play and g.villain.deck.cards[0].id == "hela_1")
	g._add_steps([g._villain_turn])
	_settle()
	assert(not g.villain.in_play)
	g.heroes[0].location = 3
	g._villain_move(_plan(5))
	_settle()
	assert(g.villain.in_play and g.villain.location == 3)
	_fixture("hela")
	g.villain.in_play = true
	g.villain_damageable = true
	var wolf := _threat(1, 2)
	var hp := wolf.remaining_health()
	_full(0)
	assert(wolf.remaining_health() == hp + 1 and not g.can_damage_villain())
	wolf.cleared = true
	g._threat_cleared(g.locations[2])
	assert(g.can_damage_villain())
	g._villain_special(_plan(2))
	_settle()
	assert(g.has_threat_rule("fenris") and not g.can_damage_villain())
	g._knock_out(g.heroes[0])
	g._knock_out(g.heroes[1])
	assert(g.game_over and not g.won)
	g.abandon()


func _dormammu() -> void:
	_fixture("dormammu", 3)
	_full(0)
	assert(g.villain.plot_value == 2)
	g._knock_out(g.heroes[1])
	assert(g.villain.plot_value == 5)
	g._villain_special(_plan(7))
	_settle()
	assert(g.villain.plot_value == 9)
	for m in g.missions.slice(0,2):
		m.progress = m.slots - 1
		g._mission_progress(m.counter,0,0)
		_settle()
	assert(g.villain.deck.size() == 10 and not g.can_damage_villain())
	g.villain.deck.cards = [_plan(2)]
	g._add_steps([g._villain_turn])
	_settle()
	assert(g.game_over and g.won)
	_fixture("dormammu")
	g.advance_plot(20)
	assert(g.game_over and not g.won)


func _modok() -> void:
	for seed_value in range(1,21):
		g = _start("modok", 2, seed_value)
		assert(not g.locations[g.heroes[0].location].has_passive("face_down"))
		g._add_steps([g._villain_turn])
		_settle()
		assert(g.villain.location == g.heroes[0].location and not g.game_over)
	_fixture("modok")
	for i in 3:
		g.storyline.append({"type":"hero", "hero":g.heroes[0], "card":g.heroes[0].hand[i]})
	g.storyline.append({"type":"villain","card":_plan(8)})
	g.trigger_bam(true)
	_settle()
	assert(g.storyline[0].facedown and not g.storyline[1].has("facedown"))
	g.storyline.append({"type":"villain","card":_plan(1)})
	g.trigger_bam(true)
	_settle()
	assert(g.game_over and not g.won)
	_fixture("modok")
	_threat(2)
	g.perform({"kind":"play","index":0})
	assert(g.game_over and g.storyline[0].facedown)


func _rhino() -> void:
	_fixture("rhino")
	g.phase = GameController.Phase.VILLAIN
	g._villain_move(_plan(9))
	assert(g.villain.steps_moved == 6)
	g.trigger_bam(false)
	_settle()
	for h in g.heroes:
		assert(h.ko and h.location == 1 and g.crisis_tokens.has(h))
	assert(g.phase == GameController.Phase.VILLAIN and not g.game_over)
	_fixture("rhino")
	g.add_crisis(g.heroes[0])
	g.perform({"kind":"play","index":0})
	assert(g.storyline.back().facedown and not g.crisis_tokens.has(g.heroes[0]))
	assert(g.story_symbols(g.storyline.back()).is_empty() and g.turn.special_used)
	_full(0)
	assert(g.storyline.back().type == "villain" and g.storyline.back().facedown)
	g.villain_damageable = true
	g.turn.pool = {Sym.ATTACK:g.villain.health}
	_defeat()


func _defeat() -> void:
	for i in g.villain.health:
		assert(g.get_actions().any(func(a): return a.kind == "attack_villain"))
		g.perform({"kind":"attack_villain"})
	assert(g.game_over and g.won)


func _zemo() -> void:
	_fixture("baron_zemo")
	var henchman := _threat(2)
	_threat(1,2)
	assert(not g.can_hit_henchman(g.locations[0]))
	g.heroes[0].hand[0].symbols = [Sym.HEROIC, Sym.ATTACK]
	_actions({Sym.HEROIC:1, Sym.WILD:1})
	g.perform({"kind":"threat","symbol":Sym.HEROIC})
	assert(henchman.cleared and g.missions[2].progress == 1)
	assert(g.remaining(Sym.HEROIC) + g.remaining(Sym.WILD) == 0)
	g.add_crisis(g.heroes[0], 3)
	g.perform({"kind":"end_turn"})
	assert(g.pending.options.size() == 2)
	g.resolve_choice(1)
	assert(g.storyline[0].covered == [Sym.ATTACK, Sym.HEROIC])
	assert(g.story_symbols(g.storyline[0]).is_empty() and g.crisis_tokens[g.heroes[0]] == 1)


func _zemo_locations() -> void:
	# Resolve Zemo before the final location effect. Swapping the just-played
	# card must not transfer its Crisis token to the replacement.
	_fixture("baron_zemo")
	g.locations[0] = LocationState.from_dict(db.locations.stark_labs, 0)
	var original: HeroCard = g.heroes[0].hand[0]
	original.symbols = [Sym.ATTACK]
	_actions({})
	g.add_crisis(g.heroes[0])
	g.perform({"kind":"end_turn","use_location":true})
	_settle()
	assert(original in g.heroes[0].hand and not g.crisis_tokens.has(g.heroes[0]))
	assert(not g.storyline[0].has("covered"))
	_fixture("baron_zemo")
	g.locations[0] = LocationState.from_dict(db.locations.shield_hq, 0)
	g.heroes[0].hand[0].symbols = [Sym.ATTACK,Sym.HEROIC]
	_actions({})
	g.add_crisis(g.heroes[0],2)
	g.perform({"kind":"end_turn","use_location":true})
	_settle()
	assert(g.story_symbols(g.storyline[0]) == [Sym.ATTACK])
	assert(g.storyline[0].covered == [Sym.HEROIC] and g.heroes[0].hand.size() == 2)


func _carnage() -> void:
	_fixture("carnage")
	var loc: LocationState = g.locations[0]
	loc.tokens = [Sym.THUG,Sym.CIVILIAN,Sym.CIVILIAN,Sym.CIVILIAN]
	g.trigger_bam(false)
	_settle()
	assert(loc.marked_slots == [1,2,3])
	g.defeat_thug(0)
	g.rescue_civilian(0)
	assert(loc.marked_slots == [0,1] and g.missions[0].progress == 1)
	_full(0)
	assert(g.villain.plot_value == 2 and loc.marked_slots.is_empty())
	g._knock_out(g.heroes[1])
	_settle()
	assert(g.villain.plot_value == 3)
	g.advance_plot(7)
	assert(g.game_over and not g.won)


func _killmonger() -> void:
	_fixture("killmonger")
	var loc: LocationState = g.locations[0]
	loc.tokens = [Sym.THUG, Sym.CIVILIAN, Sym.CIVILIAN]
	g.trigger_bam(false)
	_settle()
	assert(loc.blocked_slots == 1 and loc.free_slots() == 1 and loc.tokens == [Sym.CIVILIAN, Sym.CIVILIAN])
	g._villain_special(_plan(11))
	_settle()
	assert(loc.blocked_slots == 3 and loc.free_slots() == 1 and loc.tokens.is_empty())
	for i in range(1,4):
		g.add_crisis(g.locations[i],3)
	assert(g.game_over and not g.won)


func _kang() -> void:
	_fixture("kang")
	_threat(3,3)
	g.villain.health = 1
	g.villain_damageable = true
	g._villain_move(_plan(7))
	g._villain_spawn(_plan(2))
	_settle()
	assert(not g.can_damage_villain() and g.locations.all(func(l): return l.tokens.is_empty()))
	g.trigger_bam(true)
	_settle()
	assert(g.locations.all(func(l): return l.tokens == [Sym.THUG]))
	g.heroes[0].location = 1
	g.heroes[1].location = 1
	g._villain_move(_plan(8))
	_settle()
	assert(g.villain.location == 1 and g.villain.in_play and g.villain.health == g.villain.max_health)
	assert(g.heroes[0].hand.size() == 2)
	_threat(2,2)
	assert(not g.can_damage_villain())
	g.add_crisis(g.locations[0])
	assert(g.locations[0].end_blocked)
	g.remove_crisis(g.locations[0])
	assert(not g.locations[0].end_blocked)


func _corvus() -> void:
	_fixture("corvus_glaive")
	g.heroes[0].location = 1
	g.heroes[1].location = 3
	g._villain_move(_plan(9))
	g._villain_special(_plan(9))
	_settle()
	assert(g.villain.location == 1 and g.heroes[0].hand.size() == 2)
	_fixture("corvus_glaive")
	_threat(1,1)
	g.locations[1].tokens = [Sym.CIVILIAN]
	g.villain.deck.cards = [_plan(2), _plan(4)]
	g._add_steps([g._villain_turn])
	_settle()
	assert(g.storyline.size() == 2 and g.villain.location == 3)
	assert(g.locations[1].count(Sym.CIVILIAN) == _plan(2).spawn.get("center",[]).count(Sym.CIVILIAN))


func _loki() -> void:
	_fixture("loki")
	_full(0)
	assert(g.villain.health == g.villain.max_health + 1)
	g._knock_out(g.heroes[1])
	assert(g.storyline.size() == 1 and g.storyline[0].facedown)
	_threat(3,4)
	g._villain_move(_plan(12))
	g.villain_damageable = true
	assert(g.villain.location == 4 and not g.can_damage_villain())
	_fixture("loki")
	_threat(5)
	g.heroes[0].hand.resize(2)
	g.villain_damageable = true
	_actions({Sym.ATTACK:1})
	g.perform({"kind":"attack_villain"})
	_settle()
	assert(g.heroes[0].ko and g.current_hero == 1 and g.phase == GameController.Phase.HERO_PLAY)


func _ronan() -> void:
	_fixture("ronan")
	g.heroes[1].location = 4
	g._villain_move(_plan(5))
	assert(g.villain.location == 4 and g.villain.steps_moved == 2)
	var prison := _threat(1)
	_actions({Sym.WILD:3})
	for symbol in [Sym.MOVE, Sym.HEROIC, Sym.ATTACK]:
		g.perform({"kind":"threat","symbol":symbol})
	assert(prison.cleared and g.remaining(Sym.WILD) == 0)
	_fixture("ronan")
	_threat(5)
	g.heroes[0].hand.resize(1)
	g.heroes[1].location = 4
	var deck_size: int = g.heroes[0].deck.size()
	g.phase = GameController.Phase.VILLAIN
	g._add_steps([g._start_hero_turn])
	_settle()
	assert(g.heroes[0].ko and g.current_hero == 1 and g.villain.ko_count == 1)
	assert(g.heroes[0].deck.size() == deck_size + 1 and g.villain.ko_limit == 4)


func _bullseye() -> void:
	_fixture("bullseye")
	g.villain_damageable = true
	_threat(1,4)
	g.damage_villain(20)
	assert(not g.game_over and g.villain.health == 1 and not g.can_damage_villain())
	_full(0)
	assert(g.game_over and not g.won)
	_fixture("bullseye")
	g.heroes[1].location = 1
	g.phase = GameController.Phase.VILLAIN
	g._knock_out(g.heroes[0])
	_settle()
	assert(g.heroes[1].hand.size() == 4)
	g._knock_out(g.heroes[1])
	assert(g.game_over and g.villain.ko_count == 2)


func _venom() -> void:
	_fixture("venom")
	g.add_crisis(g.heroes[1])
	g.trigger_bam(false)
	_settle()
	assert(g.heroes[0].hand.size() == 3 and g.heroes[1].hand.size() == 2)
	assert(g.crisis_tokens[g.heroes[0]] == 1 and g.crisis_tokens[g.heroes[1]] == 2)
	g.add_crisis(g.heroes[1], 6)
	assert(g.heroes[1].eliminated and not g.game_over)
	_actions({})
	g.perform({"kind":"end_turn"})
	assert(g.current_hero == 0)
	g.add_crisis(g.heroes[0],7)
	assert(g.game_over and not g.won)


func _replays() -> void:
	for id in IDS:
		for count in [2,3,4]:
			g = _start(id, count, 10+count, false, true)
			_settle()
			for i in 180:
				if g.game_over:
					break
				assert(not g.get_actions().is_empty(), id)
				if g.phase == GameController.Phase.HERO_PLAY:
					g.perform({"kind":"play","index":0})
				else:
					g.perform({"kind":"end_turn"})
				_settle()
			assert(g.game_over, id)
			var instant := _start(id, count, g.initial_seed, false)
			for item in g.journal:
				if item.has("choice"):
					instant.resolve_choice(item.choice)
				else:
					instant.perform(item.action)
			assert(instant.game_over and instant.game_over_reason == g.game_over_reason, id)
			assert(instant.log_lines == g.log_lines and instant.rng.state == g.rng.state, id)
