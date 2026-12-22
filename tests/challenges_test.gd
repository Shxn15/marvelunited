extends SceneTree
## Printed setup, sharing, choices, overflow, crisis pages and alternate victories.
const WANDA := "scarlet_witch_villain"
const Rules := preload("res://scripts/core/match_challenges.gd")
const Bot := preload("res://tests/bot.gd")
const PACKS := {
	"Tales of Asgard": ["thor","korg","valkyrie","beta_ray_bill","loki"],
	"Guardians of the Galaxy Remix": ["star_lord","rocket","groot","gamora","ronan"],
	"Rise of the Black Panther": ["black_panther","shuri","winter_soldier","killmonger"],
	"Enter the Spider-Verse": ["spider_man","miles_morales","ghost_spider","spider_ham","green_goblin"]
}
var db := ContentDB.new()
var original: Dictionary


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	_sets_and_decks()
	_link_and_press()
	_witch()
	_witch_orders()
	_cross_effects()
	_modes()
	print("CHALLENGES_OK")
	quit()


func _game(id: String, rules: Dictionary, team := ["iron_man","hulk"], training := true, seed_value := 16) -> GameController:
	db.scenario = original.duplicate(true)
	db.scenario.merge({"villain":id,"heroes":team,"training":training,"challenges":rules},true)
	var g := GameController.new()
	g.setup(db, seed_value)
	return g


func _sets_and_decks() -> void:
	var catalog := RosterCatalog.new()
	for pack in PACKS:
		var list := []
		for kind in ["hero","villain"]:
			var actors := db.heroes if kind == "hero" else db.villains
			for actor in actors.values():
				if catalog.matches(kind, actor, "", "", pack, false):
					list.append(actor.id)
		assert(list.size() == PACKS[pack].size() and list.all(func(id): return id in PACKS[pack]),pack)
	for i in 4:
		var rules := Rules.new()
		rules.configure({"challenges":{"difficulty":Rules.LEVELS[i]}}, {})
		for data in db.heroes.values():
			var h := HeroState.from_dict(data, 0)
			var powers := h.deck.cards.filter(func(c): return c.has_special())
			var original_cards := h.deck.cards.duplicate()
			rules.prepare_deck(h)
			assert(powers.all(func(c): return c in h.deck.cards))
			# Each level removes one plain Joker (n = 1) or Joker + Joker card (n = 2), if the deck has one.
			var expected := 12
			for n in [1,2]:
				var matches := func(c): return c.symbols.size() == n and c.symbols.count(Sym.WILD) == n and not c.has_special()
				var has_card := original_cards.any(matches)
				var removed := original_cards.filter(matches).size() - h.deck.cards.filter(matches).size()
				assert(removed == int(has_card and (i == n or i == 3)), h.id)
				expected -= removed
			assert(h.deck.size() == expected, h.id)
	assert(db.heroes.has("scarlet_witch") and db.villains.has(WANDA))


func _link_and_press() -> void:
	var g := _game("ultron", {"endangered_locations":true,"secret_identity":true,"plan_b":true})
	assert(g.pending.options.size() == 6)
	g.resolve_choice(0)
	assert(g.pending.options.size() == 5)
	g.resolve_choice(0)
	var h := g.active_hero()
	var tile: LocationState = g.locations[0]
	assert(g.challenges.links[tile] == h and g.challenges.links[g.locations[1]] == g.heroes[1])
	assert(g.challenges.press.size() == 3 and g.challenges.press.has(g.locations[g.villain.location]))
	assert(g.missions.map(func(m): return m.slots) == [12,12,6])
	for loc in g.locations:
		loc.threat = null
		loc.tokens.clear()
	for i in tile.slots:
		tile.add_token(Sym.THUG)
	var group := {}
	var before := h.hand.size()
	for i in 2:
		g.place_token(0, Sym.THUG, "", group)
	g.process()
	assert(g.pending.kind == "discard" and g.pending.chooser == h)
	g.resolve_choice(0)
	assert(g.pending.is_empty() and h.hand.size() == before-1)
	g.perform({"kind":"play","index":0})
	g.turn.pool = {Sym.MOVE:2,Sym.HEROIC:4,Sym.ATTACK:0,Sym.WILD:0}
	g.challenges.press = {g.locations[h.location]:2}
	g.perform({"kind":"journalist"})
	assert(g.pending.options.size() == 2)
	g.resolve_choice(0)
	assert(g.turn.pool.heroic == 3 and g.challenges.press.size() == 2)
	assert(g.challenges.exposure[h] == 1)
	g.challenges.observe(g, Sym.ATTACK)
	assert(g.challenges.exposure[h] == 1)
	g.turn.erase("observed")
	g.challenges.observe(g, Sym.MOVE)
	assert(g.challenges.exposure[h] == 1)
	g.challenges.observe(g, Sym.HEROIC)
	g.turn.erase("observed")
	g.challenges.observe(g, "special")
	g.process()
	if not g.pending.is_empty():
		g.resolve_choice(0)
	assert(g.challenges.exposure[h] == 3 and g.challenges.concealed.has(h))
	h.draw_cards(1)
	g.phase = GameController.Phase.HERO_PLAY
	var preview := PlayPreview.preview(g,0)
	assert(preview.facedown and preview.own.is_empty() and g.challenges.concealed.has(h))
	g.perform({"kind":"play","index":0})
	assert(g.storyline.back().facedown and g.turn.special_used and not g.challenges.concealed.has(h))
	assert(g.turn.pool == preview.pool)
	for m in g.missions:
		MissionRules.complete_mission(g,m)
		g.process()
	assert(g.won and g.game_over_reason.contains("Plan B"))


