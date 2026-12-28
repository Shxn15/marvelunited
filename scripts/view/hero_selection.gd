extends HeroRoster
## The menus before a match, all over one stage (stage/menu_stage.gd): the selection of heroes and
## opponent (selection/selection_screen.gd), the main menu over it (menu/main_menu.gd) and what these
## open. It holds the data they share, and starts the match.

const MenuFlow := preload("res://scripts/view/menu/menu_flow.gd")
## Screens that fill the window; the stage rests behind them.
const FULL := ["StatsScreen", "GauntletMenu", "PhoenixMenu", "SettingsScreen",
	"MainMenu/CampaignScreen", "MainMenu/ChallengeScreen", "MainMenu/OnlineLobby", "MainMenu/RulesScreen"]

var stage := MenuStage.new()
var screen := SelectionScreen.new()
var last_path := "user://last_team.cfg"
## Campaign team choice: called by WEITER instead of starting the match.
var _team_return := Callable()
## Hidden while the gallery is open.
var _below: Control


func setup(db: ContentDB, start: Callable) -> void:
	_session = ReleaseSessionService.lookup(self)
	_menu_started_ms = Time.get_ticks_msec()
	_db = db
	_excluded_locations = LocationPool.load_excluded(db)
	_catalog.load_favorites()
	_hidden_heroes = HeroVisibility.load_hidden(hero_visibility_path)
	_start = start
	layer = 50
	_villain = str(db.scenario.villain)
	_count_matches()
	_recall_team()
	stage.pictures.small = func(id: String) -> Texture2D: return _previews.texture("actor", id)
	stage.busy_path = func(path: String) -> bool: return _previews.has_pending(path)
	stage.covered = covered
	add_child(stage)
	add_child(screen)
	screen.setup(self, stage)
	dealing.changed.connect(roster_changed.emit)
	_queue_menu_previews()
	_refresh()
	MenuFlow.attach_menu(self)
	if _session != null and not _session.resume_error.is_empty():
		var dialog := AcceptDialog.new()
		SelectionLayout.style_dialog(dialog)
		dialog.title = "Spielstand"
		dialog.dialog_text = _session.resume_error
		_session.resume_error = ""
		add_child(dialog)
		dialog.confirmed.connect(dialog.queue_free)
		dialog.popup_centered.call_deferred()
	if _session and _session.open_gauntlet:
		_session.open_gauntlet = false
		_open_gauntlet.call_deferred()
	if _session and _session.open_phoenix:
		_session.open_phoenix = false
		open_phoenix.call_deferred()


## The team and the opponent of the last match stand there again. The place of a hero who is hidden
## since then is free.
func _recall_team() -> void:
	var file := ConfigFile.new()
	if not WipSettings.persist or file.load(last_path) != OK:
		return
	var team: Variant = file.get_value("last", "heroes", [])
	if team is Array and team.size() in [2, 3, 4, COMMANDER]:
		_count = team.size()
		_selected = team.filter(func(id: Variant) -> bool: return id is String and _db.heroes.has(id) and not _unavailable(id))
		_turn = _selected.size() % _count
	helping.recall(file, _db)
	var villain := str(file.get_value("last", "villain", ""))
	if _db.villains.has(villain) and (not _db.villains[villain].get("campaign_only", false) or _db.villains[villain].has("members")):
		_villain = villain


func _keep_team() -> void:
	if not WipSettings.persist or _mode != "play":
		return
	var file := ConfigFile.new()
	file.set_value("last", "heroes", _selected.duplicate())
	file.set_value("last", "villain", _villain)
	helping.save(file)
	file.save(last_path)


## Whether a screen of its own fills the window.
func covered() -> bool:
	for path: String in FULL:
		var over := get_node_or_null(path) as Control
		if over != null and not over.is_queued_for_deletion() and over.is_visible_in_tree() and over.modulate.a > 0.99:
			return true
	return false


# ---------------------------------------------------------------- ways in and out

## Entry points for the main menu (menu_flow.gd).
func enter_mode(mode: String, villain := "") -> void:
	MenuFlow.enter_mode(self, mode, villain)


func show_menu() -> void:
	if not _launching:
		MenuFlow.show_menu(self)


## Back from the selection: a team chosen for a campaign takes the way it came.
func leave_selection() -> void:
	show_menu()


func resume() -> void:
	MenuFlow.resume(self)


## The match begins with these heroes, against the opponent of the scenario.
func launch(ids: Array) -> void:
	MenuFlow.launch(ids, self)


func _open_stats() -> void:
	if _gallery or _launching or has_node("StatsScreen"):
		return
	var stats: Control = preload("res://scripts/view/stats/stats_screen.gd").new()
	add_child(stats)
	stats.setup(_db, MatchHistory.load_history())


func _open_settings() -> void:
	if not _gallery and not _launching:
		preload("res://scripts/view/game_options.gd").show_settings(self)


func _open_gauntlet() -> void:
	if not _gallery and not _launching:
		MenuFlow.open_gauntlet(self)


func open_phoenix() -> void:
	if not _gallery and not _launching:
		MenuFlow.open_phoenix(self)


# ---------------------------------------------------------------- the gallery

## All heroes, or all opponents, on the wall of the gallery.
func _open_hero_index(villains := false) -> void:
	if not _gallery and not _launching:
		_open_gallery_screen().browse(villains)


## One character. The way back leads here.
func _open_gallery(id: String) -> void:
	if not _gallery and not _launching:
		_open_gallery_screen().open(id, false)


## The gallery stands on the same stage: the screen that is seen now makes room for it.
func _open_gallery_screen() -> GalleryScreen:
	var menu := MenuFlow.menu_of(self)
	_below = menu if menu != null and menu.visible else screen
	_below.hide()
	_gallery = GalleryScreen.new()
	add_child(_gallery)
	_gallery.setup(self)
	return _gallery


