extends SceneTree
## Rule-side helpers of the WIP improvements (scripts/core): read-only outlooks and
## bookkeeping must never change the game. Runs without a scene.
## godot --headless --path . --script res://tests/wip_rules_test.gd

const Fixture := preload("res://tests/base_match.gd")


func _initialize() -> void:
	_check_discard_outlook()
	_check_knock_out_texts()
	_check_play_preview()
	_check_target_hints()
	_check_danger()
	_check_unused()
	print("WIP_RULES_OK")
	quit()


func _game(villain := "ultron", heroes: Array = ["iron_man", "black_widow"], seed_value := 16) -> GameController:
	var db := ContentDB.new()
	db.load_all()
	db.scenario["location_pool"] = Fixture.LOCATIONS.duplicate()
	db.scenario.villain = villain
	db.scenario.heroes = heroes.duplicate()
	var g := GameController.new()
	g.setup(db, seed_value)
	while not g.pending.is_empty():
		g.resolve_choice(0)
	assert(g.phase == GameController.Phase.HERO_PLAY)
	return g


func _check_discard_outlook() -> void:
	var g := _game()
	assert(HeroDamage.discard_outlook(g).is_empty())
	var first: HeroState = g.heroes[0]
	var second: HeroState = g.heroes[1]
	second.location = first.location
	# Ultron's plain BAM! effect: every hero here takes 2 damage, in turn order.
	while first.hand.size() < 3:
		first.hand.append(first.deck.draw())
	while second.hand.size() > 2:
		second.deck.put_bottom(second.hand.pop_back())
	var first_cards := first.hand.size()
	g.queue_effects([{"op":"damage_heroes", "where":"here", "amount":2}], {"location": first.location})
	g.process()
	var outlook := HeroDamage.discard_outlook(g)
	assert(outlook.hero == first and outlook.step == 1 and outlook.steps == 2)
	assert(outlook.later == [second] and not outlook.knock_out)
	assert(g.pending.step == 1 and g.pending.steps == 2)
	g.resolve_choice(0)
	outlook = HeroDamage.discard_outlook(g)
	assert(outlook.hero == first and outlook.step == 2 and outlook.later == [second])
	g.resolve_choice(0)
	# Two cards, two discards: the second hero ends knocked out.
	outlook = HeroDamage.discard_outlook(g)
	assert(outlook.hero == second and outlook.step == 1 and outlook.steps == 2)
	assert(outlook.later.is_empty() and outlook.knock_out)
	assert(first.hand.size() == first_cards - 2 and not first.ko)


func _check_knock_out_texts() -> void:
	var db := ContentDB.new()
	db.load_all()
	assert(VillainState.from_dict(db.villains.ultron, 2).ko_text == VillainState.DEFAULT_KO_TEXT)
	for id in db.villains:
		var villain := VillainState.from_dict(db.villains[id], 2)
		assert(not villain.ko_text.is_empty() and not "ß" in villain.ko_text, id)
		# Every villain whose K.O. rule replaces the BAM! says so in its data.
		var script_path := VillainBehaviour.FOLDER + str(id) + ".gd"
		if ResourceLoader.exists(script_path) and "func on_knock_out" in FileAccess.get_file_as_string(script_path):
			assert(villain.ko_text != VillainState.DEFAULT_KO_TEXT, id)


func _action_keys(actions: Array) -> Array:
	var keys := []
	for action in actions:
		if action.kind != "play":
			keys.append("%s/%s/%s/%s" % [action.kind, action.get("to", ""), action.get("cost", ""), action.get("symbol", "")])
	keys.sort()
	return keys


