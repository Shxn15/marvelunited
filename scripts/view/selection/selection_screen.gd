class_name SelectionScreen
extends Control
## The selection of a match over the stage of the menus: the team on the holo table, the opponent in
## the sky, and one band of glass at the foot to choose from. Pulled up, the band is a board with
## everybody, the rules or the places. On the left is always the team, on the right whoever the
## pointer is on. The choices themselves are made in hero_selection.gd; refresh() shows them.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const GEAR := preload("res://assets/gui/glass/gear.png")

enum Board {NONE, ACTORS, RULES, PLACES}

const BAND := Rect2(12, 726, 1236, 162)
const BOARD := Rect2(12, 352, 1576, 536)
## Inside the board, below its upper edge.
const ROOM := Rect2(28, 366, 1544, 508)
const GO := Rect2(1262, 740, 314, 134)
## Where the heroes stand (StageFigure.spot), for teams of two, three and four.
const PLACES := {
	2: [Vector3(0.185, 0.540, 0.766), Vector3(0.430, 0.510, 0.738)],
	3: [Vector3(0.145, 0.500, 0.762), Vector3(0.338, 0.477, 0.737), Vector3(0.523, 0.455, 0.715)],
	4: [Vector3(0.122, 0.475, 0.768), Vector3(0.292, 0.455, 0.744), Vector3(0.455, 0.435, 0.722), Vector3(0.612, 0.415, 0.703)]}
## Over a board they are smaller, but stay where they are across the picture: height and foot.
const ABOVE := [Vector2(0.318, 0.374), Vector2(0.308, 0.362), Vector2(0.298, 0.351), Vector2(0.288, 0.341), Vector2(0.278, 0.332)]
## How many heroes the keys above stand for; one is the Commander mode.
const SIZES := [HeroRoster.COMMANDER, 2, 3, 4]
## Seconds until the opponent is shown again after the pointer has left a hero.
const LEAVE := 0.22
const GROW := 0.28

## The choices (hero_selection.gd) and the stage of all menus.
var selection: Node
var stage: MenuStage
var board := Board.NONE
var band := FaceGrid.new()
var actors := ActorBoard.new()
var rules := RulesBoard.new()
var places := PlacesBoard.new()
var helpers := HelperPart.new()
var go: GoButton
## Who is looked at: "" for nobody.
var looked := ""
## Place -> the hero a phone looks at for it (tv/couch.gd).
var guests := {}
var _wish := ""
var _since := 0.0
var _shade := StageShade.new(0.0, 0.72, 0.40, 0.60)
var _canvas: Control
var _title: Label
var _sizes: Array[Button] = []
var _figures: Array[Button] = []
var _turns: Array[Label] = []
var _foe := Control.new()
var _foe_name: Label
var _change: Button
var _rules_key: Button
var _look := ActorLook.new()
var _look_above := ActorLook.new(true)
var _words := Control.new()
var _pane: GlassPane
var _band_part := Control.new()
var _board_part := Control.new()
var _board_tabs := WordTabs.new(21, 38.0)
var _all: Button
var _all_count: Label
var _star: Button
var _place_search: LineEdit
var _place_count: Label
var _place_key: Button
var _grow: Tween


func setup(p_selection: Node, p_stage: MenuStage) -> void:
	name = "SelectionScreen"
	selection = p_selection
	stage = p_stage
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	add_child(_shade)
	_canvas = Layout.make_canvas(self)
	_build_head()
	_build_right()
	_build_foot()
	_build_board()
	_canvas.add_child(helpers)
	helpers.setup(self, selection)
	hide()


# ---------------------------------------------------------------- what there is

