extends SceneTree
## Autosave (written at hero turns, newest save wins, removed at the end), the rule
## book (chapters, terms, villains, search) and the replay viewer (a recorded match
## plays again step by step to the same log, players are locked out) and the
## glossary that explains game terms in card, threat and location texts.

const Rules := preload("res://scripts/view/rules/rules_screen.gd")
const Watch := preload("res://scripts/view/replay/replay_bar.gd")
const Bot := preload("res://tests/bot.gd")
const Glossary := preload("res://scripts/view/glossary.gd")
const SAVE := "user://match_tools_test.save"
const AUTOSAVE := "user://match_tools_test_auto.save"


func _frames(n := 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1600, 900)
	WipSettings.use_defaults()
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.save_path = SAVE
	session.autosave_path = AUTOSAVE
	for p in [SAVE, AUTOSAVE]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var db := ContentDB.new()
	db.load_all()
	# --- Glossary: terms found by name or by an extra spelling, in text order, limited.
	var hits: Array = Glossary.found("Lege einen Krisenmarker. Ein Joker-Marker bleibt. Ein Scherge zieht.")
	assert(hits.map(func(t: Dictionary) -> String: return t.term) == ["Krise", "Aktionsmarker", "Scherge"], str(hits))
	assert(Glossary.found("Krise, Joker-Marker, Scherge, Zivilist", 2).size() == 2)
	assert(Glossary.found("Krise und Zivilist", 3, ["Krise"]).size() == 1)
	assert(Glossary.lines("Nichts davon.").is_empty())
	for sym in ["move", "attack", "heroic", "wild"]:
		assert(not Glossary.explain(Sym.label(sym)).is_empty(), sym)
	# --- Autosave in a real match: written at the start of a hero turn.
	assert(not session.has_save())
	preload("res://tests/base_match.gd").prepare(root)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.setup_seed = 16
	root.add_child(main)
	await _frames(4)
	var game: GameController = main.game
	for i in 400:
		if not game.is_busy() and game.phase == GameController.Phase.HERO_PLAY:
			break
		if game.waiting:
			game.resume_presentation()
		main.hud.banner.finish()
		await process_frame
	main._autosave()
	assert(FileAccess.file_exists(AUTOSAVE) and session.has_save())
	var data := session.load_save()
	assert(data.seed == game.initial_seed and data.journal.size() == game.journal.size())
	assert(data.version == 2 and not (data.state as Dictionary).is_empty())
	var hands: Array = game.heroes.map(func(h: HeroState) -> Array: return h.hand.map(func(c: HeroCard) -> String: return c.id))
	# Let the villain card animation finish before the table goes away.
	await create_timer(2.0).timeout
	main.queue_free()
	await _frames()
	# --- A save whose journal plays differently today (here: a changed log) goes on
	# from the saved state instead of being discarded.
	var older := FileAccess.open(AUTOSAVE, FileAccess.WRITE)
	var first: String = data.log[0]
	var changed: Array = (data.log as Array).duplicate()
	changed[0] = "Ein Protokolltext aus einer älteren Version"
	data.log = changed
	older.store_var(data, false)
	older.close()
	session.resume_requested = true
	preload("res://tests/base_match.gd").prepare(root)
	var resumed: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(resumed)
	await _frames(4)
	var again: GameController = resumed.game
	assert(session.resume_error.is_empty(), session.resume_error)
	assert(again.journal_stale and again.log_lines[0] == first and again.log_lines.back().contains("älteren Version"))
	assert(again.heroes.map(func(h: HeroState) -> Array: return h.hand.map(func(c: HeroCard) -> String: return c.id)) == hands)
	assert(not again.get_actions().is_empty())
	assert(MatchHistory.row(again, false).replay.is_empty(), "a stale journal is no replay")
	await create_timer(1.0).timeout
	resumed.queue_free()
	await _frames()
	# --- The end of a training match leaves the save of a normal match alone.
	session.restart_training = true
	preload("res://tests/base_match.gd").prepare(root)
	var training: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(training)
	await _frames(4)
	assert(training.game.training_mode())
	training.game.game_ended.emit(true, "Ultron wurde besiegt!")
	assert(FileAccess.file_exists(AUTOSAVE) and session.has_save())
	await create_timer(1.0).timeout
	training.queue_free()
	await _frames()
	session.clear_autosave()
	assert(not FileAccess.file_exists(AUTOSAVE) and not session.has_save())
	# --- Rule book.
	var rules: Control = Rules.open(root, db)
	assert(rules.all_entries(0).size() >= 10 and rules.all_entries(1).size() >= 15)
	assert(rules.all_entries(2).size() == db.villains.keys().filter(func(id: String) -> bool: return not id.begins_with("synthetic_")).size())
	rules.search.text = "überlauf"
	rules.search.text_changed.emit(rules.search.text)
	assert(not rules.entries.is_empty() and rules.entries.all(func(e: Dictionary) -> bool: return (str(e.title) + str(e.text)).to_lower().contains("überlauf")))
	rules.open_tab(1)
	assert(rules._title.text == str(rules.entries[0].title).to_upper())
	rules.queue_free()
	await _frames()
	# --- A finished match carries its replay.
	db.scenario.villain = "ultron"
	db.scenario["heroes"] = ["iron_man", "black_widow"]
	# Keep the initial Ultron hand and location setup stable as sets are added.
	db.scenario["location_pool"] = preload("res://tests/base_match.gd").LOCATIONS.duplicate()
	var played := GameController.new()
	played.setup(db, 16)
	# --- Only offered actions are played and journaled.
	assert(played.phase == GameController.Phase.HERO_PLAY and played.journal.is_empty())
	for illegal: Dictionary in [{"kind": "play", "index": 99}, {"kind": "attack_villain"}, {"kind": "move", "to": 3}, {"kind": "cheat"}]:
		played.perform(illegal)
	assert(played.journal.is_empty() and played.phase == GameController.Phase.HERO_PLAY)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 3000:
		if played.game_over:
			break
		if not played.pending.is_empty():
			played.resolve_choice(rng.randi_range(0, played.pending.options.size() - 1))
		else:
			played.perform(Bot.choose(played, played.get_actions(), rng))
	assert(played.game_over)
	var row := MatchHistory.row(played, played.won)
	assert(row.replay.seed == played.initial_seed and row.replay.journal == played.journal)
	assert(MatchHistory.replay_matches(db, row.replay) and db.scenario.villain == "ultron")
	var outdated: Dictionary = row.replay.duplicate(true)
	outdated.log_md5 = "0"
	assert(not MatchHistory.replay_matches(db, outdated))
	var many: Array = []
	for i in MatchHistory.REPLAYS + 3:
		many.append({"id": str(i), "replay": {"journal": []}})
	MatchHistory.trim_replays(many)
	assert(many.size() == MatchHistory.REPLAYS + 3 and not many[2].has("replay") and many[3].has("replay") and many.back().has("replay"))
	assert(MatchStats.normalize([row])[0].replay.journal.size() == played.journal.size())
	var cut := Watch.start_point({"seed": 77, "scenario": row.replay.scenario, "journal": row.replay.journal, "position": 5})
	assert(cut.journal.size() == 5)
	# --- Watching it: the table rebuilds and replays to the same log.
	session.watch = {"seed": row.replay.seed, "scenario": row.replay.scenario, "journal": row.replay.journal, "position": 0}
	var viewer: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(viewer)
	await _frames(4)
	var watched: GameController = viewer.game
	var bar: Control = viewer.hud.get_node("ReplayBar")
	assert(viewer.watching and watched.spectator and bar.journal.size() == played.journal.size())
	var before := watched.journal.size()
	watched.perform({"kind": "end_turn", "use_location": false})
	assert(watched.journal.size() == before, "Zuschauer dürfen nicht spielen")
	watched.paced = false
	for i in 20000:
		if bar.step_index >= bar.journal.size() and watched.pending.is_empty():
			break
		if watched.waiting:
			watched.resume_presentation()
		elif bar.can_step():
			bar.step()
		else:
			await process_frame
	if watched.log_lines != played.log_lines:
		for k in mini(watched.log_lines.size(), played.log_lines.size()):
			if watched.log_lines[k] != played.log_lines[k]:
				print("DIFF at ", k, "\n  replay: ", watched.log_lines.slice(k - 3, k + 3), "\n  played: ", played.log_lines.slice(k - 3, k + 3))
				break
		print("sizes ", watched.log_lines.size(), " ", played.log_lines.size(), " step ", bar.step_index, "/", bar.journal.size(), " pending ", watched.pending.get("prompt", ""))
		quit(1)
		return
	assert(watched.game_over)
	assert(not viewer.hud._overlay.visible)
	session.watch = {}
	viewer.queue_free()
	played.abandon()
	# Let textures requested by the two tables finish loading before the exit.
	await create_timer(1.5).timeout
	print("MATCH_TOOLS_OK")
	quit()


func _initialize() -> void:
	_run.call_deferred()
