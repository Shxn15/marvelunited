class_name GalleryScreen
extends Control
## The gallery: a museum at night on the stage of the menus. All heroes, or all opponents, hang on the
## wall (PictureWall) and the light follows the pointer; whoever is under it stands before them. A click,
## and the cards of the one who stands there hang on the wall, beside pages for his boards and his
## story (GalleryBook). A picture that is clicked then comes to the front (FrontCard).

const Layout := preload("res://scripts/view/selection_layout.gd")
## Where he stands (StageFigure.spot): before the wall, and a step nearer once he is chosen.
const SPOT := Vector3(0.5, 0.560, 0.782)
const NEAR := Vector3(0.5, 0.615, 0.782)
## Seconds the pointer has to stay on a picture before he changes.
const REST := 0.05
## Colours of a picture in the dark and of its edge, for opponents.
const RED_LOOK := {"night": Vector3(0.44, 0.045, 0.058), "pale": Vector3(0.95, 0.42, 0.38), "rim_dark": Vector3(0.52, 0.075, 0.085), "rim_light": Vector3(1.0, 0.50, 0.42)}

## The menus before a match (hero_selection.gd) and their stage.
var selection: Node
var stage: MenuStage
var wall: PictureWall
var art := WallArt.new()
var front: FrontCard
var frame := GalleryFrame.new()
var talk := CardTalk.new()
var panel := FilterPanel.new()
var villains := false
## Who stands in the middle.
var shown_id := ""
## "" while everybody hangs on the wall, otherwise the page of GalleryBook that is open.
var page := ""
var shown_ids: Array = []
## What hangs there on a page, and which of it is in front (-1: nothing).
var things: Array[Dictionary] = []
var taken := -1
var filters := {false: RosterFilter.new(), true: RosterFilter.new()}
var _from_wall := false
var _wish := ""
var _rest := 0.0
var _pointer := Vector2(800, 340)
var _rows: Array = []
var _tags: Array = []
var _reading: WallPages.ToRead
var _views: Array[Node] = []
var _drawings := 0
var _canvas: Control


func setup(p_selection: Node) -> void:
	selection = p_selection
	stage = selection.stage
	name = "GalleryScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	_rows = MatchStats.normalize(MatchHistory.load_history())
	wall = PictureWall.new(stage)
	front = FrontCard.new(stage)
	art.come.connect(_on_art)
	_canvas = Layout.make_canvas(self)
	# The pointer reaches the wall behind it.
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Control in [frame, talk, panel]:
		_canvas.add_child(part)
	frame.kind_picked.connect(browse)
	frame.team_picked.connect(_pick_team)
	frame.searched.connect(func(words: String) -> void:
		filter().query = words
		_filter_changed())
	frame.filter_wanted.connect(_open_filter)
	frame.page_picked.connect(func(index: int) -> void: turn_to(GalleryBook.pages(_actor(), not villains)[index]))
	frame.starred.connect(_on_star)
	frame.stepped.connect(step)
	frame.chosen.connect(func() -> void: open(shown_id))
	frame.left.connect(back)
	talk.turned.connect(turn)
	panel.changed.connect(_filter_changed)
	_pointer = _canvas.get_local_mouse_position()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func filter() -> RosterFilter:
	return filters[villains]


func _actors() -> Dictionary:
	return selection._db.villains if villains else selection._db.heroes


func _actor() -> Dictionary:
	return _actors()[shown_id]


func _kind() -> String:
	return "villain" if villains else "hero"


# ---------------------------------------------------------------- everybody on the wall

## All heroes, or all opponents.
func browse(show_villains := false) -> void:
	villains = show_villains
	page = ""
	_from_wall = true
	_put_back()
	_tags = RosterCatalog.largest(_actors().values(), villains)
	frame.show_teams(villains, ["ALLE %d" % _actors().size()] + _tags.map(RosterCatalog.short))
	frame.search.text = filter().query
	_filter_changed()


func _pick_team(index: int) -> void:
	var tag: String = _tags[index - 1] if index > 0 else ""
	filter().team = "" if villains else tag
	filter().pack = tag if villains else ""
	_filter_changed()


func _open_filter() -> void:
	if panel.visible:
		panel.hide()
		return
	panel.open(filter(), _actors().values(), not villains)
	panel.position = Vector2(1576.0 - FilterPanel.WIDE, 826.0 - panel.size.y)