func _build_head() -> void:
	# Below everything else: the figures can be clicked.
	for i in MenuStage.PLACES:
		var figure := Button.new()
		figure.name = "Place%d" % (i + 1)
		figure.focus_mode = Control.FOCUS_NONE
		figure.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			figure.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		_canvas.add_child(figure)
		figure.pressed.connect(func() -> void: selection.take_turn(i))
		figure.mouse_entered.connect(_figure_looked.bind(i))
		figure.mouse_exited.connect(func() -> void: _wish = "")
		figure.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and i < selection._selected.size():
				selection._open_gallery(selection._selected[i]))
		_figures.append(figure)
		var turn := Kit.lettering(_canvas, str(i + 1), Vector2.ZERO, 26)
		Kit.shade(turn)
		_turns.append(turn)
	var back := Glyph.key(_canvas, "back", Rect2(28, 28, 50, 46), "Zurück (Esc)")
	back.pressed.connect(step_back)
	_title = Kit.lettering(_canvas, "DEIN TEAM", Vector2(98, 22), 42)
	Kit.shade(_title)
	for many: int in SIZES:
		var alone := many == HeroRoster.COMMANDER
		var key := LobbyKit.key(_canvas, "1" if alone else str(many), Rect2(0, 29, 48, 44), 29)
		key.name = "Size%d" % many
		key.tooltip_text = "Allein: Commander, ein Held mit vier Helfern" if alone else "%d Helden" % many
		key.pressed.connect(func() -> void: selection._set_count(many))
		_sizes.append(key)


func _build_right() -> void:
	_foe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_foe)
	_foe_name = Kit.lettering(_foe, "", Vector2(0, 586), 66)
	Kit.shade(_foe_name)
	_change = LobbyKit.key(_foe, "WECHSELN", Rect2(1248, 668, 142, 40), 17, null, LobbyKit.CORAL)
	_change.name = "Change"
	_change.tooltip_text = "Anderen Gegner wählen"
	_change.pressed.connect(func() -> void: selection.choose_foe())
	_rules_key = LobbyKit.key(_foe, "STANDARD", Rect2(1404, 668, 142, 40), 17, GEAR)
	_rules_key.name = "Rules"
	_rules_key.tooltip_text = "Schwierigkeit, Zusatzregeln und Orte"
	_rules_key.pressed.connect(open_board.bind(Board.RULES))
	_look.position = Vector2(1140, 346)
	_look_above.position = Vector2(1140, 12)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Control in [_look, _look_above, _words]:
		_canvas.add_child(part)
		part.hide()


func _build_foot() -> void:
	_pane = LobbyKit.pane(_canvas, BAND, LobbyKit.SKY, {"corner": 16.0, "reach": 60.0, "solid": 0.80})
	_band_part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_band_part)
	Glyph.key(_band_part, "search", Rect2(28, 740, 52, 40), "Suchen").pressed.connect(func() -> void:
		open_board(Board.ACTORS)
		actors.search.grab_focus())
	_star = Glyph.key(_band_part, "star", Rect2(28, 786, 52, 40), "Nur Favoriten")
	_star.pressed.connect(func() -> void:
		selection.filters[_kind()].favorites = not selection.filters[_kind()].favorites
		selection.filter_changed(_kind()))
	Glyph.key(_band_part, "dice", Rect2(28, 832, 52, 40), "Zufall (Leertaste)").pressed.connect(_random)
	band.name = "Band"
	band.position = Vector2(94, 740)
	band.size = Vector2(1042, 134)
	band.picture_of = func(id: String) -> Texture2D: return selection._previews.texture("actor", id)
	band.missed = func(ids: Array) -> void: selection._previews.hurry("actor", ids)
	band.starred_of = func(id: String) -> bool: return selection._catalog.is_favorite(_kind(), id)
	band.number_of = func(id: String) -> int: return selection._selected.find(id) + 1 if not selection._choosing_foe else 0
	_band_part.add_child(band)
	band.looked.connect(_on_looked)
	band.chosen.connect(_on_chosen)
	band.inspected.connect(_inspect)
	band.starred.connect(func(id: String) -> void: selection._favorite(_kind(), id))
	_all = LobbyKit.key(_band_part, "", Rect2(1148, 740, 86, 134))
	_all.name = "All"
	_all.tooltip_text = "Alle auf einen Blick"
	LobbyKit.centered(_all, "ALLE", 43, 16, 17, Kit.SOFT, 1)
	_all_count = LobbyKit.centered(_all, "0", 43, 35, 38)
	_all.add_child(Glyph.new("up", Vector2(43, 98)))
	_all.pressed.connect(open_board.bind(Board.ACTORS))
	go = GoButton.new(GO)
	go.name = "Go"
	go.pressed.connect(func() -> void: selection._launch())
	_canvas.add_child(go)


