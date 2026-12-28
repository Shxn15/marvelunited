extends SceneTree
## The stage of the menus (MenuStage): its looks, the figures on the table, the opponent in the sky
## and the pictures that come later. And what the main menu shows on it: the hero played last, the
## opponent of the day, a saved match.

const Campaign := preload("res://scripts/core/gauntlet.gd")
const MainMenu := preload("res://scripts/view/menu/main_menu.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	WipSettings.use_defaults()
	root.size = Vector2i(1600, 900)
	var db := ContentDB.new()
	db.load_all()
	await _check_stage(db)
	_check_pictures()
	await _check_menu()
	print("MENU_STAGE_OK")
	quit()


func _check_stage(db: ContentDB) -> void:
	var stage := MenuStage.new()
	root.add_child(stage)
	await process_frame
	for name_of: StringName in MenuStage.LOOKS:
		assert(MenuStage.LOOKS[name_of].keys() == MenuStage.LOOKS[&"menu"].keys())
	# The way from one look to the next is soft.
	stage.take(&"menu", true)
	stage.take(&"board")
	assert(stage.moving())
	stage._settle(MenuStage.studio_profile.buehne_schwenk * 0.5, false)
	assert(stage._look.middle < 5.0 and stage._look.middle > -0.35)
	stage.finish()
	assert(is_equal_approx(stage._look.middle, -0.35) and not stage.moving())
	# A place of the picture is the same place on the table, from every height.
	for name_of: StringName in [&"menu", &"team", &"board", &"gallery"]:
		stage.take(name_of, true)
		stage._aim()
		var point := stage.on_table(Vector2(0.3, 0.8))
		assert(absf(point.y) < 0.001 and stage.depth(point) > 0.0)
	# The face of every opponent is in the picture, whatever its portrait is like.
	stage.take(&"team", true)
	for id: String in db.villains:
		if TableStyle.portrait(id) == null:
			continue
		stage.show_foe(id)
		stage.finish()
		var place := stage._giant_place()
		var box := VillainFaces.box(id)
		var face := Rect2(place.position + place.size * Vector2(box[0], box[2]), place.size * Vector2(box[1] - box[0], box[3] - box[2]))
		assert(face.position.x > 0.62 and face.end.x < 1.03 and face.position.y > -0.10 and face.end.y < 0.60, id)
		assert(VillainFaces.glow(id) > 0.0 and VillainFaces.glow(id) <= 1.0, id)
	# One goes before the next comes.
	var ids: Array = db.villains.keys()
	stage.show_foe(ids[1])
	stage.finish()
	stage.show_foe(ids[2])
	stage._settle(MenuStage.GO * 0.5, false)
	assert(stage._foe == ids[1] and stage._shown_foe < 1.0)
	stage._settle(MenuStage.GO, false)
	assert(stage._foe == ids[2])
	# Free, looked at, there, gone.
	var figure := stage.figures[0]
	var hero: String = db.heroes.keys()[0]
	stage.show_figure(0, "", StageFigure.Kind.FREE)
	figure.stand(Vector3(0.2, 0.5, 0.75), true)
	stage.finish()
	assert(figure._air[1].material_override == figure._plus and figure._ground.visible)
	stage.show_figure(0, hero, StageFigure.Kind.LOOKED_AT)
	stage.finish()
	assert(figure._air[1].material_override == figure._ghost and not figure._air[2].visible)
	stage.show_figure(0, hero, StageFigure.Kind.THERE)
	assert(figure._arrive > 0.0 and figure.busy(), "a projection that is taken does not start from nothing")
	stage.finish()
	assert(figure._air[1].material_override == figure._hero and figure._air[2].visible and not figure.busy())
	figure.stand(Vector3(0.6, 0.4, 0.70))
	figure.advance(StageFigure.WALK * 0.5)
	assert(figure.spot.x > 0.2 and figure.spot.x < 0.6 and figure.frame().size.x > 0.0)
	stage.show_figure(0, "", StageFigure.Kind.NONE)
	stage.finish()
	assert(not figure._ground.visible and not figure._air[1].visible)
	stage.queue_free()
	await process_frame


## Without a thread (as here) the full picture is there at once, and only the last few stay.
func _check_pictures() -> void:
	var pictures := StagePictures.new()
	var db := ContentDB.new()
	db.load_all()
	var ids: Array = db.heroes.keys().slice(0, StagePictures.KEPT + 3)
	for id: String in ids:
		assert(pictures.of(id) != null and pictures.full(id), id)
	assert(not pictures.full(ids[0]) and pictures.full(ids.back()) and pictures._known.size() == StagePictures.KEPT)
	assert(pictures.news().is_empty() and pictures.leave().is_empty())
	# The file named for the thread is the picture everybody else shows.
	for id: String in db.heroes.keys() + db.villains.keys():
		var path := TableStyle.portrait_path(id)
		if not path.is_empty():
			assert(TableStyle.portrait(id).resource_path == path, id)


func _check_menu() -> void:
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.save_path = "user://menu_stage_test.save"
	session.autosave_path = "user://menu_stage_test_auto.save"
	for path: String in [session.save_path, session.autosave_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var menu := await _open()
	assert(menu._large.map(func(entry: MenuEntry) -> String: return entry.title()) == ["SPIELEN", "KAMPAGNE", "ONLINE"])
	assert(menu._picked == menu._large[0] and menu._canvas.has_node("Quit") and menu._canvas.has_node("Rank"))
	await _until(func() -> bool: return not menu._shown.is_empty())
	assert(menu.stage._next_foe == menu._daily() and menu.stage.figures[0].kind == StageFigure.Kind.THERE)
	# The stage waits for the pointer to stay.
	menu._pick(menu._large[2])
	assert(menu._shown == "Play")
	await _until(func() -> bool: return menu._shown == "Online")
	assert(menu.stage.look_name() == &"friends")
	assert(menu.stage.figures.slice(0, MainMenu.FRIENDS.size()).all(func(figure: StageFigure) -> bool: return figure.kind == StageFigure.Kind.THERE))
	menu._show_scene("Campaigns")
	assert(menu.stage._next_foe == Campaign.FINAL_OPPONENT and MainMenu._stones().size() == 4)
	assert(menu.stage.figures[1].kind == StageFigure.Kind.NONE)
	var event := InputEventKey.new()
	event.keycode = KEY_DOWN
	event.pressed = true
	menu._unhandled_key_input(event)
	assert(menu._picked == menu._large[0])
	await _close()
	# A saved match comes first, with its own opponent and team.
	preload("res://tests/base_match.gd").prepare(root)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.animate_turns = false
	main.setup_seed = 16
	root.add_child(main)
	await process_frame
	var g: GameController = main.game
	assert(session.save_game(g))
	var foe := g.villain.id
	var team := g.heroes.map(func(hero: HeroState) -> String: return hero.id)
	var life := g.villain.health
	main.queue_free()
	await process_frame
	session.next_gauntlet = {}
	menu = await _open()
	assert(menu._large[0].title() == "WEITERSPIELEN" and menu._canvas.has_node("Play"))
	await _until(func() -> bool: return not menu._shown.is_empty())
	assert(menu.stage._next_foe == foe and menu.stage.figures[0].hero == team[0])
	assert(MainMenu._life_left(session.load_save()) == life)
	await _close()
	DirAccess.remove_absolute(session.save_path)


func _open() -> Control:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.name = "Menu"
	root.add_child(scene)
	await process_frame
	await process_frame
	return scene._selection.get_node("MainMenu")


func _close() -> void:
	root.get_node("Menu").queue_free()
	await process_frame
	await process_frame


func _until(done: Callable) -> void:
	var late := Time.get_ticks_msec() + 5000
	while not done.call():
		assert(Time.get_ticks_msec() < late)
		if Time.get_ticks_msec() >= late:
			quit(1)
			return
		await process_frame
