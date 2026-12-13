extends SceneTree

func _init() -> void:
	var db := ContentDB.new()
	db.load_all()
	db.scenario["heroes"] = ["captain_america", "hulk"]
	db.scenario["villain"] = "ultron"
	db.scenario["training"] = true
	var g := GameController.new()
	g.setup(db, 42)
	assert(g.training_mode() and g.storyline.is_empty())
	assert(g.phase == GameController.Phase.HERO_PLAY and not g.is_busy())
	var original := g.villain.deck.size()
	g.training_command({"kind":"move_hero", "hero":0, "location":1})
	g.training_command({"kind":"clear_threat", "location":1})
	g.training_command({"kind":"wild", "hero":0})
	g.training_command({"kind":"card", "hero":0, "card":0})
	assert(g.active_hero().location == 1 and g.active_hero().tokens[Sym.WILD] == 1)
	assert(g.phase == GameController.Phase.HERO_ACTIONS)
	assert(not g.locations[1].has_active_threat())
	assert(g.storyline.size() == 1)
	g.villain_interval = 1
	g.perform({"kind":"end_turn", "use_location":false})
	assert(g.villain.deck.size() == original)
	# Replay all commands and real actions against the same seed.
	var restored := GameController.new()
	restored.setup(db, 42)
	restored.villain_interval = 1
	for entry in g.journal:
		if entry.has("training"):
			restored.training_command(entry.training)
		elif entry.has("action"):
			restored.perform(entry.action)
		elif entry.has("choice"):
			restored.resolve_choice(int(entry.choice))
	assert(restored.log_lines == g.log_lines)
	assert(restored.rng.state == g.rng.state)
	assert(restored.active_hero().id == g.active_hero().id)
	assert(restored.storyline.size() == g.storyline.size())
	for i in g.heroes.size():
		assert(restored.heroes[i].location == g.heroes[i].location)
		assert(restored.heroes[i].deck.size() == g.heroes[i].deck.size())
		assert(restored.heroes[i].hand.size() == g.heroes[i].hand.size())
		assert(restored.heroes[i].tokens == g.heroes[i].tokens)
	g.abandon()
	restored.abandon()
	print("RELEASE_TEST_OK")
	quit()
