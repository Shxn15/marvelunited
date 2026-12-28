extends SceneTree
## The selection before a match, with the mouse and the keyboard in the real scene: who stands on the
## table, whose turn it is, the band and its board, the opponent, the rules, the places, hidden
## heroes, and that all of it is in the match that starts.

const Board := SelectionScreen.Board
var scene: Node
var s: Node
var screen: SelectionScreen


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	WipSettings.use_defaults()
	root.size = Vector2i(1600, 900)
	for path: String in ["user://selection_test_favorites.cfg", "user://selection_test_visibility.cfg"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	s = scene._selection
	s._catalog.settings_path = "user://selection_test_favorites.cfg"
	s.hero_visibility_path = "user://selection_test_visibility.cfg"
	s._catalog.favorites.clear()
	s._hidden_heroes.clear()
	s._played.clear()
	s._excluded_locations.clear()
	screen = s.screen
	(s.get_node("MainMenu") as Control).find_child("Play", true, false).pressed.emit()
	await create_timer(0.4).timeout
	assert(screen.visible and screen.board == Board.NONE and s.stage.look_name() == &"team")
	await _check_team()
	await _check_board()
	await _check_foe()
	await _check_rules()
	await _check_places()
	_check_both_sides()
	await _check_commander()
	await _check_keys()
	await _check_modes()
	await _check_start()
	print("SELECTION_OK")
	quit()


# ---------------------------------------------------------------- hands

func _move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	root.push_input(event, true)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_move(at)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = at
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame


func _middle(part: Control) -> Vector2:
	assert(part.is_visible_in_tree(), str(part.name))
	return part.get_global_rect().get_center()


## Where one of the faces is seen, brought into sight first.
func _face(grid: FaceGrid, id: String) -> Vector2:
	assert(id in grid.ids, id)
	grid.reveal(id)
	grid._offset = grid._first
	return grid.get_global_transform() * grid.rect_of(grid.ids.find(id)).get_center()


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	await process_frame


# ---------------------------------------------------------------- the team

func _check_team() -> void:
	assert(screen.go.disabled and screen.go._words.text == "NOCH 2 HELDEN" and s.turn() == 0)
	assert(screen.band.ids == s.list_of("hero") and screen._all_count.text == str(s._db.heroes.size()))
	# Under the pointer: name and symbols on the right, a projection on the place whose turn it is.
	_move(_face(screen.band, "beta_ray_bill"))
	assert(screen.looked == "beta_ray_bill" and screen._look.visible and screen._look.rows.values == [6, 6, 4, 3])
	assert(s.stage.figures[0].kind == StageFigure.Kind.LOOKED_AT and s._selected.is_empty() and not screen._foe.visible)
	await _click(_face(screen.band, "beta_ray_bill"))
	assert(s._selected == ["beta_ray_bill"] and s.turn() == 1 and s.stage.figures[0].kind == StageFigure.Kind.THERE)
	assert(screen.go._words.text == "NOCH 1 HELD" and screen.go.disabled)
	await _click(_face(screen.band, "captain_america"))
	assert(s._selected == ["beta_ray_bill", "captain_america"] and not screen.go.disabled and screen.go._words.text == "SPIELEN")
	assert(screen._look.rows.values == [5, 4, 7, 3])
	# A third one takes the place whose turn it is, a figure that is clicked is the next.
	assert(s.turn() == 0)
	await _click(_face(screen.band, "iron_man"))
	assert(s._selected == ["iron_man", "captain_america"] and s.turn() == 1)
	await process_frame
	await _click(_middle(screen._figures[0]))
	assert(s.turn() == 0 and screen.looked == "iron_man")
	# Who stands elsewhere already changes places.
	await _click(_face(screen.band, "captain_america"))
	assert(s._selected == ["captain_america", "iron_man"] and s.turn() == 1)
	# On his own place he leaves.
	await _click(_face(screen.band, "iron_man"))
	assert(s._selected == ["captain_america"] and s.turn() == 1 and screen.go.disabled)
	await _click(_face(screen.band, "iron_man"))
	# Four places, and back to two.
	await _click(_middle(screen._sizes[3]))
	assert(s._count == 4 and s._selected.size() == 2 and s.turn() == 2 and screen._figures[3].visible)
	assert(s.stage.figures[3].kind == StageFigure.Kind.FREE)
	await _click(_face(screen.band, "hulk"))
	await _click(_face(screen.band, "captain_america"))
	assert(s._selected == ["iron_man", "hulk"], "with a free place a second click takes him out")
	await _click(_middle(screen._sizes[1]))
	assert(s._count == 2 and s._selected == ["iron_man", "hulk"] and s.stage.figures[2].kind == StageFigure.Kind.NONE)
	# The pointer has left: the opponent is seen again.
	_move(Vector2(800, 200))
	await create_timer(SelectionScreen.LEAVE + 0.15).timeout
	assert(screen.looked.is_empty() and screen._foe.visible and not screen._look.visible and s.stage.look_name() == &"team")
	# The star on the tile; favourites come first.
	var there := _face(screen.band, "thor")
	_move(there)
	for i in 20:
		await process_frame
		if screen.band._rise.get("thor", 0.0) >= 1.0:
			break
	var box := screen.band._grown(screen.band.ids.find("thor"))
	await _click(screen.band.get_global_transform() * (box.position + Vector2(20, 22)))
	assert(s._catalog.is_favorite("hero", "thor") and screen.band.ids[0] == "thor" and "thor" not in s._selected)
	await _click(_middle(screen._star))
	assert(screen.band.ids == ["thor"] and screen._all_count.text == "1")
	await _click(_middle(screen._star))
	assert(screen.band.ids.size() == s._db.heroes.size())
	# The wheel moves the band.
	var before := screen.band._first
	await _click(_middle(screen.band), MOUSE_BUTTON_WHEEL_DOWN)
	assert(screen.band._first == before + 3)
	# The other button shows his cards.
	await _click(_face(screen.band, "hulk"), MOUSE_BUTTON_RIGHT)
	assert(is_instance_valid(s._gallery) and s._gallery.shown_id == "hulk" and not screen.visible)
	await create_timer(0.4).timeout
	s._gallery.back()
	await create_timer(0.3).timeout
	assert(not is_instance_valid(s._gallery) and screen.visible and s.stage.look_name() == &"team")


# ---------------------------------------------------------------- everybody at once

func _check_board() -> void:
	await _click(_middle(screen._all))
	assert(screen.board == Board.ACTORS and screen.actors.grid.ids.size() == s._db.heroes.size() and s.stage.look_name() == &"board")
	await create_timer(0.4).timeout
	var grid := screen.actors.grid
	assert(grid._last_first() == 0, "all are seen without scrolling")
	assert(grid.size.y + grid.position.y <= SelectionScreen.ROOM.size.y + 0.5)
	assert(not screen.band.is_visible_in_tree() and screen._look_above.visible)
	# A name, a team, the filter with its sets.
	screen.actors.search.text = "tony stark"
	screen.actors.search.text_changed.emit("tony stark")
	assert(grid.ids == ["iron_man"])
	screen.actors.search.text = "niemand"
	screen.actors.search.text_changed.emit("niemand")
	assert(grid.ids.is_empty() and screen.actors._nobody.visible)
	screen.actors.search.text = ""
	screen.actors.search.text_changed.emit("")
	var tag: String = screen.actors._tags[0]
	await _click(_middle(screen.actors._tabs._words[1]))
	assert(grid.ids.size() > 5 and grid.ids.all(func(id: String) -> bool: return tag in RosterCatalog.teams(s._db.heroes[id])))
	await _click(_middle(screen.actors._tabs._words[0]))
	await _click(_middle(screen.actors._filter_key))
	assert(screen.actors._panel.visible)
	var packs := screen.actors._panel._packs
	screen.actors._panel._keys[RosterFilter.ORDERS.size() + screen.actors._panel._seasons.size() + screen.actors._panel._teams.size() + packs.find("Grundspiel")].pressed.emit()
	assert(grid.ids.size() == 7 and s.filters.hero.pack == "Grundspiel")
	await process_frame
	(screen.actors._panel.get_node("Reset") as Button).pressed.emit()
	assert(grid.ids.size() == s._db.heroes.size() and s.filters.hero.open())
	# Hidden heroes are nowhere, and come back the same way.
	(screen.actors._panel.get_node("HideHeroes") as Button).pressed.emit()
	assert(screen.actors.hiding and not screen.actors._panel.visible)
	await _click(_face(grid, "iron_man"))
	assert(s._hidden_heroes == ["iron_man"] and "iron_man" not in s._selected and "iron_man" in grid.ids)
	screen.actors.search.text = "iron"
	screen.actors.search.text_changed.emit("iron")
	assert("iron_man" in grid.ids and "hulk" not in grid.ids, "a name finds hidden heroes as well")
	screen.actors.search.text = ""
	screen.actors.search.text_changed.emit("")
	await _click(_middle(screen.actors._filter_key))
	assert(not screen.actors.hiding and "iron_man" not in grid.ids and "iron_man" not in s.standing("hero"))
	screen.actors.hide_heroes(true)
	await _click(_middle(screen.actors.everybody_back))
	assert(s._hidden_heroes.is_empty())
	screen.actors.hide_heroes(false)
	# Chosen here as in the band. Esc folds the board first.
	await _click(_face(grid, "black_widow"))
	assert("black_widow" in s._selected and screen.looked == "black_widow")
	await _key(KEY_ESCAPE)
	assert(screen.board == Board.NONE and screen.visible and screen.go.visible)
	await create_timer(0.4).timeout


# ---------------------------------------------------------------- the opponent

func _check_foe() -> void:
	_move(Vector2(800, 200))
	await create_timer(SelectionScreen.LEAVE + 0.1).timeout
	await _click(_middle(screen._change))
	assert(s._choosing_foe and screen._title.text == "DEIN GEGNER" and not screen._sizes[0].visible)
	assert(screen.band.ids == s.band_of("villain") and "sinister_six" in screen.band.ids and "thanos" not in screen.band.ids)
	assert(screen._look.visible and screen._look.id == s._villain and s.stage.look_name() == &"opponent")
	await create_timer(0.3).timeout
	_move(_face(screen.band, "dormammu"))
	assert(screen.looked == "dormammu" and s._villain != "dormammu" and s.stage._next_foe == "dormammu")
	assert(screen._look._life.text == "10", "he has no lives, but so many master plans")
	await _click(_face(screen.band, "red_skull"))
	assert(s._villain == "red_skull" and screen.band.picked == "red_skull" and screen._look._life.text == str(int(s._db.villains.red_skull.health["2"])))
	await _click(_face(screen.band, "sinister_six"))
	assert(s._villain == "sinister_six" and screen._look._life.text == "6 × 2" and screen._look.rows.values[0] == 16)
	screen._random()
	assert(s._villain != "sinister_six")
	await _click(_face(screen.band, "ultron"))
	# The arrow leads back to the team.
	await _click(_middle(screen._canvas.get_node("Back")))
	assert(not s._choosing_foe and screen.visible and screen._title.text == "DEIN TEAM" and s._villain == "ultron")
	# Every name fits beside its lives.
	for id: String in s.list_of("villain"):
		var look := screen._look
		look.show_foe(s._db.villains[id], 4)
		assert(look._life.position.x + look._life.size.x <= ActorLook.WIDE + 8.0, id)
	for id: String in s._db.heroes:
		screen._look.show_hero(s._db.heroes[id])
		assert(screen._look._name.size.x <= ActorLook.WIDE + 8.0, id)


# ---------------------------------------------------------------- rules and places

func _check_rules() -> void:
	_move(Vector2(800, 200))
	await create_timer(SelectionScreen.LEAVE + 0.1).timeout
	assert(screen._rules_key.text == "STANDARD")
	await _click(_middle(screen._rules_key))
	assert(screen.board == Board.RULES and screen._words.visible)
	await create_timer(0.4).timeout
	await _click(_middle(screen.rules._plates[2]))
	assert(s.challenges().difficulty == "hard")
	var tile: RuleTile = screen.rules._tiles[2]
	assert(tile.rule == "secret_identity")
	await _click(_middle(tile))
	assert(s.challenges().secret_identity and tile.level == 1 and screen._rules_key.text == "SCHWER  +1")
	# What every rule does has room beside the team.
	for other in screen.rules._tiles:
		other.looked.emit()
		var body: RichTextLabel = screen._words.get_child(-1)
		assert(body.position.y + body.get_content_height() < SelectionScreen.BOARD.position.y, other.rule)
	# One player alone always leads three.
	var solo: RuleTile = screen.rules._tiles.filter(func(one: RuleTile) -> bool: return one.rule == "solo")[0]
	await _click(_middle(solo))
	assert(s.challenges().solo and s._count == 3 and s.size_open(3) and not s.size_open(2))
	await _click(_middle(solo))
	assert(not s.challenges().solo and s.size_open(2))
	await _click(_middle(screen._place_key))
	assert(s.challenges().is_empty() and screen._rules_key.text == "STANDARD")
	s._set_count(2)


## Nobody is hero and villain in the same match: another opponent steps in.
func _check_both_sides() -> void:
	var team: Array = s._selected.duplicate()
	var foe: String = s._villain
	s._selected.clear()
	s._refresh()
	s._choose_villain("superior_spider_man")
	assert(s._villain == "superior_spider_man" and "superior_spider_man" in s.standing("villain"))
	s.pick("superior_spider_man_hero")
	assert(s._villain != "superior_spider_man" and "superior_spider_man" not in s.standing("villain"))
	s._selected.assign(team)
	s._villain = foe
	s._refresh()


func _check_places() -> void:
	await _click(_middle(screen._board_tabs._words[1]))
	assert(screen.board == Board.PLACES)
	var grid := screen.places.grid
	var all := grid.ids.size()
	assert(screen._place_count.text == "%d VON %d" % [all, all] and grid._last_first() == 0)
	_move(_face(grid, "central_park"))
	assert((screen._words.get_child(0) as Label).text == "CENTRAL PARK")
	await _click(_face(grid, "central_park"))
	assert(s._excluded_locations == ["central_park"] and screen._place_count.text == "%d VON %d" % [all - 1, all])
	await _click(_face(grid, "central_park"))
	assert(s._excluded_locations.is_empty())
	# As many as a match needs always stay.
	for id: String in grid.ids:
		s._set_location_enabled(false, id)
	assert(screen._place_count.text.begins_with("6 VON"))
	await _click(_middle(screen._place_key))
	assert(s._excluded_locations.is_empty() and screen._place_count.text == "%d VON %d" % [all, all])
	screen._place_search.text = "times"
	screen._place_search.text_changed.emit("times")
	assert(grid.ids == ["times_square"])
	# What every place does has room beside the team.
	for id: String in s._db.locations:
		screen._tell_place(id)
		for part: Node in screen._words.get_children():
			if part is TextureRect:
				assert(part.position.y + part.size.y < SelectionScreen.BOARD.position.y, id)
	await _key(KEY_ESCAPE)
	assert(screen.board == Board.NONE)
	await create_timer(0.4).timeout


# ---------------------------------------------------------------- keys, other matches, the start

func _check_keys() -> void:
	s._selected.clear()
	s._turn = 0
	s._refresh()
	await _key(KEY_SPACE)
	await _key(KEY_SPACE)
	assert(s._selected.size() == 2 and s._selected[0] != s._selected[1])
	screen.look_at_one("wasp")
	await _key(KEY_F)
	assert(s._catalog.is_favorite("hero", "wasp"))
	screen.look_at_one("")
	# The arrows walk through the band, Enter takes the one they are on.
	s._selected.clear()
	s._refresh()
	screen.band.grab_focus()
	await _key(KEY_RIGHT)
	await _key(KEY_RIGHT)
	assert(screen.looked == screen.band.ids[1])
	await _key(KEY_ENTER)
	assert(s._selected == [screen.band.ids[1]])
	# With the mouse on somebody Enter does not change the team.
	_move(_face(screen.band, "hulk"))
	await _key(KEY_ENTER)
	assert(screen.looked == "hulk" and s._selected.size() == 1 and not s._launching)
	screen.band.release_focus()
	await _key(KEY_ESCAPE)
	assert(not screen.visible and s.get_node("MainMenu").visible)


func _check_modes() -> void:
	# A battle of its own: the opponent stands fast, the button starts at once.
	s.enter_mode("score", "deadpool")
	s.get_node("MainMenu").hide()
	assert(not s.foe_open() and not screen._change.visible and screen._foe_name.text == "DEADPOOL" and screen.go._words.text.begins_with("NOCH"))
	s.enter_mode("training")
	assert(s.foe_open() and s._villain != "deadpool")
	s._selected = ["iron_man", "black_widow"]
	s._refresh()
	assert(screen.go._words.text == "TRAINING")
	s.enter_mode("play")
	assert(s._selected == ["iron_man", "black_widow"] and screen.go._words.text == "SPIELEN")


func _check_start() -> void:
	s.set_challenges({"difficulty": "moderate"})
	s._choose_villain("red_skull")
	s._set_location_enabled(false, "central_park")
	scene.animate_turns = false
	scene.setup_seed = 16
	await create_timer(0.3).timeout
	await _click(_middle(screen.go))
	assert(s._launching and screen.go._words.text == "LÄDT …" and screen.go.disabled)
	for i in 20:
		if scene.game != null:
			break
		await process_frame
	var g: GameController = scene.game
	assert(g.villain.id == "red_skull" and g.heroes.map(func(hero: HeroState) -> String: return hero.id) == ["iron_man", "black_widow"])
	assert(g.challenges.difficulty == "moderate" and "central_park" not in g.scenario.location_pool)
	scene.queue_free()
	await process_frame
	await process_frame


## Alone: the Commander mode with one hero, four helpers, their cards and the Battle Plans.
func _check_commander() -> void:
	var team: Array = s._selected.duplicate()
	var before: int = s._count
	await _click(_middle(screen._sizes[0]))
	assert(s.commander() and s._count == 5 and s.team_size() == 2 and screen._title.text == "COMMANDER" and screen.helpers.visible)
	s._selected.clear()
	s._refresh()
	s.pick("silk")
	assert(s._selected == ["silk"] and s.turn() == 1)
	assert("scarlet_spider" not in s.list_of("hero") and "peni_parker" in s.list_of("hero"), "only who has three cards helps")
	s.pick("scarlet_spider")
	assert(s._selected == ["silk"])
	for id: String in ["peni_parker", "spider_punk", "anti_venom_hero", "spider_man_noir"]:
		s.pick(id)
	assert(s.team_ready() and screen.go._words.text == "WEITER" and s.launch_words() == "WEITER")
	# The cards of a helper.
	screen.helpers.open_cards(1)
	assert(screen.helpers.covers() and not screen.go.visible and not screen._title.visible)
	var over: Control = screen.helpers._over
	assert((over.get_node("peni_parker_08") as Button).disabled, "a starting hand card")
	var own: Array = s.helping.of(s._db, "peni_parker").duplicate()
	assert(own.size() == 3)
	(over.get_node(own[0]) as Button).pressed.emit()
	assert(s.helping.of(s._db, "peni_parker").size() == 2 and not s.team_ready() and (over.get_node("Done") as Button).disabled)
	(over.get_node("peni_parker_07") as Button).pressed.emit()
	assert("peni_parker_07" in s.helping.of(s._db, "peni_parker") and s.team_ready())
	screen.step_back()
	assert(not screen.helpers.covers() and screen.go.visible)
	# The Battle Plans for two points, on the way into the match.
	s._launch()
	assert(screen.helpers.page == HelperPart.Page.PLANS and not s._launching)
	for id: String in ["high_mobility", "well_armed", "high_mobility", "well_armed", "quick_reactions"]:
		var plan: Button = over.get_node(id)
		if not plan.disabled:
			plan.pressed.emit()
	assert(s.helping.plans == ["well_armed", "quick_reactions"] and (over.get_node("calling_for_help") as Button).disabled)
	var settings: Dictionary = s.helping.settings(s._db, s._selected.slice(1))
	assert(CommanderMode.problem(s._db, settings, "silk").is_empty())
	assert(not (over.get_node("Play") as Button).disabled)
	screen.step_back()
	# Two again: those who are left stay.
	s._set_count(2)
	assert(not s.commander() and s._selected.size() == 2 and not screen.helpers.visible)
	s._set_count(before)
	s._selected.assign(team)
	s._refresh()
