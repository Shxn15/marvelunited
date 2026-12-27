extends Node
## Einstiegspunkt: verbindet Regel-Engine (GameController) mit Brett und HUD.
## Hot-Seat: Die Helden werden abwechselnd am selben Rechner gespielt.

@onready var board: BoardView = $Board
@onready var hud: Hud = $HUD

var game: GameController
var animate_turns := true
## A new match lays out its table in sight (TableSetup). Scripted runs (tests, screenshot
## tool) begin with the finished table unless they ask for it.
var animate_setup := WipSettings.persist
var playback: BoardPlayback
var setup_seed := 0  # 0 = zufällig, feste Werte für reproduzierbare Screenshots
var _selection: CanvasLayer
const TvController := preload("res://scripts/tv/tv_controller.gd")
var _tv: TvController
var _session: ReleaseSessionService
var _online: OnlineSession
## Journal length of the last autosave (-1: none in this match yet).
var _autosaved_at := -1
## Watching a recorded match (replay_bar.gd drives it); nothing is recorded or saved.
var watching := false
## The scene starts over as soon as an online match has shown its end.
var _leaving := false
var _aim_marks: AimMarks
const Watch := preload("res://scripts/view/replay/replay_bar.gd")


func _ready() -> void:
	if TableStyle._agency != null:
		var global_theme := Theme.new()
		global_theme.default_font = TableStyle.body_font
		get_tree().root.theme = global_theme
	_session = ReleaseSessionService.lookup(self)
	if _session == null:
		_session = ReleaseSessionService.new()
		_session.name = "ReleaseSession"
		add_child(_session)
	_tv = _session.get_node_or_null("TvController")
	if _tv == null:
		_tv = TvController.new()
		_tv.name = "TvController"
		_session.add_child(_tv)
	var second := SecondWindow.is_this() and not _session.has_node("OnlineSession")
	_online = OnlineSession.of(_session)
	if second:
		SecondWindow.settle_in(_online, get_window())
	_online.table_called.connect(_start_over)
	_online.match_closed.connect(_start_over.bind(true))
	var start_ms := Time.get_ticks_msec()
	var db := ContentDB.new()
	db.load_all()
	print("CONTENT_DB_MS ", Time.get_ticks_msec() - start_ms)
	PerformanceTrace.record("content_db", Time.get_ticks_msec() - start_ms,
		{"heroes": db.heroes.size(), "villains": db.villains.size(), "locations": db.locations.size()})
	if _online.calls() or not _session.training_replay.is_empty() or not _session.watch.is_empty():
		_start_game([], db)
		return
	if not _session.restart_ids.is_empty():
		var ids := _session.restart_ids.duplicate()
		db.scenario.villain = _session.restart_villain
		db.scenario["challenges"] = _session.restart_challenges.duplicate(true)
		_session.restart_challenges.clear()
		db.scenario["training"] = _session.restart_training
		db.scenario["solo"] = _session.restart_solo
		_session.restart_solo = false
		db.scenario["location_pool"] = _session.restart_location_pool.duplicate()
		if _session.restart_campaign.has("gauntlet"):
			db.scenario["gauntlet"] = _session.restart_campaign.gauntlet.duplicate(true)
		if _session.restart_campaign.has("phoenix"):
			db.scenario["phoenix"] = _session.restart_campaign.phoenix.duplicate(true)
		if _session.restart_campaign.has("horsemen_result"):
			db.scenario["horsemen_result"] = _session.restart_campaign.horsemen_result.duplicate(true)
		_session.restart_campaign.clear()
		_session.restart_location_pool.clear()
		_session.restart_ids.clear()
		_start_game(ids, db)
		return
	if animate_turns and setup_seed == 0:
		var music = get_node_or_null("/root/MusicManager")
		if music != null:
			music.stop_map()
		_selection = preload("res://scripts/view/hero_selection.gd").new()
		add_child(_selection)
		_selection.setup(db, _start_game.bind(db))
		_selection.tv_requested.connect(_tv.show_panel)
		_tv.view.attach(_selection, null)
		if _online.role != OnlineSession.Role.NONE:
			_selection.get_node("MainMenu").open_online()
	else:
		_start_game(db.scenario.get("heroes", []), db)