func _check_play_preview() -> void:
	var g := _game()
	var hero := g.active_hero()
	var turn := g.turn
	var log_size := g.log_lines.size()
	var compared := 0
	for index in hero.hand.size():
		var card: HeroCard = hero.hand[index]
		var preview := PlayPreview.preview(g, index)
		assert(preview.card == card and preview.own == card.symbols and preview.shared.is_empty())
		var total := 0
		for sym in preview.pool:
			total += int(preview.pool[sym])
		assert(total == card.symbols.size() and not preview.facedown)
		# Nothing changed: same turn object, phase, log and journal.
		assert(is_same(g.turn, turn) and g.phase == GameController.Phase.HERO_PLAY)
		assert(g.log_lines.size() == log_size and g.journal.is_empty())
		# The preview names exactly what playing the card allows (cards without effects on play).
		if card.special_effects.is_empty():
			var twin := _game()
			twin.perform({"kind": "play", "index": index})
			assert(_action_keys(preview.actions) == _action_keys(twin.get_actions()), card.name)
			compared += 1
	assert(compared >= 2, "Seed 16 holds several plain cards to compare.")
	assert(PlayPreview.preview(g, 99).is_empty())
	# The next hero sees the shared symbols of the last hero card.
	var first: HeroCard = hero.hand[0]
	g.perform({"kind": "play", "index": 0})
	assert(PlayPreview.preview(g, 0).is_empty(), "No preview outside the card choice.")
	g.perform({"kind": "end_turn", "use_location": false})
	while not g.pending.is_empty():
		g.resolve_choice(0)
	assert(g.phase == GameController.Phase.HERO_PLAY and g.active_hero() != hero)
	var shared := PlayPreview.preview(g, 0)
	assert(shared.shared == GameController.story_symbols(g.storyline.back()) and shared.shared == first.symbols)
	# A card played face down gives only the shared symbols.
	var next := g.active_hero()
	g.villain.hero_crisis_play = "face_down"
	g.crisis_tokens[next] = 1
	var hidden := PlayPreview.preview(g, 0)
	assert(hidden.facedown and hidden.own.is_empty() and hidden.shared == first.symbols)
	g.crisis_tokens.erase(next)
	g.villain.hero_crisis_play = ""
	assert(PlayPreview.usable_symbols([{"kind": "move", "to": 1, "cost": 1}]) == [Sym.MOVE, Sym.WILD])
	assert(PlayPreview.usable_symbols([{"kind": "special"}]) == ["special"])


## A game in the first hero's actions with exactly the given pool and no markers.
func _actions_with(pool: Dictionary) -> GameController:
	var g := _game()
	g.perform({"kind": "play", "index": 0})
	while not g.pending.is_empty():
		g.resolve_choice(0)
	var hero := g.active_hero()
	for sym in hero.tokens:
		hero.tokens[sym] = 0
	for sym in [Sym.MOVE, Sym.ATTACK, Sym.HEROIC, Sym.WILD]:
		g.turn.pool[sym] = int(pool.get(sym, 0))
	for loc in g.locations:
		loc.tokens.clear()
		loc.threat = null
	g.villain.location = (hero.location + 3) % g.locations.size()
	return g


func _check_target_hints() -> void:
	var g := _actions_with({Sym.MOVE: 1, Sym.ATTACK: 1})
	var hero := g.active_hero()
	var home := hero.location
	var next: int = g.neighbors(home)[1]
	var far: int = (home + 2) % g.locations.size()
	g.locations[next].tokens = [Sym.THUG]
	g.locations[far].tokens = [Sym.THUG]
	var turn := g.turn
	var tokens := hero.tokens
	var hints := TargetHints.reachable(g)
	# One move reaches the neighbour's thug; two moves would be needed for the other.
	assert(hints.keys() == [next] and hints[next].cost == 1 and hints[next].targets == ["thug"])
	assert(hero.location == home and is_same(g.turn, turn) and is_same(hero.tokens, tokens))
	assert(g.turn.pool[Sym.MOVE] == 1 and g.turn.spent.is_empty())
	var lines := TargetHints.describe(g, hints, Sym.ATTACK)
	assert(lines.size() == 1 and lines[0].begins_with(g.locations[next].name) and "1 Bewegung" in lines[0])
	assert(TargetHints.describe(g, hints, Sym.HEROIC).is_empty())
	# A wild pays either the second move or the attack, never both.
	g.turn.pool[Sym.WILD] = 1
	hints = TargetHints.reachable(g)
	assert(hints.has(next) and hints.has(far) and hints[far].cost == 2)
	g.turn.pool[Sym.ATTACK] = 0
	hints = TargetHints.reachable(g)
	assert(hints.has(next) and not hints.has(far))
	# A civilian is a target for the heroic action; the current location counts too.
	g.turn.pool[Sym.WILD] = 0
	g.turn.pool[Sym.HEROIC] = 1
	g.locations[home].tokens = [Sym.CIVILIAN]
	hints = TargetHints.reachable(g)
	assert(hints.has(home) and hints[home].cost == 0 and hints[home].targets == ["civilian"])
	assert(not hints.has(next), "The neighbour's thug needs an attack.")
	# Without attacks, heroic actions or wilds there is nothing to point at.
	g.turn.pool[Sym.HEROIC] = 0
	assert(TargetHints.reachable(g).is_empty())


