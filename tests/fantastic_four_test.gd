extends SceneTree
## Fantastic Four setup, shared markers, villain dashboards and overflow timing.
const START := {
	"mister_fantastic":"Plasticity", "invisible_woman":"Invisibility",
	"the_thing":"Rock-Like Skin", "human_torch":"Pyrogenesis",
	"silver_surfer":"Cosmic Awareness", "doctor_doom_hero":"Pain Is for Lesser Men"}
const TEAM := ["mister_fantastic", "invisible_woman", "the_thing", "human_torch"]
const OTHER := ["silver_surfer", "doctor_doom_hero"]
var db := ContentDB.new()
var original: Dictionary


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_openers()
	_doom()
	_doombot_threats()
	_skrull()
	_locations()
	for size in [9, 6]:
		_takeover(size)
	_table()
	_challenge_menu()
	print("FANTASTIC_FOUR_OK")
	quit()


func _game(villain: String, heroes: Array, rules := {}) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain":villain, "training":true, "heroes":heroes, "challenges":rules,
		"location_pool":["shield_hq","stark_labs","central_park","baxter_building","mount_wundagore","4_yancy_street"]}, true)
	var g := GameController.new()
	g.setup(db, 17)
	_settle(g)
	return g


func _settle(g: GameController) -> void:
	g.process()
	while not g.pending.is_empty() and not g.game_over:
		g.resolve_choice(0)


func _openers() -> void:
	for id: String in START:
		var g := _game("ultron", [id, "hulk"], {"difficulty":"heroic"})
		var h: HeroState = g.heroes[0]
		assert(h.hand.filter(func(c: HeroCard) -> bool: return c.starting_hand).size() == 1)
		assert(h.hand[0].name == START[id])
		assert(g.team_cards.has("fantastic_four") == (id in TEAM))
		g.abandon()
	var solo := _game("ultron", TEAM.slice(0, 3), {"solo":true})
	for id: String in TEAM.slice(0, 3):
		assert(solo.heroes[0].hand.any(func(c: HeroCard) -> bool: return c.name == START[id]))
	assert(solo.team_cards == {"fantastic_four":[]})
	solo.abandon()


func _doom() -> void:
	for count in [2, 3, 4]:
		var g := _game("doctor_doom", TEAM.slice(0, count))
		var home := g.villain_start
		assert(g.villain.health == count * 2 + 1 and g.villain.location == home.index)
		assert(home.id == "latveria" and home.threat == null and home.count(Sym.DOOMBOT) == 3)
		assert(g.heroes[0].total_tokens() == 0 and home.count(Sym.THUG) == 3)
		assert(g.villain.behaviour.blocks_damage(g))
		if count < 4:
			g.abandon()
			continue
		for tile: LocationState in g.locations:
			tile.threat = null
		var loc: LocationState = g.locations[1]
		loc.slots = 8
		loc.tokens.clear()
		for n in 6:
			g.place_token(1, Sym.DOOMBOT)
		assert(loc.count(Sym.THUG) == 6 and loc.count(Sym.DOOMBOT) == 5 and loc.tokens.back() == Sym.THUG)
		g.defeat_thug(home.index)
		var m: Dictionary = g.missions.filter(func(item: Dictionary) -> bool: return item.counter == Sym.THUG)[0]
		assert(m.bots == [0] and m.progress == 1)
		assert(g.villain.behaviour.placement_piece(g, Sym.DOOMBOT) == Sym.THUG)
		MissionRules.complete_mission(g, m)
		assert(g.villain.behaviour.placement_piece(g, Sym.DOOMBOT) == Sym.DOOMBOT)
		home.threat = ThreatCard.from_dict(db.villains.doctor_doom.threats[0], count)
		assert(g.villain.behaviour.person_cost(g, loc, Sym.DOOMBOT, 1) == 2)
		assert(g.villain.behaviour.person_cost(g, loc, Sym.THUG, 1) == 1)
		home.threat = null
		var h: HeroState = g.heroes[0]
		h.location = home.index
		var before := h.hand.size()
		g.villain.behaviour.effect(g, "bam", {})
		_settle(g)
		assert(h.hand.size() == before - 2 and g.villain.plot_value == 2)
		h.tokens[Sym.HEROIC] = 2
		g.add_crisis(h, 2)
		g.perform({"kind":"play","index":0})
		_settle(g)
		var actions := g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == "forfeit_crisis")
		assert(not actions.is_empty())
		g.perform(actions[0])
		_settle(g)
		assert(g.crisis_tokens[h] == 1 and g.get_actions().all(func(a: Dictionary) -> bool: return a.kind != "forfeit_crisis"))
		g.abandon()


