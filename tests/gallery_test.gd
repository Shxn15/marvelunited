extends SceneTree
## The gallery: where pictures hang on its wall, what there is to see of every hero and opponent, and
## with the mouse and the keyboard in the real scene everybody on the wall, one of them, a card in
## front, and the ways back.

var scene: Node
var s: Node
var g: GalleryScreen


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	WipSettings.use_defaults()
	root.size = Vector2i(1600, 900)
	if FileAccess.file_exists("user://gallery_test_favorites.cfg"):
		DirAccess.remove_absolute("user://gallery_test_favorites.cfg")
	var db := ContentDB.new()
	db.load_all()
	_check_layout(db)
	_check_book(db)
	await _check_reading(db)
	await _check_scene()
	print("GALLERY_OK")
	quit()


# ---------------------------------------------------------------- the wall

## Every picture has its own place, in sight, and none behind whoever stands in the middle.
func _check_layout(db: ContentDB) -> void:
	for count in [1, 2, 3, 5, 7, 12, 19, 28, 41, 50, 63, 97, 98, 99, 130, 400]:
		for everybody: bool in [true, false]:
			_check_places(WallLayout.faces(count, everybody), count, "faces %d %s" % [count, everybody], 190.0)
	for count in [3, 4, 5, 6, 11, 12, 16, 20]:
		for shape: float in [0.702, 1.41]:
			_check_places(WallLayout.cards(count, shape), count, "cards %d %.2f" % [count, shape], 200.0)
	for count in [1, 3, 5, 7]:
		_check_places(WallLayout.shelf(count, 0.702), count, "shelf %d" % count, 200.0)
		_check_places(WallLayout.shelf(count, 0.702, 507.0, 0.0, 40.0), count, "shelf with names %d" % count, 200.0)
	# Everybody there is now fits on it without a gap, a team hangs larger.
	assert(WallLayout.faces(db.heroes.size(), true).dim.x > 50.0)
	assert(WallLayout.faces(28).dim.y > WallLayout.faces(db.heroes.size(), true).dim.y * 1.4)
	for side: float in [-1.0, 1.0]:
		for shape: float in [0.0, 0.7, 1.4, 2.25]:
			var hung := WallLayout.panel(side, shape)
			var picture := WallPicture.new("x", hung.at, hung.dim, {}, true)
			var box := picture.box()
			assert(box.position.x > 0.0 and box.end.x < 1600.0 and box.position.y > -8.0 and box.end.y < 700.0, "%s" % box)
			assert(box.end.x < 610.0 if side < 0.0 else box.position.x > 990.0, "%s" % box)
	# There and back.
	for x: float in [20.0, 400.0, 800.0, 1222.0, 1590.0]:
		assert(absf(PictureWall.seen(Vector2(PictureWall.turn_at(x), 0.0)).x - x) < 0.01)


func _check_places(hung: Dictionary, count: int, what: String, free: float) -> void:
	assert(hung.places.size() == count, what)
	var boxes: Array[Rect2] = []
	for place: Vector2 in hung.places:
		var box := WallPicture.new("x", place, hung.dim, {}).box()
		assert(box.position.x > 0.0 and box.end.x < 1600.0 and box.position.y > 0.0 and box.end.y < 690.0, "%s: %s" % [what, box])
		assert(box.end.x < 800.0 - free or box.position.x > 800.0 + free or box.end.y < 206.0, "%s: %s" % [what, box])
		for other in boxes:
			assert(not other.grow(-1.0).intersects(box.grow(-1.0)), what)
		boxes.append(box)


# ---------------------------------------------------------------- what there is to see