func _filter_changed() -> void:
	shown_ids = selection._catalog.filtered(_actors(), _kind(), filter(), true)
	if shown_id not in shown_ids:
		# Who stands on the table already stays, so that the wall comes up around him.
		var there: String = selection._villain if villains else stage.figures[0].hero
		shown_id = there if there in shown_ids else shown_ids[0] if not shown_ids.is_empty() else ""
	var now := filter()
	var tag := now.pack if villains else now.team
	var seen := tag in _tags.slice(0, frame.teams.count() - 1)
	frame.teams.pick(0 if tag.is_empty() and now.pack.is_empty() and now.season.is_empty() else _tags.find(tag) + 1 if seen else -1)
	Glyph.light(frame.filter_key, now.order > 0 or not now.season.is_empty() or (not villains and not now.pack.is_empty()) or (not tag.is_empty() and not seen))
	_hang_all()


func _hang_all() -> void:
	_forget_page()
	var entries := []
	if not shown_ids.is_empty():
		var hung := WallLayout.faces(shown_ids.size(), filter().open())
		wall.reach = 240.0 if hung.dim.x < 95.0 else 300.0
		wall.dusk = 0.08
		wall.noon = 0.98
		for i in shown_ids.size():
			var at: Vector2 = hung.places[i]
			entries.append({"id": shown_ids[i], "at": at, "dim": hung.dim, "zoom": 0.92, "art": selection._previews.texture("actor", shown_ids[i]),
				"looks": _looks({"cut": 9.0}), "mirrored": absf(PictureWall.seen(at).x - 800.0) > 190.0})
	wall.show_pictures(entries)
	_dress()
	_light_up(shown_id)


func _looks(more: Dictionary) -> Dictionary:
	return more.merged(RED_LOOK) if villains else more


## The one on the wall that is looked at, without waiting.
func _light_up(id: String) -> void:
	_wish = id
	wall.look_at_one(wall.picture_of(id))


## Who stands before the wall.
func show_one(id: String) -> void:
	shown_id = id
	_dress()


# ---------------------------------------------------------------- one of them

## One character. `from_wall`: the way back leads to the wall.
func open(id: String, from_wall := true) -> void:
	if not selection._db.heroes.has(id) and not selection._db.villains.has(id):
		return
	villains = not selection._db.heroes.has(id)
	_from_wall = from_wall
	shown_id = id
	art.forget()
	if id not in shown_ids:
		shown_ids = selection._catalog.filtered(_actors(), _kind(), RosterFilter.new(), true)
	var pages := GalleryBook.pages(_actor(), not villains)
	frame.show_actor(_actor(), villains, pages.map(func(key: String) -> String: return GalleryBook.WORDS[key]), selection.team_size(), _rows)
	turn_to(pages[0])


## Another page of the one who stands there.
func turn_to(next: String) -> void:
	page = next
	_put_back()
	_forget_page()
	frame.pages.pick(GalleryBook.pages(_actor(), not villains).find(page))
	things = GalleryBook.things(_actor(), page, selection.team_size())
	wall.reach = 0.0
	wall.noon = 0.86
	var entries := _hang_things()
	var words := GalleryBook.words(_actor(), page, not villains)
	if not words.is_empty():
		entries.append(_hang_words(words))
	if page == "biography":
		entries.append(_hang_story())
	wall.show_pictures(entries)
	for thing in things:
		art.want(thing.key, thing.path, thing.get("maker", Callable()))
	_dress()


func _hang_things() -> Array:
	var entries := []
	var cards := _looks({"rounded": 9.0})
	match page:
		"cards", "plans", "threats", "weak":
			var hung := WallLayout.cards(things.size(), 0.702 if page in ["cards", "plans"] else 1.41)
			for i in things.size():
				entries.append({"id": things[i].key, "at": hung.places[i], "dim": hung.dim, "growth": 0.06, "looks": cards})
		"strategy", "equipment":
			var hung := WallLayout.shelf(things.size(), 0.702 if page == "strategy" else 1.43, 507.0, 0.0, 40.0)
			for i in things.size():
				entries.append({"id": things[i].key, "at": hung.places[i], "dim": hung.dim, "growth": 0.06, "looks": cards})
			frame.name_cards(things.map(func(thing: Dictionary) -> String: return thing.title), hung)
		"setup":
			var hung := WallLayout.shelf(things.size() - 1, 1.0, 262.0, 136.0)
			for i in range(1, things.size()):
				entries.append({"id": things[i].key, "at": hung.places[i - 1], "dim": hung.dim, "growth": 0.08, "looks": _looks({"rounded": hung.dim.x * 0.16})})
	return entries


## A board on the left wing, in its shape. With something else beside it, it hangs above that.
func _hang_board(thing: Dictionary, picture: Texture2D) -> void:
	if thing.has("cut_out"):
		var view := GalleryBook.flat_board(picture, self)
		_views.append(view)
		picture = view.get_texture()
		thing.art = picture
	var alone := things.size() == 1
	var place := WallLayout.panel(-1.0, picture.get_size().aspect(), 507.0 if alone else 262.0)
	wall.add_picture({"id": thing.key, "at": place.at - Vector2(0, 0 if alone else 136), "dim": place.dim, "bent": true, "growth": 0.0, "art": picture,
		"looks": {"bare": 1.0} if thing.has("cut_out") else _looks({"rounded": 9.0})})