func _close_gallery() -> void:
	if is_instance_valid(_gallery):
		_gallery.hide()
		_gallery.queue_free()
	_gallery = null
	if _below == screen:
		screen.come_back()
	else:
		_below.call("present")


# ---------------------------------------------------------------- choosing

func _refresh() -> void:
	_part_sides()
	_refresh_location_pool()
	super()


func _refresh_location_pool() -> void:
	super()
	screen.refresh()


## The band shows the opponents now.
func choose_foe() -> void:
	if _launching or _gallery or not foe_open():
		return
	_choosing_foe = true
	screen.turn_page()
	roster_changed.emit()


## The step after the team on the phone: the opponent, or straight on where there is none to choose.
func _show_foe_page() -> void:
	if _launching or _gallery or not team_ready():
		return
	if foe_open():
		choose_foe()
	else:
		_launch()


func _show_hero_page() -> void:
	if _launching or _gallery:
		return
	_choosing_foe = false
	screen.turn_page()
	roster_changed.emit()


## Who is seen in the sky and by which name; in a campaign the one it leads to.
func opponent() -> Dictionary:
	return MenuFlow.campaign_foe(_db, _mode) if _mode in MenuFlow.CAMPAIGNS else _db.villains.get(_villain, {})


## What the golden button says.
func launch_words() -> String:
	if _mode in MenuFlow.CAMPAIGNS:
		return "WEITER"
	return "TRAINING" if _mode == "training" else "WEITER" if commander() or villain_led() else "SPIELEN"


## `straight`: without the way over the Battle Plans or the cards of the villain.
func _launch(straight := false) -> void:
	if _gallery or not can_launch():
		return
	if (commander() or villain_led()) and not (straight and (not villain_led() or (screen.helpers.dealing() and dealing.ready()))):
		if screen.helpers.dealing():
			return
		if _choosing_foe:
			_show_hero_page()
		if villain_led():
			dealing.lay_out(_db, _selected.slice(0, 1) if commander() else _selected, _villain, LocationPool.enabled_ids(_db, _excluded_locations))
			screen.helpers.open_deal()
		else:
			screen.helpers.open_plans()
		return
	if MenuFlow.return_team(self):
		return
	if _mode == "training":
		_db.scenario["training"] = true
	_db.scenario["location_pool"] = LocationPool.enabled_ids(_db, _excluded_locations)
	_db.scenario.villain = _villain
	_keep_team()
	var chosen := _selected.duplicate()
	var rules := challenges().duplicate(true)
	rules.erase(CommanderMode.KIND)
	if commander():
		chosen = _selected.slice(0, 1)
		rules[CommanderMode.KIND] = helping.settings(_db, _selected.slice(1))
	if villain_led():
		rules[SuperVillain.KIND] = dealing.settings()
	else:
		rules.erase(SuperVillain.KIND)
	_db.scenario["challenges"] = rules
	_sound("turn_crash", -8.0)
	_launching = true
	# The button says so for an actual frame before the board is set up.
	_refresh()
	await get_tree().process_frame
	await get_tree().process_frame
	_start.call(chosen)


# ---------------------------------------------------------------- pictures

func _process(_delta: float) -> void:
	if not _menu_reported:
		_menu_reported = true
		print("MENU_LAYOUT_MS ", Time.get_ticks_msec() - _menu_started_ms, " roster=", _db.heroes.size())
		PerformanceTrace.record("menu_layout", Time.get_ticks_msec() - _menu_started_ms,
			{"hero_roster": _db.heroes.size(), "villain_roster": _db.villains.size()})
	_pump_previews()
	_pump_location_hover()


## Small pictures ahead of time: first those in sight.
func _queue_menu_previews() -> void:
	var seen := {}
	for id: String in band_of("hero").slice(0, 12) + [_villain] + band_of("villain").slice(0, 12) + _db.heroes.keys() + _db.villains.keys():
		if seen.has(id):
			continue
		seen[id] = true
		var path := TableStyle.selection_portrait_path(id)
		if not path.is_empty():
			_previews.enqueue("actor", id, path, path.begins_with("res://assets/previews/"))
	for id: String in _db.locations:
		var path := "res://assets/previews/locations/%s.webp" % id
		var compact := ResourceLoader.exists(path)
		if not compact:
			path = str(_db.locations[id].get("texture", ""))
		if not path.is_empty() and ResourceLoader.exists(path):
			_previews.enqueue("location", id, path, compact)


func _pump_previews() -> void:
	_previews.pump(_launching, _hover_request_path)
	if _launching:
		return
	if not _portraits_reported and _previews.group_ready("actor"):
		_portraits_reported = true
		PerformanceTrace.record("menu_visible_portraits", Time.get_ticks_msec() - _menu_started_ms, {"cached_previews": _previews.cached_count()})
	if not _location_previews_ready and _previews.group_ready("location"):
		_location_previews_ready = true
		_publish_location_previews()
		PerformanceTrace.record("menu_location_previews", Time.get_ticks_msec() - _menu_started_ms,
			{"locations": _db.locations.size(), "cached_previews": _previews.cached_count()})


func _exit_tree() -> void:
	if is_instance_valid(_session) and _session.is_inside_tree():
		for path in _previews.pending_paths():
			_session.retire_texture_request(path)
		if not _hover_request_path.is_empty():
			_session.retire_texture_request(_hover_request_path)
	_previews.clear()
	_hover_request_path = ""


func _input(event: InputEvent) -> void:
	if _gallery and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _gallery.frame.search.has_focus():
			_gallery.frame.search.release_focus()
		else:
			_gallery.back()
