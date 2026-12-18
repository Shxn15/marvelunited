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
	# Let the villain card animation finish before the table goes away.
	await create_timer(2.0).timeout
	main.queue_free()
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
	var played := GameController.new()
	played.setup(db, 77)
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