func _check_book(db: ContentDB) -> void:
	for hero: bool in [true, false]:
		var actors: Dictionary = db.heroes if hero else db.villains
		for id: String in actors:
			var actor: Dictionary = actors[id]
			var pages := GalleryBook.pages(actor, hero)
			assert(pages[0] == ("cards" if hero else "plans"), id)
			for page in pages:
				assert(GalleryBook.WORDS.has(page))
				var things := GalleryBook.things(actor, page, 3)
				var words := GalleryBook.words(actor, page, hero)
				assert(not things.is_empty() or not words.is_empty(), id + " " + page)
				var keys := things.map(func(thing: Dictionary) -> String: return thing.key)
				assert(keys.all(func(key: String) -> bool: return keys.count(key) == 1), id + " " + page)
				for thing in things:
					assert(ResourceLoader.exists(thing.path), "%s %s: %s" % [id, page, thing.path])
				if not words.is_empty():
					assert(not str(words.head).is_empty() and not str(words.text).strip_edges().is_empty(), id + " " + page)
			assert(not GalleryBook.facts(actor, hero).is_empty(), id)
			if not hero:
				assert(not GalleryBook.lives(actor).is_empty() or actor.get("mode") == "survival" or actor.get("missions_win", false), id)
	var iron: Dictionary = db.heroes.iron_man
	assert(GalleryBook.pages(iron, true) == ["cards", "biography", "strategy"] and GalleryBook.things(iron, "cards", 2).size() == 12)
	assert(GalleryBook.things(iron, "strategy", 2).map(func(thing: Dictionary) -> String: return thing.key) == ["card1", "card5", "card7"], "the special ones, as among his cards")
	assert(GalleryBook.drawings(iron).size() == 4 and GalleryBook.words(iron, "biography", true).head == "Tony Stark")
	# Nobody has written about him yet.
	assert(GalleryBook.pages(db.heroes.ant_man, true) == ["cards"])
	# What the old gallery showed besides cards.
	assert(GalleryBook.pages(db.heroes.invisible_woman, true) == ["cards", "team"] and GalleryBook.things(db.heroes.invisible_woman, "team", 2)[0].path.ends_with("/teams/fantastic_four.png"))
	assert(GalleryBook.pages(db.villains.sinister_six, false) == ["plans", "weak", "board"] and GalleryBook.things(db.villains.sinister_six, "weak", 2).size() == 6)
	assert(GalleryBook.things(db.villains.kingpin, "setup", 2).size() == 8 and GalleryBook.things(db.villains.doctor_doom, "setup", 2)[1].path.ends_with("doombot.svg"))
	assert(GalleryBook.words(db.villains.doctor_doom, "setup", false).text.contains("8 DOOMBOTS"))


## Every page to read fits, or can be scrolled to its end.
func _check_reading(db: ContentDB) -> void:
	var dim: Vector2 = WallLayout.panel(1.0).dim
	var most := 0.0
	for hero: bool in [true, false]:
		var actors: Dictionary = db.heroes if hero else db.villains
		for id: String in actors:
			for page in GalleryBook.pages(actors[id], hero):
				var words := GalleryBook.words(actors[id], page, hero)
				if words.is_empty():
					continue
				var reading := WallPages.ToRead.new(root, dim, str(words.head).to_upper(), words.text, words.foot)
				most = maxf(most, reading.rest())
				reading.scroll(5000.0)
				assert(is_equal_approx(reading._off, reading.rest()), id + " " + page)
				reading.view.free()
	assert(most < 200.0, "pages to read get long: %d pixels do not fit" % most)
	var long := WallPages.ToRead.new(root, dim, "LANG", "Ein Satz mit einigen Wörtern. ".repeat(80), "FUSS")
	assert(long.rest() > 100.0 and long._thumb.visible)
	long.scroll(46.0)
	assert(long._off == 46.0)
	long.view.free()
	await process_frame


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


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame


## Where a picture is seen, once everything hangs where it belongs.
func _place(id: Variant) -> Vector2:
	g.wall.advance(0.0, true)
	var picture := g.wall.picture_of(id)
	assert(picture != null, str(id))
	return picture.box().get_center()


func _until(done: Callable, what: String) -> void:
	# The first start after a restart of the computer reads every picture from a cold disk.
	var late := Time.get_ticks_msec() + 25000
	while not done.call():
		assert(Time.get_ticks_msec() < late, what)
		if Time.get_ticks_msec() >= late:
			quit(1)
			return
		await process_frame


# ---------------------------------------------------------------- the real scene