func _build_board() -> void:
	_board_part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_part.position = ROOM.position
	_canvas.add_child(_board_part)
	_board_part.hide()
	Glyph.key(_board_part, "down", Rect2(0, 0, 52, 40), "Zuklappen (Esc)").pressed.connect(close_board)
	_board_tabs.position = Vector2(84, 4)
	_board_part.add_child(_board_tabs)
	_board_tabs.show_words(["REGELN", "ORTE"])
	_board_tabs.picked.connect(func(index: int) -> void: open_board(Board.RULES if index == 0 else Board.PLACES))
	_place_count = Kit.lettering(_board_part, "", Vector2(284, 11), 21, Kit.PAPER, 1)
	_place_search = LobbyKit.field(_board_part, "NAME SUCHEN …", Rect2(ROOM.size.x - 340, 0, 196, 40), 17)
	_place_search.name = "PlaceSearch"
	_place_search.text_changed.connect(func(words: String) -> void: places.refresh(words))
	_place_key = LobbyKit.key(_board_part, "ALLE AN", Rect2(ROOM.size.x - 132, 0, 132, 40), 18)
	_place_key.name = "Reset"
	_place_key.pressed.connect(func() -> void:
		if board == Board.PLACES:
			selection._enable_all_locations()
		else:
			selection.set_challenges({})
		refresh())
	actors.setup(selection, ROOM.size)
	places.setup(selection, ROOM.size - Vector2(0, 56))
	places.position = Vector2(0, 56)
	rules.position = Vector2(0, 58)
	for part: Control in [actors, rules, places]:
		_board_part.add_child(part)
		part.hide()
	# Below the key that closes the board.
	_board_part.move_child(actors, 0)
	actors.looked.connect(_on_looked)
	actors.chosen.connect(_on_chosen)
	actors.inspected.connect(_inspect)
	actors.starred.connect(func(id: String) -> void: selection._favorite(_kind(), id))
	actors.random_wanted.connect(_random)
	rules.told.connect(_tell)
	rules.changed.connect(func(settings: Dictionary) -> void: selection.set_challenges(settings))
	places.looked.connect(_tell_place)


# ---------------------------------------------------------------- what is chosen

func _kind() -> String:
	return "villain" if selection._choosing_foe else "hero"


## Everything as it is chosen now.
func refresh() -> void:
	var foes: bool = selection._choosing_foe
	var team: Array = selection._selected
	_title.text = "DEIN GEGNER" if foes else "COMMANDER" if selection.commander() else "DEIN TEAM"
	_title.reset_size()
	helpers.refresh()
	_title.visible = board == Board.NONE and not helpers.covers()
	helpers.visible = helpers.visible and board == Board.NONE
	for part: Control in [_band_part, _pane, go]:
		part.visible = not helpers.covers() and (board == Board.NONE or part == _pane)
	for i in _sizes.size():
		var key := _sizes[i]
		var on: bool = SIZES[i] == selection._count
		key.position.x = 124.0 + _title.size.x + i * 54.0
		key.visible = _title.visible and not foes
		key.disabled = not selection.size_open(SIZES[i])
		key.add_theme_stylebox_override("normal", GlassKey.make(Color("#ffe9a8"), Color("#ffc22e")) if on else GlassKey.make(GlassKey.LINE, GlassKey.FILL))
		key.add_theme_color_override("font_color", MenuEntry.INK if on else Kit.SOFT)
	var ids: Array = selection.band_of(_kind())
	band.light = LobbyKit.CORAL if foes else LobbyKit.SKY
	band.picked = selection._villain if foes else ""
	if ids != band.ids:
		band.show_ids(ids)
	band.queue_redraw()
	_pane.tune({"light": LobbyKit.CORAL if foes and board != Board.RULES and board != Board.PLACES else LobbyKit.SKY})
	_all_count.text = str(selection.list_of(_kind()).size())
	_all_count.reset_size()
	_all_count.position.x = 43.0 - _all_count.size.x * 0.5
	Glyph.light(_star, selection.filters[_kind()].favorites)
	var villain: Dictionary = selection.opponent()
	_foe_name.text = str(villain.get("name", "")).to_upper()
	_foe_name.add_theme_font_size_override("font_size", TableStyle.fit(_foe_name.text, Kit.Art._type(0), 66, 560.0))
	_foe_name.reset_size()
	_foe_name.position = Vector2(1548.0 - _foe_name.size.x, 656.0 - _foe_name.size.y * 0.86)
	_change.visible = selection.foe_open()
	var words: String = RulesBoard.summary(selection.challenges())
	_rules_key.text = words
	_rules_key.add_theme_font_size_override("font_size", TableStyle.fit(words, Kit.Art._type(0), 17, 96.0))
	var missing: int = selection._count - team.size()
	if selection._launching:
		go.say("LÄDT …", false)
	elif selection.commander() and missing in range(1, HeroRoster.COMMANDER):
		go.say("NOCH 1 HELFER" if missing == 1 else "NOCH %d HELFER" % missing, false)
	elif missing > 0:
		go.say("NOCH 1 HELD" if missing == 1 else "NOCH %d HELDEN" % missing, false)
	else:
		go.say(selection.launch_words(), selection.can_launch())
	match board:
		Board.ACTORS:
			actors.refresh()
		Board.RULES:
			rules.show_settings(selection.challenges().duplicate(true))
		Board.PLACES:
			_place_count.text = PlacesBoard.count(selection)
			places.grid.queue_redraw()
	if not looked.is_empty() and not _known(looked):
		looked = ""
		_wish = ""
	_show_right()
	_set_stage()