## The page to read on the right wing.
func _hang_words(words: Dictionary) -> Dictionary:
	var place := WallLayout.panel(1.0)
	_reading = WallPages.ToRead.new(self, place.dim, str(words.head).to_upper(), words.text, words.foot, LobbyKit.CORAL if villains else LobbyKit.SKY)
	_views.append(_reading.view)
	return {"id": "words", "at": place.at, "dim": place.dim, "bent": true, "mute": true, "mirrored": false, "growth": 0.0, "art": _reading.view.get_texture(), "looks": {"bare": 1.0}}


## A page of a comic on the left wing, out of the drawings on his cards; his portrait where there are none.
func _hang_story() -> Dictionary:
	var place := WallLayout.panel(-1.0)
	var drawings := GalleryBook.drawings(_actor()) if not villains else []
	_drawings = drawings.size()
	for drawing: Dictionary in drawings:
		art.want(drawing.key, drawing.path)
	return {"id": "story", "at": place.at, "dim": place.dim, "bent": true, "mute": true, "growth": 0.0,
		"art": TableStyle.portrait(shown_id) if drawings.is_empty() else null, "zoom": 1.0 if drawings.is_empty() else 0.0, "looks": {"rounded": 5.0}}


## A large picture has come.
func _on_art(key: String, picture: Texture2D) -> void:
	if page.is_empty():
		return
	var there := wall.picture_of(key)
	if there != null:
		there.give(picture)
	elif not things.is_empty() and things[0].key == key and things[0].has("wide"):
		_hang_board(things[0], picture)
	if key.begins_with("drawing") and page == "biography":
		var arts := range(_drawings).map(func(i: int) -> Texture2D: return art.picture("drawing%d" % i))
		var story := wall.picture_of("story")
		if story != null and arts.all(func(one: Texture2D) -> bool: return one != null):
			var view := WallPages.sheet(self, story.dim)
			_views.append(view)
			view.add_child(WallPages.Comic.new(arts, story.dim))
			story.give(view.get_texture())


func _forget_page() -> void:
	frame.name_cards()
	things = []
	taken = -1
	_reading = null
	for view in _views:
		view.queue_free()
	_views.clear()


# ---------------------------------------------------------------- the one in the middle

## Figure, name and rail for whoever stands there.
func _dress() -> void:
	var alone := not page.is_empty()
	stage.take(&"villains" if villains else &"gallery")
	stage.show_foe("")
	for i in range(1, MenuStage.PLACES):
		stage.show_figure(i, "", StageFigure.Kind.NONE)
	var figure := stage.figures[0]
	figure.stand(NEAR if alone else SPOT)
	figure.look(1.0, false, StageFigure.RED if villains else StageFigure.BLUE)
	stage.show_figure(0, shown_id, StageFigure.Kind.NONE if shown_id.is_empty() else StageFigure.Kind.THERE)
	panel.hide()
	var nobody := shown_id.is_empty()
	frame.show_one("NIEMAND GEFUNDEN" if nobody else str(_actor().name).to_upper(), GalleryBook.facts(_actor(), not villains) if alone and page != "biography" else "", alone, villains)
	for arrow in frame.arrows:
		arrow.visible = alone and shown_ids.size() > 1
	# Who only appears in a campaign cannot be a favourite.
	frame.star.disabled = alone and villains and _actor().get("campaign_only", false)
	Glyph.light(frame.star, selection._catalog.is_favorite(_kind(), shown_id) if alone else filter().favorites)


func _on_star() -> void:
	if page.is_empty():
		filter().favorites = not filter().favorites
		_filter_changed()
	else:
		selection._favorite(_kind(), shown_id)
		_dress()


## To the one before or after him.
func step(side: int) -> void:
	if shown_ids.size() > 1:
		open(shown_ids[posmod(shown_ids.find(shown_id) + side, shown_ids.size())], _from_wall)


# ---------------------------------------------------------------- one picture in front

## Takes a picture off the wall.
func take(index: int) -> void:
	var there := wall.picture_of(things[index].key)
	var picture: Texture2D = things[index].get("art", art.picture(things[index].key))
	if there == null or picture == null:
		return
	if taken >= 0:
		wall.picture_of(things[taken].key).leaving = false
	taken = index
	there.leaving = true
	wall.look_at_one(null)
	var shape := picture.get_size().aspect()
	var talks := not str(things[index].title).is_empty()
	var room := Vector2(1400, 690)
	var middle := Vector2(800, 410)
	if talks:
		room = Vector2(560, 613) if shape < 0.95 else Vector2(700, 520)
		middle.x = 552.0 if shape < 0.95 else 474.0
	var size_of := Vector2(minf(room.x, room.y * shape), minf(room.y, room.x / shape))
	front.take(picture, there.box(), Rect2(middle - size_of * 0.5, size_of), not talks, things[index].has("cut_out"))
	talk.say(things[index], middle.x + size_of.x * 0.5 + 76.0, things.size() > 1)
	frame.step_aside(true)


