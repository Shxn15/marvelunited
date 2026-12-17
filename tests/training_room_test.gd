extends SceneTree
## Training room commands: swaps, free hands, locations, master plan, villain change
## and the journal replay that undo and saved setups rely on.

const TrainingTable := preload("res://scripts/core/training_table.gd")


func _game(villain := "ultron", scenario: Dictionary = {}) -> GameController:
	var db := ContentDB.new()
	db.load_all()
	if scenario.is_empty():
		db.scenario["heroes"] = ["captain_america", "hulk"]
		db.scenario["villain"] = villain
		db.scenario["training"] = true
	else:
		db.scenario = scenario.duplicate(true)
	var g := GameController.new()
	g.setup(db, 42)
	return g


func _replay(g: GameController) -> GameController:
	var copy := _game("", g.scenario)
	for entry in g.journal:
		if entry.has("training"):
			copy.training_command(entry.training)
		elif entry.has("action"):
			copy.perform(entry.action)
		elif entry.has("choice"):
			copy.resolve_choice(int(entry.choice))
	return copy


func _init() -> void:
	var g := _game()
	assert(not g.is_busy())
	# Hero change keeps position, markers and hand size.
	var old_hero: HeroState = g.heroes[1]
	old_hero.tokens[Sym.WILD] = 2
	var size: int = old_hero.hand.size()
	g.training_command({"kind": "swap_hero", "hero": 1, "id": "black_widow"})
	assert(g.heroes[1].id == "black_widow" and g.heroes[1].hand.size() == size)
	assert(g.heroes[1].location == old_hero.location and g.heroes[1].tokens[Sym.WILD] == 2)
	assert(g.training_rebuild)
	assert(g.heroes[1].hand.all(func(c: HeroCard) -> bool: return c.owner_id == "black_widow"))
	# A hero already in the team cannot be added twice.
	g.training_command({"kind": "swap_hero", "hero": 1, "id": "captain_america"})
	assert(g.heroes[1].id == "black_widow")

	# Free hand: five copies of the same card.
	var catalog := TrainingTable.card_catalog(g, "captain_america")
	assert(catalog.size() > 1)
	var pick := str(catalog[1].id)
	var total: int = g.heroes[0].hand.size() + g.heroes[0].deck.size()
	g.training_command({"kind": "set_hand", "hero": 0, "cards": [pick, pick, pick, pick, pick]})
	assert(g.heroes[0].hand.size() == 5)
	assert(g.heroes[0].hand.all(func(c: HeroCard) -> bool: return c.id == pick))
	assert(g.heroes[0].hand[0] != g.heroes[0].hand[1])
	assert(g.heroes[0].hand.size() + g.heroes[0].deck.size() >= total)
	g.training_command({"kind": "set_hand", "hero": 0, "cards": [pick]})
	assert(g.heroes[0].hand.size() == 1)

	# Location change keeps markers within the new slot count and the threat.
	var used: Array = g.locations.map(func(l: LocationState) -> String: return l.id)
	var spare := ""
	for id in g.db.locations:
		if not used.has(id) and not g.db.locations[id].has("expansion"):
			spare = id
			break
	var threat: ThreatCard = g.locations[2].threat
	g.training_command({"kind": "set_location", "location": 2, "id": spare})
	assert(g.locations[2].id == spare and g.locations[2].index == 2 and g.locations[2].threat == threat)
	assert(g.locations[2].tokens.size() <= g.locations[2].slots)
	g.training_command({"kind": "set_location", "location": 3, "id": spare})
	assert(g.locations[3].id != spare)

	# Markers, K.O., draw, missions and plot.
	g.training_command({"kind": "token", "hero": 0, "symbol": Sym.ATTACK, "delta": 1})
	g.training_command({"kind": "token", "hero": 0, "symbol": Sym.ATTACK, "delta": 1})
	g.training_command({"kind": "token", "hero": 0, "symbol": Sym.MOVE, "delta": -1})
	assert(g.heroes[0].tokens[Sym.ATTACK] == 2 and g.heroes[0].tokens[Sym.MOVE] == 0)
	g.training_command({"kind": "draw", "hero": 0})
	assert(g.heroes[0].hand.size() == 2)
	var mission: Dictionary = g.missions[0]
	for i in int(mission.slots):
		g.training_command({"kind": "mission", "mission": 0, "delta": 1})
	assert(mission.complete and g.missions_completed == 1)
	g.training_command({"kind": "mission", "mission": 0, "delta": -1})
	assert(not mission.complete and g.missions_completed == 0)
	var hp: int = g.villain.health
	g.training_command({"kind": "health_up"})
	assert(g.villain.health == hp + 1 and g.villain.max_health >= g.villain.health)

	# Chosen master plan comes next and the villain turn can be triggered.
	var plans: Array = g.db.villains[g.villain.id].master_plan
	var plan_id := str(plans[plans.size() - 1].id)
	g.training_command({"kind": "next_plan", "id": plan_id})
	assert(g.villain.deck.cards[0].id == plan_id)
	var deck: int = g.villain.deck.size()
	g.training_command({"kind": "villain_turn"})
	var guard := 0
	while not g.pending.is_empty() and guard < 20:
		g.resolve_choice(0)
		guard += 1
	assert(g.villain.deck.size() == deck - 1)
	assert(g.storyline.any(func(e: Dictionary) -> bool: return e.type == "villain" and e.card.id == plan_id))
	assert(g.phase == GameController.Phase.HERO_PLAY or g.game_over)

	# The journal replays to the same table (undo and saved setups).
	var copy := _replay(g)
	assert(copy.log_lines == g.log_lines)
	for i in g.heroes.size():
		assert(copy.heroes[i].id == g.heroes[i].id)
		assert(copy.heroes[i].hand.map(func(c: HeroCard) -> String: return c.id) == g.heroes[i].hand.map(func(c: HeroCard) -> String: return c.id))
	for i in g.locations.size():
		assert(copy.locations[i].id == g.locations[i].id and copy.locations[i].tokens == g.locations[i].tokens)
	copy.abandon()

	# Loop: the same hero takes every turn; villain turns can run as in a match.
	g.training_command({"kind": "hero", "hero": 1})
	g.training_command({"kind": "loop", "hero": 1, "on": true})
	assert(g.training_loop_hero == 1)
	g.perform({"kind": "play", "index": 0})
	while not g.pending.is_empty():
		g.resolve_choice(0)
	g.perform({"kind": "end_turn", "use_location": false})
	while not g.pending.is_empty():
		g.resolve_choice(0)
	assert(g.current_hero == 1)
	g.training_command({"kind": "loop", "hero": 1, "on": false})
	assert(g.training_loop_hero == -1)
	var plans_left: int = g.villain.deck.size()
	g.training_command({"kind": "villain_turns", "on": true})
	g.villain_interval = 1
	g.perform({"kind": "play", "index": 0})
	while not g.pending.is_empty():
		g.resolve_choice(0)
	g.perform({"kind": "end_turn", "use_location": false})
	var guard2 := 0
	while not g.pending.is_empty() and guard2 < 30:
		g.resolve_choice(0)
		guard2 += 1
	assert(g.villain.deck.size() == plans_left - 1 or g.game_over)
	g.training_command({"kind": "villain_turns", "on": false})
	g.villain_interval = 3

	# Villain change: same table, new villain, threats only where threats lay.
	var h := _game()
	h.training_command({"kind": "clear_threat", "location": 0})
	h.training_command({"kind": "move_hero", "hero": 1, "location": 4})
	h.training_command({"kind": "add_thug", "location": 5})
	h.training_command({"kind": "set_hand", "hero": 0, "cards": [pick, pick]})
	var table := TrainingTable.snapshot(h)
	var next := _game("", TrainingTable.scenario_for_villain(h, "red_skull", table))
	next.training_command({"kind": "restore_table", "table": table})
	assert(next.villain.id == "red_skull")
	for i in h.locations.size():
		assert(next.locations[i].id == h.locations[i].id)
		assert(next.locations[i].tokens == h.locations[i].tokens.slice(0, next.locations[i].slots))
	assert(not next.locations[0].has_active_threat())
	assert(next.locations.slice(1).all(func(l: LocationState) -> bool: return l.has_active_threat()))
	assert(next.heroes[1].location == 4 and next.heroes[0].hand.size() == 2)
	assert(next.phase == GameController.Phase.HERO_PLAY and not next.is_busy())
	# The new epoch replays as well.
	var again := _replay(next)
	assert(again.log_lines == next.log_lines)
	for v in ["sinister_six", "green_goblin", "mysterio", "kingpin", "hela"]:
		var other := _game("", TrainingTable.scenario_for_villain(h, v, table))
		other.training_command({"kind": "restore_table", "table": table})
		assert(other.villain.id == v and not other.is_busy())
		other.abandon()
	for game in [g, h, next, again]:
		game.abandon()
	print("TRAINING_ROOM_OK")
	quit()