func _known(id: String) -> bool:
	return selection.actors(_kind()).has(id)


# ---------------------------------------------------------------- who is looked at

func _on_looked(id: String) -> void:
	# A board keeps the last one, so that nothing blinks between two faces.
	if id.is_empty() and board != Board.NONE:
		return
	_wish = id
	_since = 0.0
	if not id.is_empty():
		look_at_one(id)


func _figure_looked(index: int) -> void:
	if index < selection._selected.size() and not selection._choosing_foe and board in [Board.NONE, Board.ACTORS]:
		_on_looked(selection._selected[index])


## Shows one hero or opponent on the right, and as a projection on the place whose turn it is.
func look_at_one(id: String) -> void:
	if id == looked:
		return
	looked = id
	_show_right()
	_set_stage()


## Phones look at these heroes: place -> hero.
func show_guests(now: Dictionary) -> void:
	if now != guests:
		guests = now
		_set_stage()


func _on_chosen(id: String) -> void:
	if selection._choosing_foe:
		selection._choose_villain(id)
	else:
		selection.pick(id)


func _inspect(id: String) -> void:
	selection._open_gallery(id)


func _random() -> void:
	if selection._choosing_foe:
		selection._choose_random_foe()
	else:
		selection._choose_random()


func _show_right() -> void:
	var foes: bool = selection._choosing_foe
	var id: String = looked if not looked.is_empty() else selection._villain if foes else ""
	var above := board == Board.ACTORS
	if above and id.is_empty() and not selection._selected.is_empty():
		id = selection._selected[0]
	var look := _look_above if above else _look
	var on := not id.is_empty() and board in [Board.NONE, Board.ACTORS] and not helpers.covers()
	(_look if above else _look_above).hide()
	if on and (look.id != id or foes):
		var actor: Dictionary = selection.actors(_kind())[id]
		if foes:
			look.show_foe(actor, selection.team_size())
		else:
			look.show_hero(actor)
	look.visible = on
	_foe.visible = _title.visible and not on
	_words.visible = board in [Board.RULES, Board.PLACES]
	if board == Board.NONE:
		_shade.go(0.0, 0.72, 0.40, 0.60 if not on else 0.66)


## Beside the team while rules or places are open: what one of them does, in a text at most `high`.
func _tell(title: String, text: String, high := 212.0) -> void:
	for child in _words.get_children():
		_words.remove_child(child)
		child.queue_free()
	Kit.shade(Kit.lettering(_words, title, Vector2(1140, 24), 72, Kit.PAPER, 0, 436.0))
	var body: RichTextLabel
	for fs: int in [23, 21, 19, 17, 15]:
		if body != null:
			body.free()
		body = Kit.body(_words, text, 430.0, fs)
		if body.get_content_height() <= high:
			break
	body.position = Vector2(1146, 122)
	body.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	body.add_theme_constant_override("shadow_offset_y", 2)
	body.add_theme_constant_override("shadow_outline_size", 5)