## The next or previous one in front.
func turn(side: int) -> void:
	if taken >= 0 and things.size() > 1:
		take(posmod(taken + side, things.size()))


func _put_back() -> void:
	panel.hide()
	talk.be_quiet()
	if taken < 0:
		return
	var there := wall.picture_of(things[taken].key)
	there.leaving = false
	front.put_back(there.box())
	frame.step_aside(false)
	taken = -1


# ---------------------------------------------------------------- every picture

func _process(delta: float) -> void:
	art.pump()
	_give_faces()
	if page.is_empty() and _wish != shown_id and not _wish.is_empty():
		_rest += delta
		if _rest >= REST:
			show_one(_wish)
	var lit := wall.picture_of(_wish) if page.is_empty() else null
	wall.aim = _pointer if _pointer.y < 700.0 else PictureWall.seen(lit.at) if lit != null else wall.aim
	front.advance(delta, _pointer)
	frame.place_figure(stage.figures[0].frame())


## The small pictures the menu has by now; those that are missing here come first.
func _give_faces() -> void:
	if not page.is_empty() or Engine.get_process_frames() % 5 != 0:
		return
	var missing := []
	for picture in wall.pictures:
		if picture.empty:
			var face: Texture2D = selection._previews.texture("actor", picture.id)
			if face != null:
				picture.give(face)
			else:
				missing.append(picture.id)
	if not missing.is_empty():
		selection._previews.hurry("actor", missing)


# ---------------------------------------------------------------- hands

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer = event.position - _canvas.position
	if event is InputEventMouseMotion:
		_point_at(wall.picture_at(_pointer) if taken < 0 and _pointer.y < GalleryFrame.RAIL.position.y else null)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				_press()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if _reading != null and _pointer.x > 1000.0:
					_reading.scroll(-46.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 46.0)


func _point_at(picture: WallPicture) -> void:
	if picture != null and not picture.open:
		picture = null
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if picture != null else Control.CURSOR_ARROW
	if not page.is_empty():
		wall.look_at_one(picture)
	elif picture != null and picture.id != _wish:
		_rest = 0.0
		_light_up(picture.id)


func _press() -> void:
	if panel.visible:
		panel.hide()
		return
	if taken >= 0:
		selection._sound("card_set", -10.0)
		_put_back()
		return
	var picture := wall.picture_at(_pointer)
	if picture == null or not picture.open:
		return
	selection._sound("dock_open" if page.is_empty() else "card_swish", 0.0 if page.is_empty() else -10.0)
	if page.is_empty():
		open(picture.id)
		return
	for i in things.size():
		if things[i].key == picture.id:
			take(i)
			return


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	var way := Vector2(int(event.keycode == KEY_RIGHT) - int(event.keycode == KEY_LEFT), int(event.keycode == KEY_DOWN) - int(event.keycode == KEY_UP))
	if way != Vector2.ZERO:
		_walk(way)
	elif event.keycode == KEY_F and not event.echo and not shown_id.is_empty():
		selection._favorite(_kind(), shown_id)
		_dress()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and page.is_empty() and not shown_id.is_empty():
		open(shown_id)
	else:
		return
	get_viewport().set_input_as_handled()


func _walk(way: Vector2) -> void:
	if taken >= 0:
		turn(int(way.x))
	elif page.is_empty():
		var here := wall.picture_of(_wish)
		if here != null:
			_pointer = Vector2(800, 880)
			var next := wall.neighbour(here, way)
			_light_up(next.id)
			show_one(next.id)
	elif way.x != 0.0:
		step(int(way.x))
	else:
		var pages := GalleryBook.pages(_actor(), not villains)
		turn_to(pages[posmod(pages.find(page) + int(way.y), pages.size())])


## Esc and the arrow above: the picture in front goes back, then to the wall, then out.
func back() -> void:
	if panel.visible:
		panel.hide()
	elif taken >= 0:
		_put_back()
	elif not page.is_empty() and _from_wall:
		page = ""
		art.forget()
		_hang_all()
	else:
		selection._close_gallery()


func _exit_tree() -> void:
	# Both belong to the stage, which may be gone first.
	if is_instance_valid(wall):
		wall.leave()
		front.free_sheets()
	var session := ReleaseSessionService.lookup(self)
	for path: String in art.leave():
		if session != null:
			session.retire_texture_request(path)