func _witch() -> void:
	var g := _game(WANDA, {}, ["groot","thor"])
	var h := g.active_hero()
	assert(g.pending.options.size() == 10)
	for i in 3:
		g.resolve_choice(0)
	assert(h.deck.size() + h.hand.size() == 9)
	var rules = g.villain.behaviour
	assert(rules.reserve[h].size() == 3 and rules.reserve[g.heroes[1]].size() == 3)
	assert(g.villain.deck.cards.front().id == g.villain.first_card)
	var first: HeroCard = rules.reserve[h][0]
	MissionRules.complete_mission(g,g.missions[0])
	g.process()
	assert(g.pending.options.size() == 4)
	g.resolve_choice(0)
	g.resolve_choice(3)
	assert(h.deck.cards.front() == first and rules.reserve[h].size() == 2)
	g.perform({"kind":"play","index":0})
	g.villain_damageable = true
	h.location = g.villain.location
	g.turn.pool[Sym.HEROIC] = 2
	assert(g.get_actions().any(func(a): return a.kind == "heroic_hit"))
	g.perform({"kind":"heroic_hit"})
	assert(g.villain.health == 1 and g.turn.pool.heroic == 1)
	var before := h.hand.size()
	g.trigger_bam(true)
	g.process()
	g.resolve_choice(0)
	assert(h.hand.size() == before-1)
	var tile: LocationState = g.locations[h.location]
	assert(tile.threat.progress.crisis == 1)
	for i in 2:
		rules.effect(g, "overflow", {"location":tile.index})
	assert(tile.threat.cleared and g.villain.health == 3 and g.missions[2].progress == 1)
	var next: LocationState = g.locations[(tile.index+1)%6]
	rules.effect(g, "overflow", {"location":tile.index})
	assert(next.threat.progress.crisis == 2)
	var count := g.villain.deck.size()
	g._knock_out(h)
	assert(g.villain.deck.size() == count-1)
	for loc in g.locations:
		while loc.has_active_threat() and not g.game_over:
			rules.effect(g, "overflow", {"location":loc.index})
	assert(g.game_over and not g.won and g.game_over_reason.contains("Darkhold"))


func _witch_orders() -> void:
	var g := _game(WANDA, {}, ["captain_america","hulk"], false)
	var h := g.active_hero()
	assert(g.storyline.front().card.id == g.villain.first_card)
	assert(g.villain.behaviour.protects_threats(g))
	var entry := {"type":"hero","card":HeroCard.from_dict(db.heroes.adam_warlock.deck[10],"adam_warlock"),"hero":h}
	g.storyline.append(entry)
	var copy := entry.duplicate()
	g.storyline.append(copy)
	g.villain.behaviour.effect(g, "flip", {})
	assert(entry.get("facedown",false) and not copy.has("facedown"))
	h.location = g.neighbors(g.villain.location)[0]
	g.perform({"kind":"play","index":0})
	g.turn.pool[Sym.MOVE] = 5
	g.villain.behaviour.effect(g, "block", {})
	assert(not g.move_targets().has(g.villain.location))
	g.villain.behaviour.start_plan()
	assert(g.move_targets().has(g.villain.location))
	g.villain.behaviour.effect(g, "empty", {})
	g.process()
	for loc in g.locations:
		assert(loc.threat.progress.crisis > 0)


func _cross_effects() -> void:
	var g := _game("bullseye", {})
	assert(g.has_threat_rule("no_win"))
	g._win("Common Sense")
	assert(not g.game_over)
	g = _game("green_goblin", {})
	var data: Dictionary = db.villains.green_goblin.master_plan.filter(func(c): return c.get("name") == "Goblin Formula").front()
	var card := MasterPlanCard.from_dict(data)
	var hp := g.villain.health
	g.storyline.append({"type":"villain","card":card})
	g.villain.max_health += 1
	g.villain.health += 1
	g.effects.execute(g, {"op":"eye_agamotto"}, {"hero":g.active_hero()})
	g.resolve_choice(1)
	assert(g.storyline.is_empty() and g.villain.health == hp and g.villain.max_health == hp)
	g = _game("vulture", {})
	g.villain.location = g.locations.filter(func(l): return l.has_passive("wings")).front().index
	g.turn["precision_shot"] = true
	hp = g.villain.health
	g.damage_villain(2)
	assert(g.villain.health == hp-2)
	g.abandon()


func _modes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6345
	var i := 0
	for villain in db.villains:
		var config := {"plan_b":true,"difficulty":Rules.LEVELS[i%4],"secret_identity":true,"endangered_locations":true}
		var g := _game(villain, config, ["doctor_strange","black_cat","groot"], false, 284+i)
		assert(g.challenges.plan_b == (villain not in ["sinister_six", "deadpool", "horsemen", "apocalypse", "nimrod"]))
		for step in 2000:
			if g.game_over:
				break
			if not g.pending.is_empty():
				g.resolve_choice(rng.randi_range(0, g.pending.options.size()-1))
			else:
				var actions := g.get_actions()
				assert(not actions.is_empty(),villain)
				g.perform(Bot.choose(g,actions,rng))
		assert(g.game_over,villain)
		i += 1
