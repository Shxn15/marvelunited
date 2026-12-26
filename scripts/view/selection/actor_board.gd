class_name ActorBoard
extends Control
## All heroes or all opponents at once, on the board of the selection: search, favourites, a random
## one, the largest teams, everything else behind FILTER. Its faces are those of `grid`.

signal looked(id: String)
signal chosen(id: String)
signal inspected(id: String)
signal starred(id: String)
signal random_wanted

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const TEAMS := 5

var kind := "hero"
var grid := FaceGrid.new()
var search: LineEdit
## Heroes are hidden or shown again instead of chosen.
var hiding := false
var everybody_back: Button
var _selection: Node
var _tabs := WordTabs.new(21, 38.0)
var _tags: Array = []
var _star: Button
var _dice: Button
var _filter_key: Button
var _nobody: Label
var _hint: Label
var _panel := FilterPanel.new()


func setup(selection: Node, room: Vector2) -> void:
	name = "ActorBoard"
	_selection = selection
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = room
	_star = Glyph.key(self, "star", Rect2(62, 0, 52, 40), "Nur Favoriten")
	_dice = Glyph.key(self, "dice", Rect2(124, 0, 52, 40), "Zufall (Leertaste)")
	search = LobbyKit.field(self, "NAME SUCHEN …", Rect2(186, 0, 196, 40), 17)
	search.name = "Search"
	_tabs.position = Vector2(410, 4)
	add_child(_tabs)
	_filter_key = LobbyKit.key(self, "       FILTER", Rect2(room.x - 126, 0, 126, 40), 19)
	_filter_key.name = "Filter"
	_hint = Kit.lettering(self, "EIN KLICK BLENDET EINEN HELDEN AUS ODER WIEDER EIN", Vector2(410, 10), 21, LobbyKit.GOLD, 1)
	everybody_back = LobbyKit.key(self, "ALLE EINBLENDEN", Rect2(room.x - 322, 0, 184, 40), 17)
	everybody_back.name = "EverybodyBack"
	everybody_back.pressed.connect(func() -> void: _selection._show_all_heroes())
	_filter_key.add_child(Glyph.new("filter", Vector2(26, 20)))
	grid.name = "Grid"
	grid.zoom = 0.80
	grid.calm = 0.80
	grid.dimmed = 0.72
	grid.position = Vector2(0, 54)
	add_child(grid)
	_nobody = LobbyKit.centered(self, "NIEMAND GEFUNDEN", room.x * 0.5, 220, 30, Kit.MUTED)
	_panel.position = Vector2(room.x - FilterPanel.WIDE, 48)
	add_child(_panel)
	_star.pressed.connect(func() -> void:
		filter().favorites = not filter().favorites
		_selection.filter_changed(kind))
	_dice.pressed.connect(func() -> void: random_wanted.emit())
	search.text_changed.connect(func(words: String) -> void:
		filter().query = words
		_selection.filter_changed(kind))
	_tabs.picked.connect(_on_tab)
	_filter_key.pressed.connect(func() -> void:
		if hiding:
			hide_heroes(false)
		elif _panel.visible:
			_panel.hide()
		else:
			_panel.open(filter(), _actors().values(), kind == "hero", kind == "hero"))
	_panel.changed.connect(func() -> void: _selection.filter_changed(kind))
	_panel.hiding_wanted.connect(hide_heroes.bind(true))
	grid.looked.connect(func(id: String) -> void: looked.emit(id))
	grid.chosen.connect(_choose)
	grid.inspected.connect(func(id: String) -> void: inspected.emit(id))
	grid.starred.connect(func(id: String) -> void: starred.emit(id))
	grid.picture_of = func(id: String) -> Texture2D: return _selection._previews.texture("actor", id)
	grid.missed = func(ids: Array) -> void: _selection._previews.hurry("actor", ids)
	grid.starred_of = func(id: String) -> bool: return _selection._catalog.is_favorite(kind, id)


func filter() -> RosterFilter:
	return _selection.filters[kind]


func _actors() -> Dictionary:
	return _selection.actors(kind)


func open(p_kind: String) -> void:
	kind = p_kind
	hiding = false
	_panel.hide()
	search.text = filter().query
	_tags = RosterCatalog.largest(_actors().values().filter(func(actor: Dictionary) -> bool: return not actor.get("campaign_only", false)), kind != "hero").slice(0, TEAMS)
	_tabs.show_words(["ALLE"] + _tags.map(RosterCatalog.short), 0, size.x - 126.0 - 430.0)
	refresh()


## The list, the turns and the favourites as they are now.
func refresh() -> void:
	var now := filter()
	var tag := now.team if kind == "hero" else now.pack
	_tabs.pick(0 if now.team.is_empty() and now.pack.is_empty() else _tags.find(tag) + 1 if tag in _tags else -1)
	Glyph.light(_star, now.favorites)
	_filter_key.text = "FERTIG" if hiding else "       FILTER"
	(_filter_key.get_child(-1) as Control).visible = not hiding
	Glyph.light(_filter_key, now.order > 0 or not now.season.is_empty() or (not tag.is_empty() and tag not in _tags) or (kind == "hero" and not now.pack.is_empty()))
	for part: Control in [_star, _dice, _tabs]:
		part.visible = not hiding
	_hint.visible = hiding
	everybody_back.visible = hiding
	everybody_back.disabled = _selection._hidden_heroes.is_empty()
	grid.light = LobbyKit.SKY if kind == "hero" else LobbyKit.CORAL
	grid.number_of = func(id: String) -> int: return _selection._selected.find(id) + 1 if kind == "hero" and not hiding else 0
	grid.off_of = func(id: String) -> bool: return hiding and _selection._hidden_heroes.has(id)
	grid.with_signs = not hiding
	grid.picked = _selection._villain if kind != "hero" else ""
	grid.show_ids(_selection.everybody() if hiding else _selection.list_of(kind))
	grid.fit_board(size - Vector2(0, 54), 71.0 / 85.0, 118.0)
	_nobody.visible = grid.ids.is_empty()


func hide_heroes(on: bool) -> void:
	hiding = on
	_panel.hide()
	refresh()


func _choose(id: String) -> void:
	if hiding:
		_selection._set_hero_visible(_selection._hidden_heroes.has(id), id)
	else:
		chosen.emit(id)


func _on_tab(index: int) -> void:
	var now := filter()
	now.team = ""
	now.pack = ""
	if index > 0 and kind == "hero":
		now.team = _tags[index - 1]
	elif index > 0:
		now.pack = _tags[index - 1]
	_selection.filter_changed(kind)


## Esc: closes what lies over the faces. False if there was nothing.
func step_back() -> bool:
	if _panel.visible:
		_panel.hide()
	elif hiding:
		hide_heroes(false)
	else:
		return false
	return true