func _threat(trigger: String, effects: Array, passives: Array = []) -> ThreatCard:
	return ThreatCard.from_dict({"id": "test_" + trigger, "name": "Testgefahr", "trigger": trigger,
		"effects": effects, "passives": passives})


func _check_danger() -> void:
	var g := _game()
	var first: HeroState = g.heroes[0]
	var second: HeroState = g.heroes[1]
	for loc in g.locations:
		loc.threat = null
	var log_size := g.log_lines.size()
	# Ultron's BAM! hits every hero at Ultron's location for 1.
	first.location = g.villain.location
	second.location = (g.villain.location + 3) % g.locations.size()
	var risks := DangerForecast.at_risk(g)
	assert(risks.keys() == [first] and risks[first].size() == 1)
	assert(risks[first][0].source == "bam" and risks[first][0].amount == 1 and g.villain.name in risks[first][0].reason)
	# A threat striking on BAM! and a location hurting at the end of a turn.
	g.locations[second.location].threat = _threat("bam", [{"op": "damage_heroes", "where": "here", "amount": 2}], ["end_damage"])
	risks = DangerForecast.at_risk(g)
	var sources: Array = risks[second].map(func(risk: Dictionary) -> String: return risk.source)
	assert(sources == ["threat", "location"] and risks[second][0].amount == 2)
	assert(DangerForecast.totals(risks)[second] == 3 and DangerForecast.totals(risks)[first] == 1)
	# Extra damage at the location adds one; a hero starting there is struck too.
	g.locations[first.location].threat = _threat("hero_starts", [{"op": "hit_active"}], ["extra_damage"])
	risks = DangerForecast.at_risk(g)
	assert(DangerForecast.totals(risks)[first] == 4, "BAM! 1+1 and the threat 1+1.")
	# Effects that let the player choose a location are not guessed.
	g.locations[second.location].threat = _threat("bam", [{"op": "damage_heroes", "where": "choose_any"}])
	assert(not DangerForecast.at_risk(g).has(second))
	# Protected and knocked-out heroes are safe; nothing was resolved or logged.
	first.invulnerable = true
	assert(not DangerForecast.at_risk(g).has(first))
	first.invulnerable = false
	first.ko = true
	assert(not DangerForecast.at_risk(g).has(first))
	first.ko = false
	assert(g.log_lines.size() == log_size and first.hand.size() > 0 and g.pending.is_empty())


func _check_unused() -> void:
	var g := _actions_with({Sym.MOVE: 1, Sym.ATTACK: 1})
	g.turn.special_used = true
	var hero := g.active_hero()
	# The attack has no target anywhere it could be used now: only the move counts.
	assert(TargetHints.unused(g) == {Sym.MOVE: 1})
	g.locations[hero.location].tokens = [Sym.THUG]
	assert(TargetHints.unused(g) == {Sym.MOVE: 1, Sym.ATTACK: 1})
	g.turn.pool[Sym.WILD] = 2
	assert(TargetHints.unused(g)[Sym.WILD] == 2)
	for sym in [Sym.MOVE, Sym.ATTACK, Sym.WILD]:
		g.turn.pool[sym] = 0
	assert(TargetHints.unused(g).is_empty())
	g.perform({"kind": "end_turn", "use_location": false})
	assert(TargetHints.unused(g).is_empty(), "Nothing to warn about outside the actions.")
