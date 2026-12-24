extends SceneTree
## Dev Tools, rules side: every window and every event of Rehearsal comes at once with every
## villain, whatever is answered, and afterwards the match is exactly the same again: state,
## journal, log, random numbers and what can be taken back.

const Bot := preload("res://tests/bot.gd")


func _init() -> void:
	WipSettings.use_defaults()
	var db := ContentDB.new()
	db.load_all()
	var original: Dictionary = db.scenario.duplicate(true)
	var villains: Array = db.villains.keys().filter(func(id: String) -> bool: return not db.villains[id].get("campaign_only", false))
	villains.sort()
	var heroes: Array = db.heroes.keys()
	heroes.sort()
	var shown := {}
	for i in villains.size():
		db.scenario = original.duplicate(true)
		db.scenario.villain = villains[i]
		db.scenario.heroes = [heroes[(i * 3) % heroes.size()], heroes[(i * 3 + 7) % heroes.size()]]
		db.scenario.training = true
		_check_table(db, 70 + i, i % 3, shown)
	db.scenario = original.duplicate(true)
	db.scenario.heroes = ["hawkeye", "spider_ham", "okoye"]
	db.scenario.training = true
	db.scenario.solo = true
	_check_table(db, 9, 1, shown)
	for kind: String in Rehearsal.CHOICES + Rehearsal.EVENTS:
		assert(int(shown.get(kind, 0)) > villains.size() / 2, "%s was shown on %d tables only" % [kind, shown.get(kind, 0)])
	_check_refusals(db, original)
	print("%d tables, %s" % [villains.size() + 1, shown])
	print("REHEARSAL_OK")
	quit(0)


## A match some turns old, then every kind twice: abandoned at once, and played to its end.
func _check_table(db: ContentDB, seed_value: int, rounds: int, shown: Dictionary) -> void:
	var g := GameController.new()
	g.setup(db, seed_value)
	g.undo_enabled = true
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_advance(g, rng, 14 * rounds)
	if g.is_busy():
		g.abandon()
		return
	var before := _fingerprint(g)
	var undo := g.undo_stack.duplicate()
	var ended := []
	g.game_ended.connect(func(_won: bool, _reason: String) -> void: ended.append(true))
	for kind: String in Rehearsal.CHOICES + Rehearsal.EVENTS:
		if not Rehearsal.blocked(g, kind).is_empty():
			assert(Rehearsal.start(g, kind) == null)
			continue
		for pass_index in 2:
			var test := Rehearsal.start(g, kind)
			assert(test != null and not g.is_busy(), "%s did not start against %s" % [kind, g.villain.id])
			assert(g.undo_stack.is_empty())
			test.run(g)
			_check_shown(g, kind)
			shown[kind] = int(shown.get(kind, 0)) + (1 if pass_index == 0 else 0)
			if pass_index == 1:
				var guard := 0
				while not g.pending.is_empty() and guard < 40:
					guard += 1
					g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
			test.finish(g)
			assert(not g.is_busy() and g._queue.is_empty())
			assert(g.undo_stack.size() == undo.size() and range(undo.size()).all(func(i: int) -> bool: return is_same(g.undo_stack[i], undo[i])))
		assert(_fingerprint(g) == before, "%s changed the match against %s" % [kind, g.villain.id])
	# Rehearsed ends are not real ones.
	ended.clear()
	for kind: String in ["final_blow", "win", "loss"]:
		var test := Rehearsal.start(g, kind)
		if test != null:
			test.run(g)
			assert(g.game_over and g.won == (kind != "loss") and ended.is_empty())
			test.finish(g)
	# The match itself goes on as if nothing had been.
	_advance(g, rng, 6)
	g.abandon()


func _advance(g: GameController, rng: RandomNumberGenerator, moves: int) -> void:
	for i in moves:
		if g.game_over:
			return
		if not g.pending.is_empty():
			g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))
			continue
		var actions := g.get_actions()
		if actions.is_empty():
			return
		g.perform(actions[rng.randi_range(0, actions.size() - 1)])
	while not g.pending.is_empty() and not g.game_over:
		g.resolve_choice(rng.randi_range(0, g.pending.options.size() - 1))


## What the player is asked, or what has happened, right after run().
func _check_shown(g: GameController, kind: String) -> void:
	var asked := str(g.pending.get("kind", ""))
	var hero := g.active_hero()
	match kind:
		"location", "threat":
			assert(asked == "location" and g.pending.options.size() > 1, kind)
		"hero":
			assert(asked == "hero" and not g.pending.has("crisis"))
		"crisis":
			assert(asked == "hero" and g.pending.has("crisis"))
		"question", "enemy", "prevent":
			assert(asked == "option" and g.pending.options.size() > 1, kind + " against " + g.villain.id)
			assert(g.pending.has("prevent_spawn") == (kind == "prevent"))
		"token":
			assert(asked == "token")
		"swap":
			assert(not asked.is_empty())
		"end_turn":
			assert(g.phase == GameController.Phase.HERO_ACTIONS and hero.tokens[Sym.WILD] > 0)
		"hero_banner":
			assert(g.phase in [GameController.Phase.HERO_PLAY, GameController.Phase.HERO_ACTIONS] or not asked.is_empty() or g.game_over)
		"villain_banner", "overflow", "bam":
			assert(g.phase in [GameController.Phase.VILLAIN, GameController.Phase.GAME_OVER])


func _check_refusals(db: ContentDB, original: Dictionary) -> void:
	db.scenario = original.duplicate(true)
	db.scenario.heroes = ["captain_america", "hulk"]
	var normal := GameController.new()
	normal.setup(db, 5)
	assert(Rehearsal.start(normal, "hero") == null, "only the training room has rehearsals")
	normal.abandon()
	db.scenario.training = true
	var g := GameController.new()
	g.setup(db, 5)
	assert(Rehearsal.start(g, "nonsense") == null)
	for h: HeroState in g.heroes.slice(1):
		h.ko = true
	assert(not Rehearsal.blocked(g, "hero").is_empty() and Rehearsal.start(g, "hero") == null)
	g.ask("Frage", [{"label": "A", "value": 1}, {"label": "B", "value": 2}], func(_v: int) -> void: pass)
	assert(Rehearsal.start(g, "question") == null, "a waiting question is not replaced")
	g.abandon()


func _fingerprint(g: GameController) -> String:
	var data := StateCodec.encode(g)
	assert(not data.is_empty())
	return str(hash(data)) + "/" + str(g.rng.state) + "/" + str(g.journal.size()) + "/" + str(g.log_lines.size())
