extends SceneTree
## Training room drawer in a real match: button, tabs, hand editor, rebuilds after
## hero and location swaps, villain change with undo back across it, saved setups.

const Fixture := preload("res://tests/base_match.gd")
const BoardPage := preload("res://scripts/view/training/training_board_page.gd")
const HandEditor := preload("res://scripts/view/training/training_hand_editor.gd")
const Setups := preload("res://scripts/view/training/training_setups.gd")
const TrainingTable := preload("res://scripts/core/training_table.gd")


func _start() -> Node:
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.restart_ids = ["captain_america", "iron_man"]
	session.restart_training = true
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.setup_seed = 16
	root.add_child(scene)
	current_scene = scene
	return scene


func _frames(n := 4) -> void:
	for i in n:
		await process_frame


## Waits for main.gd to reload the scene after a rebuild.
func _reloaded(old: Node) -> Node:
	for i in 60:
		await process_frame
		if current_scene != null and current_scene != old and current_scene.is_node_ready() and current_scene.game != null:
			await _frames()
			return current_scene
	assert(false, "scene was not rebuilt")
	return null


func _overlays(room: TrainingRoom) -> Array:
	return room.get_parent().get_children().filter(func(n: Node) -> bool: return n.name == "TrainingOverlay")


func _run() -> void:
	WipSettings.use_defaults()
	root.size = Vector2i(1600, 900)
	Fixture.prepare(root)
	var scene := _start()
	await _frames()
	scene.hud.banner.finish()
	var room: TrainingRoom = scene.hud.training_room
	assert(room != null and not room.visible)
	assert(room.launcher.visible and room.launcher.get_parent() == scene.hud.story_bar)
	assert(room.is_in_group(TrainingRoom.WHEEL_GROUP))
	room.launcher.pressed.emit()
	assert(room.visible)
	# Centred below the top rail.
	var view: Vector2 = room.get_viewport_rect().size
	assert(absf(room.position.x + room.size.x * 0.5 - view.x * 0.5) <= 1.0 and room.position.y >= HudDisplay.TOP_H)
	# Every tab builds.
	for tab in scene.game.heroes.size() + 4:
		room.open(tab)
		await _frames(2)
		assert(room._body.get_child_count() > 0)

	# Hand editor: select the second card, fill it with copies of one card.
	var g: GameController = scene.game
	room.open(0)
	HandEditor.open(room, 0, 0)
	var editor = _overlays(room)[0].get_meta("editor")
	var pick := str(editor.catalog[2].id)
	for i in g.heroes[0].hand.size():
		editor.pick(pick)
	assert(g.heroes[0].hand.all(func(c: HeroCard) -> bool: return c.id == pick))
	editor.add()
	assert(g.heroes[0].hand.size() == 5)
	for o in _overlays(room):
		o.queue_free()
	await _frames()

	# Hero swap rebuilds the board and reopens the drawer on the same tab.
	room.open(1)
	room.send({"kind": "swap_hero", "hero": 1, "id": "black_widow"})
	scene = await _reloaded(scene)
	g = scene.game
	room = scene.hud.training_room
	assert(g.heroes[1].id == "black_widow")
	assert(scene.board.hero_pucks.size() == 2)
	assert(room.visible and room.tab == 1)

	# Location swap from the slot window; the window comes back after the rebuild.
	room.open(2)
	BoardPage.open_location(room, 1)
	var used: Array = g.locations.map(func(l: LocationState) -> String: return l.id)
	var spare := ""
	for id in g.db.locations:
		if not used.has(id) and not g.db.locations[id].has("expansion"):
			spare = id
			break
	room.send({"kind": "set_location", "location": 1, "id": spare})
	scene = await _reloaded(scene)
	g = scene.game
	room = scene.hud.training_room
	assert(g.locations[1].id == spare and room.tab == 2)
	assert(_overlays(room).size() == 1 and room.overlay.get("slot", -1) == 1)
	for o in _overlays(room):
		o.queue_free()
	await _frames()
	# A small command after a rebuild does not rebuild again.
	room.send({"kind": "add_thug", "location": 3})
	await _frames()
	assert(current_scene == scene and not g.training_rebuild)
	var thugs: int = g.locations[3].count(Sym.THUG)

	# Villain change keeps the table; undo returns to Ultron with the same table.
	room.villain_requested.emit("red_skull")
	scene = await _reloaded(scene)
	g = scene.game
	room = scene.hud.training_room
	assert(g.villain.id == "red_skull" and g.heroes[1].id == "black_widow")
	assert(g.locations[1].id == spare and g.locations[3].count(Sym.THUG) == thugs)
	assert(scene.hud.story_bar.portrait.actor_id == "red_skull")
	scene.hud.training_undo_requested.emit()
	scene = await _reloaded(scene)
	g = scene.game
	assert(g.villain.id == "ultron" and g.locations[1].id == spare and g.locations[3].count(Sym.THUG) == thugs)
	# Normal undo inside the epoch: the extra thug goes away.
	scene.hud.training_undo_requested.emit()
	scene = await _reloaded(scene)
	g = scene.game
	assert(g.locations[3].count(Sym.THUG) == thugs - 1)

	# Saved setups replay the whole table.
	var path := "user://training_setups_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert(Setups.load_slot(2, path).is_empty())
	assert(Setups.save_slot(2, Setups.capture(g), path))
	var data := Setups.load_slot(2, path)
	assert(str(data.label).contains("Black Widow") and (data.journal as Array).size() == g.journal.size())
	room = scene.hud.training_room
	room.load_requested.emit(data)
	scene = await _reloaded(scene)
	assert(scene.game.heroes[1].id == "black_widow" and scene.game.locations[1].id == spare)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	scene.queue_free()
	await _frames()
	print("TRAINING_ROOM_UI_OK")
	quit()


func _initialize() -> void:
	_run.call_deferred()