func _start_game(ids: Array, db: ContentDB) -> void:
	var start_ms := Time.get_ticks_msec()
	if _selection != null:
		_selection.queue_free()
		_selection = null
	var training_restore := not _session.training_replay.is_empty()
	watching = not _session.watch.is_empty()
	var restore := _session.resume_requested or training_restore or watching
	_session.resume_requested = false
	# With friends in the lobby everybody gets the same match; a table set up anew also its past.
	var shared := _online.take_table(db, {} if restore else db.scenario.merged({"heroes": ids}, true), setup_seed)
	var seed_value := int(shared.get("seed", setup_seed))
	if not shared.is_empty():
		db.scenario = shared.scenario.duplicate(true)
		ids = db.scenario.heroes
		restore = not shared.journal.is_empty()
	var saved: Dictionary = _session.training_replay if training_restore else Watch.start_point(_session.watch) if watching \
		else {} if not restore else shared if not shared.is_empty() else _session.load_save()
	_session.training_replay = {}
	if not training_restore:
		_session.training_epochs.clear()
		_session.training_panel = {}
	if restore and saved.is_empty():
		_session.resume_error = "Der Spielstand ist ungültig oder nicht lesbar."
		get_tree().reload_current_scene.call_deferred()
		return
	if restore:
		db.scenario = saved.scenario.duplicate(true)
		# Pre-expansion saves used an empty pool to mean the original eight.
		if db.scenario.get("location_pool", []).is_empty():
			db.scenario["location_pool"] = db.locations.keys().filter(func(id): return not db.locations[id].has("expansion"))
	else:
		db.scenario["heroes"] = ids.duplicate()
	game = GameController.new()
	playback = BoardPlayback.new()
	add_child(playback)
	playback.game = game
	playback.board = board
	playback.hud = hud
	game.paced = animate_turns and not restore
	game.presentation.connect(playback.enqueue)
	if restore:
		game.setup(db, int(saved.seed))
		# In an online match the others take back what they did in this turn, here too.
		var open_turn: int = TurnUndo.open_turn(saved.journal) if not shared.is_empty() else saved.journal.size()
		for i: int in saved.journal.size():
			var entry: Dictionary = saved.journal[i]
			game.undo_enabled = i >= open_turn
			if entry.has("action"):
				game.perform(entry.action)
			elif entry.has("choice"):
				game.resolve_choice(int(entry.choice))
			elif entry.has("training"):
				game.training_command(entry.training)
		if not training_restore and saved.has("log") and game.log_lines != saved.log:
			# Rules or data changed since the save: continue from the saved state.
			if watching or not StateCodec.decode(game, saved.get("state", {})):
				_session.resume_error = "Dieser Spielstand passt nicht zu den aktuellen Regeln oder Spieldaten."
				get_tree().reload_current_scene.call_deferred()
				return
			game.journal_stale = true
			game.log_msg("[color=#9edbff]Spielstand aus einer älteren Version übernommen.[/color]")
		game.paced = animate_turns
		game.elapsed_before_ms = int(saved.get("elapsed_ms",0))
		game.bot_moves = int(saved.get("bot_moves", 0))
		game.match_started_ms = Time.get_ticks_msec()
	game.turn_started.connect(playback.on_turn)
	game.log_added.connect(_session.on_log)
	hud.listen(game)
	# Only a fresh match: a resumed one or a replay goes on with its table, and the tutorial
	# stages its own from the first frame on.
	hud.laying_out = animate_setup and animate_turns and not restore and not db.scenario.get("tutorial", false) \
		and WipSettings.enabled(WipSettings.TABLE_SETUP)
	hud.banner.parked = hud.laying_out
	if not restore:
		# The tutorial always deals the same table; otherwise 0 means a random seed.
		game.setup(db, seed_value if seed_value != 0 else int(db.scenario.get("tutorial_seed", 0)))  # mischt alle Decks, spielt den ersten Schurkenzug
	game.game_ended.connect(func(won: bool, _reason: String):
		# Training and tutorial have no save of their own: that of a normal match stays.
		if watching or game.training_mode():
			return
		# The campaign of an online match is that of the host, and only a match of one's own is saved.
		var guest := _online.in_match() and _online.role == OnlineSession.Role.GUEST
		if game.gauntlet.enabled and not guest:
			_session.next_gauntlet = game.gauntlet.checkpoint(game)
			if not game.gauntlet.save_point(_session.next_gauntlet):
				game.log_msg("Kampagnenstand konnte nur für diese Sitzung gespeichert werden.")
		if PhoenixCampaign.active(game) and not guest:
			_session.next_phoenix = PhoenixCampaign.checkpoint(game)
			if not PhoenixCampaign.save_point(_session.next_phoenix):
				game.log_msg("Kampagnenstand konnte nur für diese Sitzung gespeichert werden.")
		if not _online.in_match():
			_session.clear_autosave()
		if animate_turns and not game.played_by_bot() and not (game.prelude and game.prelude.finished) and not SecondWindow.is_this() \
				and not (_online.in_match() and _online.watches()):
			MatchHistory.record(game,won))
	board.setup(game)
	hud.setup()
	hud.choice_stage.attach(board)
	board.curtain = func() -> bool: return hud.banner.visible and not hud.banner.leaving()
	_set_undo()
	var music = get_node_or_null("/root/MusicManager")
	# The 3D map under the board (data/maps), chosen in the settings.
	var map_id: String = preload("res://scripts/view/settings/table_preferences.gd").load_all().map
	if not db.maps.is_empty():
		board.map_def = db.maps.get(map_id, db.maps.values()[0])
	if music != null and DisplayServer.get_name() != "headless":
		music.set_map(str(db.scenario.get("map", board.map_def.get("music", "Standard"))))
	_aim_marks = AimMarks.new(board)
	game.changed.connect(_refresh)
	game.changed.connect(_autosave)
	game.interrupted.connect(playback.finish_lanes)
	board.waits = playback.lanes.later
	_set_flow()
	board.action_preview.connect(hud.dock.set_preview)
	hud.hand_preview_changed.connect(board.set_preview_actions)
	hud.dock.aimed.connect(_aim_marks.show)
	board.location_clicked.connect(_on_location_clicked)
	board.location_hovered.connect(hud.hover_location)
	board.threat_hovered.connect(hud.hover_threat)
	board.location_unhovered.connect(hud.hide_location)
	_apply_margins()
	hud.park_changed.connect(func(enabled: bool) -> void:
		playback.finish_lanes()
		board.set_park(enabled))
	hud.traffic_changed.connect(board.set_traffic_enabled)
	board.set_traffic_enabled(hud.traffic_enabled)
	board.set_park(hud.park_enabled)
	hud.camera_preferences_changed.connect(board.set_camera_preferences)
	board.set_camera_preferences(hud.rotation_multiplier, hud.pan_multiplier, hud.dynamic_camera)
	hud.dock.move_requested.connect(board.select_move)
	board.move_mode_changed.connect(hud.dock.set_moving)
	board.threat_clicked.connect(hud.dock.show_choices)
	board.pawn_touched.connect(playback.show_landing)
	hud.play_animator.struck.connect(func() -> void: board.lens.shake(board.studio_profile.ausspielen_wackeln))
	hud.banner.struck.connect(board.strike)
	hud.inspect_requested.connect(board.inspect_location)
	hud.campaign_requested.connect(func():
		_session.open_gauntlet = game.gauntlet.enabled
		_session.open_phoenix = PhoenixCampaign.active(game)
		_online.leave_match(game.game_over)
		get_tree().reload_current_scene.call_deferred())
	hud.restart_requested.connect(_restart_same)
	hud.menu_requested.connect(func() -> void:
		_online.leave_match(game.game_over)
		get_tree().reload_current_scene())
	if watching:
		Watch.attach(hud, game, _session)
	else:
		var bot := BotDriver.new()
		bot.setup(game, hud, playback)
		add_child(bot)
	if not shared.is_empty():
		var table := OnlineTable.new()
		table.join(_online, game, hud, playback)
		add_child(table)
		table.seats_taken.connect(_on_bot_switched)
	hud.bot_switch.switched.connect(_on_bot_switched)
	hud.save_handler = _save_game
	hud.training_undo_requested.connect(_undo_training)
	if hud.training_room != null:
		hud.training_room.rebuild_requested.connect(_rebuild_training)
		hud.training_room.villain_requested.connect(_switch_villain)
		hud.training_room.load_requested.connect(_load_training)
		preload("res://scripts/view/training/dev_stage.gd").attach(hud, board, playback)
		hud.training_room.restore(_session.training_panel)
		hud.bot_switch.give(_session.training_panel.get("bots", []))
	_session.training_panel = {}
	hud.wip_changed.connect(_on_wip_changed)
	hud.tv_requested.connect(_tv.show_panel)
	_tv.view.attach(null, hud, playback)
	if restore:
		playback.join_turn()
	_refresh()
	if hud.laying_out:
		playback.opening = TableSetup.play(board, hud)
		playback.opening.done.connect(_tv.view.invalidate)
	print("BOARD_SETUP_MS ", Time.get_ticks_msec() - start_ms)
	PerformanceTrace.record("board_setup", Time.get_ticks_msec() - start_ms,
		{"heroes": ids.size() if not restore else game.heroes.size(), "villain": game.villain.id,
		"locations": game.locations.size()})
	_report_board_frame.call_deferred(start_ms)


