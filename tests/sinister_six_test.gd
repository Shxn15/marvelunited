extends SceneTree
## Printed setup, card order, symbol payment, KO/overflow, both outcomes
## and the six independent villain behaviours.
const TEAM := ["iron_man","black_widow","hulk","thor"]
var db := ContentDB.new()
var g: GameController


func _init() -> void:
	db.load_all()
	_setup_and_order()
	_pay_and_win()
	_bams()
	_penalties()
	_singles()
	g.abandon()
	print("SINISTER_SIX_OK")
	quit()


func _start(id := "sinister_six", count := 2) -> void:
	if g:
		g.abandon()
	db.scenario = db.scenario.duplicate(true)
	db.scenario.heroes = TEAM.slice(0,count)
	db.scenario.villain = id
	db.scenario.training = true
	g = GameController.new()
	g.setup(db,72)
	_settle()


func _settle() -> void:
	g.process()
	for i in 100:
		if g.pending.is_empty():
			return
		g.resolve_choice(0)
	assert(false,"Zu viele Entscheidungen")


func _setup_and_order() -> void:
	for count in [2,3,4]:
		_start("sinister_six",count)
		assert(g.six.members.size() == 6 and not g.villain.in_play)
		assert(g.missions.is_empty() and g.villain_interval == 2 and g.villain.deck.size() == 16)
		for tile in g.locations:
			assert(not tile.threat and not tile.hidden_threat)
			var n := g.six.at(tile.index).size()
			assert(n == (2 if tile.index == g.villain.location or g.is_adjacent(tile.index,g.villain.location) else 0))
			tile.end_of_turn_effects = [{}]
			assert(tile.end_of_turn_available() == (n == 0))
		assert(g.active_hero().location == (g.villain.location + 3)%6)
		for m in g.six.members.values():
			assert(m.health == count and m.symbols.size() == 3 and ResourceLoader.exists(m.art))
			var v: Dictionary = db.villains[m.id]
			assert(v.master_plan.size() == 12 and v.threats.size() == 6)
			for card in v.master_plan + v.threats:
				assert(ResourceLoader.exists(card.art))
		for card in g.villain.deck.cards:
			assert(card.order.size() == 6 and card.move in [1,2])
			for id in g.six.members:
				assert(card.order.count(id) == 1)
			assert(g.six.order_for(card) == card.order.slice(0,6 if card.activate_all else 2))
	var normal := MasterPlanCard.from_dict(db.villains.sinister_six.master_plan[1])
	var full := MasterPlanCard.from_dict(db.villains.sinister_six.master_plan[0])
	g.six.members[normal.order[0]].health = 0
	assert(g.six.order_for(normal) == normal.order.slice(1,3))
	assert(g.six.order_for(full).size() == 5)
	for id in normal.order.slice(1,5):
		g.six.members[id].health = 0
	var last: SixEncounter.Member = g.six.members[normal.order.back()]
	assert(g.six.order_for(normal) == [last.id,last.id])
	for tile in g.locations:
		tile.tokens.clear()
		tile.slots = 4
	last.location = 0
	g.plan_bam_cancel = true
	g.six.plan(g,normal)
	_settle()
	assert(last.location == 2 and g.locations[1].tokens == [Sym.THUG] and g.locations[2].tokens == [Sym.CIVILIAN])


func _pay_and_win() -> void:
	_start()
	g.perform({"kind":"play","index":0})
	_settle()
	var h := g.active_hero()
	var m: SixEncounter.Member = g.six.members.mysterio
	g.turn.special_used = true
	g.turn.pool = {Sym.WILD:4}
	var pay := {"kind":"weak_spot","id":m.id,"symbol":Sym.HEROIC}
	g.perform(pay)
	assert(g.remaining(Sym.WILD) == 4 and m.covered.count(true) == 0)
	h.location = m.location
	var hit := {"kind":"six_attack","symbol":Sym.ATTACK,"id":m.id}
	g.perform(hit)
	assert(g.remaining(Sym.WILD) == 4 and m.health == 2)
	h.tokens[Sym.HEROIC] = 1
	g.perform(pay)
	assert(g.remaining(Sym.WILD) == 4 and g.remaining(Sym.HEROIC) == 0 and not m.vulnerable())
	g.perform(pay)
	g.perform(pay)
	assert(g.remaining(Sym.WILD) == 3 and m.covered == [false,true,true])
	assert(g.six.special_options(g,h,Sym.ATTACK).any(func(a): return a.value == "weak/mysterio"))
	assert(g.six.special_options(g,g.heroes[1],Sym.ATTACK).is_empty())
	g.six.contribute(g,m.id,Sym.ATTACK)
	assert(m.vulnerable())
	g.perform(hit)
	assert(g.remaining(Sym.WILD) == 2 and m.health == 1)
	g.perform(hit)
	assert(g.villain.health == 5 and not g.game_over and g.villain.hero_crisis_play == "")
	for actor in g.six.members.values():
		actor.covered.fill(true)
		g.six.hit(g,actor.id,10)
		_settle()
	assert(g.game_over and g.won and g.villain.health == 0)
	assert(g.locations.all(func(l): return not l.occupied))


