extends SceneTree
## Rule-side helpers of the WIP improvements (scripts/core): read-only outlooks and
## bookkeeping must never change the game. Runs without a scene.
## godot --headless --path . --script res://tests/wip_rules_test.gd

const Fixture := preload("res://tests/base_match.gd")


func _initialize() -> void:
	_check_discard_outlook()
	_check_knock_out_texts()
	_check_play_preview()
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