func _doombot_threats() -> void:
	var g := _game("doctor_doom", TEAM)
	for tile: LocationState in g.locations:
		tile.threat = null
	var danger: Array = db.villains.doctor_doom.threats
	var origin := g.villain_start
	var here: LocationState = g.locations[1]
	here.tokens.clear()
	here.slots = 5
	origin.threat = ThreatCard.from_dict(danger[1], 4)
	var group := {}
	for i in 2:
		g.place_token(here.index, Sym.DOOMBOT, "center", group)
		_settle(g)
	assert(here.tokens == [Sym.DOOMBOT, Sym.DOOMBOT, Sym.DOOMBOT])
	var h := g.active_hero()
	h.location = here.index
	g.perform({"kind":"play", "index":0})
	_settle(g)
	origin.threat = ThreatCard.from_dict(danger[0], 4)
	here.add_token(Sym.THUG)
	g.turn.pool = {Sym.MOVE:0, Sym.ATTACK:1, Sym.HEROIC:0, Sym.WILD:0}
	assert(not g._can_remove(here, Sym.THUG, Sym.ATTACK, 0))
	assert(g._can_remove(here, Sym.THUG, Sym.ATTACK, 3))
	origin.threat = ThreatCard.from_dict(danger[2], 4)
	var before := h.hand.size()
	g.perform({"kind":"attack_thug", "slot":0})
	_settle(g)
	assert(h.hand.size() == before - 1 and here.tokens == [Sym.DOOMBOT, Sym.DOOMBOT, Sym.THUG])
	assert(g.remaining(Sym.ATTACK) == 0)
	var deck := g.villain.deck.cards.duplicate()
	g.queue_effects([{"op":"interrogate"}], {"hero":h})
	g.process()
	assert(g.pending.is_empty() and g.villain.deck.cards == deck)
	g.abandon()


func _skrull() -> void:
	var g := _game("super_skrull", OTHER)
	var v := g.villain
	for s: String in [Sym.WILD, Sym.MOVE]:
		var card := HeroCard.from_dict({"symbols":[s]}, OTHER[0])
		g.storyline.append({"type":"hero", "hero":g.heroes[0], "card":card})
	var origin := v.location
	v.behaviour.effect(g, "matching", {})
	v.behaviour.start_plan()
	v.behaviour.effect(g, "bam", {"printed":true})
	_settle(g)
	assert(v.location == (origin + 1) % 6 and v.behaviour.blocks_damage(g))
	g.remove_crisis(v)
	assert(not v.behaviour.blocks_damage(g))
	for h: HeroState in g.heroes:
		assert(v.behaviour.on_knock_out(g, h))
		_settle(g)
		assert(g.game_over == (h == g.heroes.back()))
	assert(not g.won and v.ko_count == 2)
	g.abandon()


func _locations() -> void:
	var g := _game("ultron", TEAM)
	var h := g.active_hero()
	var before := h.hand.duplicate()
	var context := {"hero":h, "location":h.location}
	var tile: LocationState = g.locations[h.location]
	var slots := tile.slots
	for id in ["mount_wundagore", "4_yancy_street"]:
		g.queue_effects(db.locations[id].end_of_turn.effects, context)
		_settle(g)
	assert(h.hand.size() == before.size() and h.hand != before and not h.ko)
	assert(tile.slots == slots + 1 and tile.extra_slots == 1)
	g.abandon()


func _takeover(limit: int) -> void:
	var g := _game("doctor_doom", OTHER, {"takeover":limit})
	var loc := g.villain_start
	loc.slots = loc.tokens.size()
	for i in limit:
		g.place_token(loc.index, Sym.CIVILIAN if i % 2 == 0 else Sym.THUG)
		_settle(g)
		assert(g.villain.plot_value == i + 1)
		assert(g.challenges.excess.size() == i + 1)
		assert(g.game_over == (i == limit - 1))
	assert(not g.won)
	g.abandon()


func _table() -> void:
	var g := _game("doctor_doom", TEAM, {"takeover":9})
	var extras := preload("res://scripts/view/table_extras.gd").new()
	root.add_child(extras)
	extras.sync(g)
	assert(extras.has_node("FantasticFour") and extras.has_node("Takeover"))
	g.team_cards.fantastic_four.append(Sym.ATTACK)
	g.challenges.excess.append(Sym.DOOMBOT)
	extras.sync(g)
	assert(extras.get_node("FantasticFour").get_child_count() == 1)
	assert(extras.get_node("Takeover").get_child_count() == 1)
	g.team_cards.fantastic_four.clear()
	extras.sync(g)
	assert(extras.get_node("FantasticFour").get_child_count() == 0)
	extras.free()
	g.abandon()


func _challenge_menu() -> void:
	var menu := preload("res://scripts/view/menu/challenge_screen.gd").new()
	root.add_child(menu)
	var choice := {}
	menu.setup({}, func(draft: Dictionary, _play: bool) -> void: choice.merge(draft))
	assert(menu._takeover_print.disabled)
	for limit in [9, 0, 6]:
		var button := menu.find_child("Takeover%d" % limit, true, false) as Button
		button.pressed.emit()
		assert(menu._draft.takeover == limit and menu._takeover_print.disabled == (limit == 0))
	menu._apply(false)
	assert(choice.takeover == 6)