func _bam(id: String, index: int) -> void:
	var m: SixEncounter.Member = g.six.members[id]
	m.location = index
	g.six._bam(g,m,{})
	_settle()


func _bams() -> void:
	_start()
	var h := g.active_hero()
	var other: HeroState = g.heroes[1]
	h.location = 0
	other.location = 2
	g.add_crisis(g.locations[2])
	var before := h.hand.size()
	_bam("doctor_octopus",0)
	assert(g.crisis_tokens[g.locations[0]] == 1 and h.hand.size() == before-1 and other.hand.size() == 2)
	_bam("electro",5)
	assert(h.hand.size() == before-2 and other.hand.size() == 2)
	_bam("mysterio",0)
	assert(g.crisis_tokens.has(h) and not g.crisis_tokens.has(other))
	g._start_hero_turn()
	_settle()
	assert(not g.crisis_tokens.has(h) and g.phase == GameController.Phase.HERO_ACTIONS)
	_start()
	h = g.active_hero()
	h.location = 1
	g.heroes[1].location = 3
	_bam("kraven",0)
	assert(h.hand.size() == 2 and g.heroes[1].hand.size() == 3)
	h.location = 3
	g.locations[0].tokens.clear()
	_bam("kraven",0)
	assert(g.locations[0].count(Sym.CIVILIAN) == 2)
	_bam("sandman",3)
	assert(g.six.members.sandman.health == 3 and h.hand.size() == 1)
	var v: SixEncounter.Member = g.six.members.vulture
	v.covered.fill(true)
	_bam("vulture",0)
	assert(g.locations[0].tokens.is_empty() and g.six.reserve.size() == 2)
	g.six.hit(g,v.id,2)
	_settle()
	g.six.hit(g,v.id,1)
	assert(v.health == 2 and g.six.reserve.is_empty() and g.locations[0].tokens.size() == 2)
	g._finish_hero_turn(false)
	assert(not g.six.protected_this_turn)


func _penalties() -> void:
	_start()
	g.locations[0].slots = 0
	var overflows := {}
	g.place_token(0,Sym.THUG,"",overflows)
	g.place_token(0,Sym.CIVILIAN,"",overflows)
	_settle()
	assert(g.villain.deck.size() == 15 and g.storyline.back().facedown)
	g._knock_out(g.active_hero())
	_settle()
	assert(g.villain.deck.size() == 14 and g.storyline.size() == 2 and g.storyline.back().facedown)
	g.villain.deck.cards.clear()
	g.blind_plan()
	assert(g.game_over and not g.won)
	_start()
	g.scenario.training = false
	g.active_hero().hand.clear()
	g.active_hero().deck.cards.clear()
	g._start_hero_turn()
	assert(g.game_over and not g.won)


func _singles() -> void:
	_start("doctor_octopus")
	var old: LocationState = g.locations[2]
	g.active_hero().location = 1
	g.add_crisis(g.locations[1],3)
	_settle()
	assert(g.locations.size() == 5 and old.index == 1 and g.locations[1] == old and g.villain.plot_value == 1)
	assert(g.active_hero().location in [0,1])
	_start("electro")
	g.add_crisis(g.locations[5])
	g.add_crisis(g.locations[5])
	assert(g.locations[5].end_blocked and g.locations[0].end_blocked and g.villain.plot_value == 2)
	g.remove_crisis(g.locations[0])
	assert(not g.locations[0].end_blocked and g.villain.plot_value == 1)
	for i in 5:
		g.add_crisis(g.locations[5])
	assert(g.game_over and not g.won)
	_start("kraven")
	g.heroes[0].ko = true
	g._knock_out(g.heroes[1])
	assert(g.game_over and not g.won)
	_start("mysterio")
	assert(g.locations.all(func(l): return l.hidden_threat != null and not l.threat))
	g.perform({"kind":"play","index":0})
	_settle()
	g.turn.pool[Sym.WILD] = 1
	var tile: LocationState = g.locations[g.active_hero().location]
	g.perform({"kind":"reveal_threat","symbol":Sym.MOVE})
	_settle()
	assert(tile.hidden_threat == null and tile.threat != null)
	g.villain.behaviour.effect(g,"shuffle",{})
	assert(g.locations.all(func(l): return l.hidden_threat != null and not l.threat))
	_start("sandman")
	g.villain.health = 18
	g.villain.behaviour.effect(g,"regenerate",{"location":0})
	assert(g.game_over and not g.won and g.villain.health == 20)
	for count in [2,3,4]:
		_start("vulture",count)
		assert(g.villain.plot_max == 13-2*count and g.locations.all(func(l): return g.crisis_tokens[l] == 3))
		g.villain.behaviour.effect(g,"steal",{"location":0})
		assert(g.crisis_tokens[g.locations[0]] == 2 and g.villain.plot_value == 1)