func _report_board_frame(start_ms: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree() and game != null:
		PerformanceTrace.record("board_first_frames", Time.get_ticks_msec() - start_ms,
			{"heroes": game.heroes.size(), "locations": game.locations.size()})


func _refresh() -> void:
	if is_instance_valid(playback.opening):
		playback.opening.finish()
	board.sync()
	hud.refresh()
	playback.prepare()


func _apply_margins() -> void:
	var m := hud.screen_margins()
	board.screen_margin_left = m["left"]
	board.screen_margin_right = m["right"]
	board.screen_margin_top = m["top"]
	board.screen_margin_bottom = m["bottom"]


## WIP "Aktionen ohne Wartezeit": the hero's next action does not wait for the animation of
## the last one. Never in the replay viewer.
func _set_flow() -> void:
	game.flowing = animate_turns and not watching and WipSettings.enabled(WipSettings.ACTION_FLOW)
	if not game.flowing:
		playback.finish_lanes()


## An online match takes back what others take back, whatever the switch says here.
func _set_undo() -> void:
	game.undo_enabled = _online.in_match() or WipSettings.enabled(WipSettings.UNDO)


## An online match begins, ends or needs this table to be set up anew. One that is over is shown
## to its end before the next begins.
func _start_over(at_once := false) -> void:
	if _leaving:
		return
	_leaving = true
	var table := get_node_or_null("OnlineTable") as OnlineTable
	if table != null and not at_once:
		await table.last_look()
	get_tree().reload_current_scene.call_deferred()


## Somebody else plays from here on: nothing stays half chosen, and the table shows who decides.
func _on_bot_switched() -> void:
	board._cancel()
	hud.hand_view.present(-1)
	_tv.view.invalidate()
	if not game.waiting and not hud.laying_out:
		_refresh()


## A switched WIP improvement shows at once; during an animation at its end.
func _on_wip_changed(_key: String) -> void:
	if game == null:
		return
	_apply_margins()
	_set_undo()
	if not WipSettings.enabled(WipSettings.BOT_PLAYER):
		hud.bot_switch.give([])
	_set_flow()
	_tv.view.invalidate()
	if not game.undo_enabled:
		game.undo_stack.clear()
	if not game.waiting:
		_refresh()


func _on_location_clicked(index: int) -> void:
	# Offene Ortswahl?
	if game.pending.get("kind", "") == "location":
		var opts: Array = game.pending["options"]
		for i in opts.size():
			if int(opts[i].get("location", opts[i].value)) == index:
				game.resolve_choice(i)
				return
		return
	# Aktivierte Bewegung oder abgelegte Figur
	for a in game.get_actions():
		if a["kind"] == "move" and int(a["to"]) == index:
			a.use_wild = board.move_with_wild
			game.perform(a)
			return


func _exit_tree() -> void:
	if is_instance_valid(_tv) and (_tv.view.hud == hud or (_selection != null and _tv.view.selection == _selection)):
		_tv.view.attach(null, null)
	if game:
		game.abandon()


func _restart_same() -> void:
	if game.gauntlet.enabled:
		if game.game_over:
			return
		_session.restart_campaign = {"gauntlet":game.scenario.gauntlet.duplicate(true)}
	if PhoenixCampaign.active(game):
		if game.game_over:
			return
		_session.restart_campaign = {"phoenix":game.scenario.phoenix.duplicate(true)}
	# The training room may have swapped heroes since the start.
	_session.restart_ids = game.heroes.map(func(h: HeroState) -> String: return h.id) if game.training_mode() else game.scenario.heroes.duplicate()
	_session.restart_villain = game.villain.id
	if game.prelude and game.prelude.finished:
		_session.restart_villain = game.db.villains[game.villain.id].final_opponent
		_session.restart_campaign = {"horsemen_result":game.prelude.result(game)}
	elif game.scenario.has("horsemen_result"):
		_session.restart_campaign = {"horsemen_result":game.scenario.horsemen_result.duplicate(true)}
	_session.restart_challenges = game.scenario.get("challenges", {}).duplicate(true)
	_session.restart_training = game.training_mode()
	_session.restart_solo = game.solo_mode()
	_session.restart_location_pool = game.scenario.get("location_pool", []).duplicate()
	get_tree().reload_current_scene()


## Saves on its own at the start of every hero turn, once per new journal state.
func _autosave() -> void:
	if not animate_turns or watching or game.game_over or game.training_mode() or game.is_busy() or _online.in_match():
		return
	# Test scripts never touch a player's autosave unless they point it elsewhere.
	if OS.get_cmdline_args().has("--script") and _session.autosave_path == ReleaseSessionService.AUTOSAVE_PATH:
		return
	if game.phase != GameController.Phase.HERO_PLAY or game.journal.size() == _autosaved_at:
		return
	_autosaved_at = game.journal.size()
	_session.autosave(game)


func _save_game() -> Dictionary:
	if game.training_mode():
		return {"ok": false, "text": "Der Trainingsraum wird nicht gespeichert."}
	if _online.in_match():
		return {"ok": false, "text": "Online-Partien lassen sich noch nicht speichern."}
	if _session.save_game(game):
		return {"ok": true, "text": "Spielstand gespeichert. Weiter geht es im Hauptmenü mit WEITERSPIELEN."}
	return {"ok": false, "text": "Speichern geht erst, wenn alle laufenden Effekte und Entscheidungen abgeschlossen sind."}


func _undo_training() -> void:
	if not game.training_mode() or game.waiting:
		return
	var history := game.journal.duplicate(true)
	var epoch_start := not history.is_empty() and str(history[0].get("training", {}).get("kind", "")) == "restore_table"
	if (history.is_empty() or (epoch_start and history.size() == 1)) and not _session.training_epochs.is_empty():
		# Back to the table before the last change of villain.
		_replay_training(_session.training_epochs.pop_back())
		return
	if history.is_empty() or (epoch_start and history.size() == 1):
		return
	history.pop_back()
	_replay_training({"seed": game.initial_seed, "scenario": game.scenario.duplicate(true), "journal": history})


## Rebuilds the board for the current table (a training command changed its cast).
func _rebuild_training() -> void:
	_replay_training({"seed": game.initial_seed, "scenario": game.scenario.duplicate(true), "journal": game.journal.duplicate(true)})


## Same table, other villain: a fresh setup with the new villain restores the table.
func _switch_villain(id: String) -> void:
	if not game.training_mode() or game.is_busy():
		return
	var table := TrainingTools.TrainingTable.snapshot(game)
	_session.training_epochs.append({"seed": game.initial_seed, "scenario": game.scenario.duplicate(true), "journal": game.journal.duplicate(true)})
	var scenario := TrainingTools.TrainingTable.scenario_for_villain(game, id, table)
	_replay_training({"seed": game.initial_seed, "scenario": scenario, "journal": [{"training": {"kind": "restore_table", "table": table}}]})


func _load_training(data: Dictionary) -> void:
	if data.is_empty() or not data.has("scenario") or not data.has("journal"):
		return
	_session.training_epochs.clear()
	_replay_training({"seed": int(data.get("seed", 0)), "scenario": (data.scenario as Dictionary).duplicate(true), "journal": (data.journal as Array).duplicate(true)})


func _replay_training(replay: Dictionary) -> void:
	_session.training_panel = hud.training_room.state() if hud.training_room != null else {}
	_session.training_panel["bots"] = game.bot_heroes
	_session.training_replay = replay
	get_tree().reload_current_scene()