func _check_scene() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	s = scene._selection
	s._catalog.settings_path = "user://gallery_test_favorites.cfg"
	s._catalog.favorites.clear()
	await create_timer(0.3).timeout
	var menu: Control = s.get_node("MainMenu")
	var there: String = s.stage.figures[0].hero
	await _click(_middle(menu.find_child("Gallery", true, false)))
	g = s._gallery
	assert(g != null and not menu.visible and s.stage.look_name() == &"gallery" and not s.covered())
	assert(g.shown_ids.size() == s._db.heroes.size() and g.wall.pictures.size() == g.shown_ids.size() and g.page.is_empty())
	assert(g.shown_id == there and s.stage.figures[0].kind == StageFigure.Kind.THERE, "who stood there stays")
	await _check_wall()
	await _check_one()
	await _check_front()
	await _check_foes()
	# Back to the menu, and nothing of the wall stays.
	await _key(KEY_ESCAPE)
	assert(s._gallery == null and menu.visible)
	await create_timer(0.8).timeout
	assert(s.stage.world.find_children("PictureWall*", "", false, false).is_empty() and s.stage.look_name() == &"menu")
	await _check_from_selection(menu)
	scene.queue_free()
	await process_frame
	await process_frame


func _check_wall() -> void:
	# The light is where the pointer is; whoever stays under it stands before the wall.
	_move(_place("storm"))
	assert(g.wall._lit.id == "storm")
	await create_timer(0.3).timeout
	assert(g.shown_id == "storm" and s.stage.figures[0].hero == "storm")
	g.wall.advance(0.0, true)
	assert(g.wall.picture_of("storm").light > 0.95 and g.wall.picture_of(g.shown_ids[0]).light < 0.3)
	# The small pictures of the menu come one after another.
	await _until(func() -> bool: return g.wall.pictures.all(func(picture: WallPicture) -> bool: return not picture.empty), "the faces")
	# One team hangs larger, the others go.
	await _click(_middle(g.frame.teams._words[1]))
	var tag: String = g._tags[0]
	assert(g.shown_ids.size() < 40 and g.shown_ids.all(func(id: String) -> bool: return tag in RosterCatalog.teams(s._db.heroes[id])))
	assert(g.frame.teams.chosen == 1)
	await _click(_middle(g.frame.teams._words[0]))
	assert(g.shown_ids.size() == s._db.heroes.size())
	g.frame.search.text = "tony stark"
	g.frame.search.text_changed.emit("tony stark")
	assert(g.shown_ids == ["iron_man"] and g.shown_id == "iron_man")
	g.frame.search.text = "niemand"
	g.frame.search.text_changed.emit("niemand")
	assert(g.shown_ids.is_empty() and g.shown_id.is_empty() and s.stage.figures[0].kind == StageFigure.Kind.NONE)
	g.frame.search.text = ""
	g.frame.search.text_changed.emit("")
	# A season, over the filter.
	await _click(_middle(g.frame.filter_key))
	assert(g.panel.visible and not g.panel.has_node("HideHeroes"))
	g.panel._keys[RosterFilter.ORDERS.size() + 1].pressed.emit()
	assert(g.filter().season == "Season 2" and g.shown_ids.has("logan") and not g.shown_ids.has("iron_man"))
	g.filter().clear()
	g._filter_changed()
	# The arrows walk over the wall, F keeps a favourite.
	g._light_up("iron_man")
	g.show_one("iron_man")
	g.wall.advance(0.0, true)
	var before := PictureWall.seen(g.wall.picture_of("iron_man").at)
	await _key(KEY_RIGHT)
	var after := PictureWall.seen(g.wall.picture_of(g.shown_id).at)
	assert(g.shown_id != "iron_man" and after.x > before.x + 20.0 and absf(after.y - before.y) < 30.0)
	await _key(KEY_LEFT)
	assert(g.shown_id == "iron_man")
	await _key(KEY_F)
	assert(s._catalog.is_favorite("hero", "iron_man"))
	await _click(_middle(g.frame.star))
	assert(g.shown_ids == ["iron_man"])
	await _click(_middle(g.frame.star))