func _tell_place(id: String) -> void:
	var place: Dictionary = selection._db.locations[id]
	_tell(str(place.get("name", id)).to_upper(), str(place.get("end_of_turn", {}).get("text", "")), 158.0)
	var body: RichTextLabel = _words.get_child(-1)
	var y := 122.0 + body.get_content_height() + 16.0
	var start: Array = place.get("start", [])
	for i in int(place.get("slots", 0)):
		var rect := Rect2(1146 + i * 50, y, 42, 42)
		if i < start.size():
			HudSkin.picture(_words, load("res://assets/textures/tokens/%s.svg" % start[i]), rect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			continue
		var slot := Line2D.new()
		slot.width = 2.0
		slot.antialiased = true
		slot.closed = true
		slot.default_color = Color(0.85, 0.95, 1.0, 0.55)
		slot.points = GlassKey.outline(rect.grow(-3), 7.0)
		_words.add_child(slot)


# ---------------------------------------------------------------- the stage

func _set_stage(at_once := false) -> void:
	if not visible:
		return
	var foes: bool = selection._choosing_foe
	var team: Array = selection._selected
	var many: int = selection._count
	var turn: int = selection.turn()
	var above := board != Board.NONE
	var ghost := looked if not foes and board in [Board.NONE, Board.ACTORS] and looked not in team and not helpers.covers() else ""
	for i in MenuStage.PLACES:
		var figure := stage.figures[i]
		_figures[i].visible = i < many
		_turns[i].visible = i < many and not above and not (i == turn and not ghost.is_empty())
		if i >= many:
			stage.show_figure(i, "", StageFigure.Kind.NONE)
			continue
		var spot: Vector3 = helpers.spot(i) if selection.commander() or helpers.covers() else PLACES[many][i]
		if spot == Vector3.ZERO:
			_figures[i].hide()
			stage.show_figure(i, "", StageFigure.Kind.NONE)
			continue
		if above and selection.commander():
			spot = Vector3([0.10, 0.27, 0.40, 0.53, 0.66][i], ABOVE[i].x * (1.0 if i == 0 else 0.74), ABOVE[i].y)
		elif above:
			spot = Vector3(spot.x, ABOVE[i].x, ABOVE[i].y)
		var marked := i == turn and not foes and board in [Board.NONE, Board.ACTORS]
		figure.stand(spot, at_once)
		figure.look(0.36 if foes and not above else 1.0, marked)
		_turns[i].add_theme_color_override("font_color", LobbyKit.GOLD if marked else Kit.PAPER)
		_turns[i].modulate.a = 0.35 if foes else 1.0
		var guest := str(guests.get(i, "")) if not foes and not above else ""
		if not guest.is_empty() and guest not in team:
			stage.show_figure(i, guest, StageFigure.Kind.LOOKED_AT)
		elif marked and not ghost.is_empty() and ghost not in guests.values():
			stage.show_figure(i, ghost, StageFigure.Kind.LOOKED_AT)
		elif i < team.size():
			stage.show_figure(i, team[i], StageFigure.Kind.THERE)
		else:
			stage.show_figure(i, "", StageFigure.Kind.FREE)
	stage.show_foe(looked if foes and not looked.is_empty() else str(selection.opponent().get("id", "")))
	stage.take(&"board" if above else &"opponent" if foes else &"team" if looked.is_empty() else &"looking", at_once)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _wish != looked and _wish.is_empty() and board == Board.NONE:
		_since += delta
		if _since > LEAVE:
			look_at_one("")
	for i in MenuStage.PLACES:
		_turns[i].visible = _turns[i].visible and not selection.commander() and not helpers.covers()
		if not _figures[i].visible:
			continue
		var frame := stage.figures[i].frame()
		_figures[i].position = frame.position * Vector2(1600, 900)
		_figures[i].size = frame.size * Vector2(1600, 900)
		var spot := stage.figures[i].spot
		_turns[i].position = Vector2(spot.x * 1600.0 - _turns[i].size.x * 0.5, spot.z * 900.0 - 4.0)


# ---------------------------------------------------------------- band and board

## Pulls the glass at the foot up and shows this board, or another one if it is up already.
func open_board(next: Board) -> void:
	if selection._launching:
		return
	var before := board
	board = next
	actors.visible = next == Board.ACTORS
	rules.visible = next == Board.RULES
	places.visible = next == Board.PLACES
	_board_tabs.visible = next != Board.ACTORS
	_board_tabs.pick(1 if next == Board.PLACES else 0)
	_place_count.visible = next == Board.PLACES
	_place_search.visible = next == Board.PLACES
	_place_key.visible = next != Board.ACTORS
	_place_key.text = "ALLE AN" if next == Board.PLACES else "ZURÜCKSETZEN"
	match next:
		Board.ACTORS:
			actors.open(_kind())
		Board.RULES:
			var level: int = rules._level()
			_tell(str(RulesBoard.Rules.TITLES[level]).to_upper(), RulesBoard.LEVEL_TEXT[level])
		Board.PLACES:
			_place_search.text = ""
			places.refresh("")
			_tell("ORTE", "Aus diesen Orten wird jede neue Partie ausgelegt. Ein Klick nimmt einen aus dem Spiel.")
	if before == Board.NONE:
		selection._sound("dock_open")
		_pull(true)
	refresh()


func close_board() -> void:
	if board == Board.NONE:
		return
	rules.put_away()
	board = Board.NONE
	looked = ""
	_wish = ""
	_pull(false)
	refresh()


func _pull(up: bool) -> void:
	if _grow != null:
		_grow.kill()
	_band_part.visible = not up
	go.visible = not up
	_board_part.visible = up
	_shade.go(0.0, 0.0 if up else 0.72, 0.40, 0.0 if up else 0.60, 0.62 if up else 0.0)
	var part := _board_part if up else _band_part
	part.modulate.a = 0.0
	go.modulate.a = 0.0
	_pane.tune({"solid": 0.90 if up else 0.80})
	_grow = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var from := Rect2(_pane.position + Vector2.ONE * GlassPane.PAD, _pane.size - Vector2.ONE * GlassPane.PAD * 2.0)
	var to := BOARD if up else BAND
	_grow.tween_method(func(way: float) -> void: _pane.lay(Rect2(from.position.lerp(to.position, way), from.size.lerp(to.size, way))), 0.0, 1.0, GROW)
	_grow.tween_property(part, "modulate:a", 1.0, 0.20).set_delay(0.10)
	_grow.tween_property(go, "modulate:a", 1.0, 0.20).set_delay(0.10)


## Esc and the arrow: first what lies on top, then the board, then the opponent, then the menu.
func step_back() -> void:
	if rules.put_away() or helpers.step_back() or (board == Board.ACTORS and actors.step_back()):
		return
	if board != Board.NONE:
		close_board()
	elif selection._choosing_foe:
		selection._show_hero_page()
	else:
		selection.leave_selection()


## The other page: the team or the opponent.
func turn_page() -> void:
	if board != Board.NONE:
		close_board()
	looked = ""
	_wish = ""
	band.look_at_one("")
	band.show_ids([])
	refresh()
	_band_part.modulate.a = 0.0
	create_tween().tween_property(_band_part, "modulate:a", 1.0, 0.2)


## From the main menu, with its stage still in sight.
func enter() -> void:
	show()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	looked = ""
	_wish = ""
	if board != Board.NONE:
		board = Board.NONE
		_pull(false)
	refresh()


## From the gallery: everything is as it was.
func come_back() -> void:
	show()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey) or not event.pressed or event.echo or selection.covered():
		return
	if event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
		return
	match event.keycode:
		KEY_ESCAPE:
			step_back()
		KEY_F when not looked.is_empty():
			selection._favorite(_kind(), looked)
		KEY_SPACE when board in [Board.NONE, Board.ACTORS]:
			_random()
		KEY_ENTER, KEY_KP_ENTER when board == Board.NONE and not go.disabled:
			selection._launch(helpers.covers())
		_:
			return
	get_viewport().set_input_as_handled()