func _check_one() -> void:
	await _click(_place("iron_man"))
	assert(g.page == "cards" and g.things.size() == 12 and g.wall.pictures.size() == 12 and g.frame.pages.count() == 3)
	await _until(func() -> bool: return not g.art.busy(), "the cards")
	assert(g.wall.pictures.all(func(picture: WallPicture) -> bool: return not picture.empty))
	# His story, with a page of a comic, and how to play him.
	await _click(_middle(g.frame.pages._words[1]))
	assert(g.page == "biography" and g._reading != null and g.wall.picture_of("story") != null)
	await _until(func() -> bool: return not g.wall.picture_of("story").empty, "the comic")
	await _click(_middle(g.frame.pages._words[2]))
	assert(g.page == "strategy" and g.things.size() == 3 and g.wall.picture_of("words") != null)
	# Every card has its name below it.
	var names := g.frame._names.get_children()
	assert(names.map(func(label: Label) -> String: return label.text) == ["KAMPFANALYSE", "AUFLADEN", "STARKS RESSOURCEN"])
	for i in names.size():
		var card := g.wall.picture_of(g.things[i].key).box()
		var own: Rect2 = names[i].get_rect()
		assert(own.position.y > card.end.y - 4.0 and own.position.y < card.end.y + 14.0 and absf(own.get_center().x - card.get_center().x) < 6.0, str(card) + str(own))
	# To the next one and back.
	var next: String = g.shown_ids[g.shown_ids.find("iron_man") + 1]
	await _click(_middle(g.frame.arrows[1]))
	assert(g.shown_id == next and g.page == "cards" and s.stage.figures[0].hero == next and g.frame._names == null)
	await _key(KEY_LEFT)
	assert(g.shown_id == "iron_man")


func _check_front() -> void:
	await _until(func() -> bool: return not g.art.busy(), "the cards")
	await _click(_place("card7"))
	assert(g.taken == 7 and g.talk.visible and (g.talk._parts[0] as Label).text == "STARKS RESSOURCEN")
	await create_timer(0.5).timeout
	assert(g.front.way == 1.0 and not g.frame.arrows[0].is_visible_in_tree())
	# Its text stands beside it, above the foot of the picture.
	assert(g.talk._parts[0].position.x > g.front.rect().end.x)
	await _key(KEY_RIGHT)
	assert(g.taken == 8 and g.wall.picture_of("card8").leaving and not g.wall.picture_of("card7").leaving)
	await _click(Vector2(1300, 700))
	assert(g.taken < 0 and not g.talk.visible and g.page == "cards")
	await create_timer(0.5).timeout
	assert(g.front.way == 0.0 and g.frame.arrows[0].is_visible_in_tree())
	await _click(_place("card0"))
	assert(g.taken == 0)
	await _key(KEY_ESCAPE)
	assert(g.taken < 0 and g.page == "cards")
	await _key(KEY_ESCAPE)
	assert(g.page.is_empty() and g.wall.pictures.size() == s._db.heroes.size() and g.shown_id == "iron_man")


func _check_foes() -> void:
	await create_timer(0.3).timeout
	await _click(_middle(g.frame.kinds._words[1]))
	assert(g.villains and g.shown_ids.size() == s._db.villains.size() and g.shown_ids.has("thanos") and s.stage.look_name() == &"villains")
	for id: String in ["ultron", "nimrod", "horsemen", "sinister_six", "kingpin"]:
		g.open(id)
		for page in GalleryBook.pages(s._db.villains[id], false):
			g.turn_to(page)
			assert(g.things.size() > 0, id + " " + page)
			if g.things[0].has("wide"):
				# A board hangs as soon as its shape is known.
				await _until(func() -> bool: return g.wall.picture_of(g.things[0].key) != null, "the board of " + id)
			assert(g.wall.pictures.size() >= g.things.size(), id + " " + page)
			await process_frame
	# A board comes to the front without words.
	g.open("ultron")
	g.turn_to("board")
	await _until(func() -> bool: return g.art.picture("board") != null, "the board")
	await _click(_place("board"))
	assert(g.taken == 0 and g.talk._parts.is_empty() and g.front.rect().size.x > 1000.0)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	assert(g.page.is_empty() and g.villains)


## From the selection: the way back leads there, and everything is as it was.
func _check_from_selection(menu: Control) -> void:
	menu._play()
	await create_timer(0.4).timeout
	var screen: SelectionScreen = s.screen
	screen.open_board(SelectionScreen.Board.ACTORS)
	await create_timer(0.4).timeout
	var grid := screen.actors.grid
	await _click(grid.get_global_transform() * grid.rect_of(grid.ids.find("hulk")).get_center(), MOUSE_BUTTON_RIGHT)
	g = s._gallery
	assert(g != null and g.shown_id == "hulk" and g.page == "cards" and not screen.visible)
	await create_timer(0.3).timeout
	await _click(_middle(g.frame.get_node("Back")))
	assert(s._gallery == null and screen.visible and screen.board == SelectionScreen.Board.ACTORS and s.stage.look_name() == &"board")
