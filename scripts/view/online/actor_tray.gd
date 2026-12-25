class_name ActorTray
extends Control
## The list at the foot of the online lobby: all heroes, or all opponents. A click looks at one, so
## that everybody sees it on the stage; the button beside the list or a double click takes it. The
## names, favourites and small pictures are those of the selection screen (HeroRoster).

signal looked(id: String)
signal taken(id: String)

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const BOX := Rect2(12, 512, 1576, 380)
const COLUMNS := 11
const STEP := Vector2(100, 126)
## Teams with a button of their own, the largest ones.
const TEAMS := 4
const SHORT := {"Guardians of the Galaxy": "GUARDIANS", "Spider-Verse": "SPIDER-VERSE"}

var kind := "hero"
var current := ""
var about := ActorAbout.new()
var search: LineEdit
var _selection: Node
var _title: Label
var _chips := Control.new()
var _scroll := ScrollContainer.new()
var _grid := Control.new()
var _nothing: Label
var _tiles := {}
var _team := ""
var _favorites := false
## Hero -> name of the player who has taken it.
var _owners := {}
var _size := 2


## `selection`: the hero selection (hero_selection.gd) with its data, favourites and pictures.
func setup(selection: Node) -> void:
	name = "Tray"
	_selection = selection
	mouse_filter = Control.MOUSE_FILTER_STOP
	position = BOX.position
	size = BOX.size
	pivot_offset = Vector2(size.x * 0.5, size.y)
	var glass := Kit.Backing.new(Vector4.ZERO)
	glass.size = size
	add_child(glass)
	_title = Kit.lettering(self, "WÄHLE DEINEN HELDEN", Vector2(26, 10), 27)
	search = LobbyKit.field(self, "NAME SUCHEN …", Rect2(318, 12, 190, 34), 15)
	search.name = "Search"
	search.text_changed.connect(func(_text: String) -> void: refresh())
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chips)
	_scroll.position = Vector2(18, 54)
	_scroll.size = Vector2(1136, 314)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	HudSkin.scrollbar(_scroll.get_v_scroll_bar())
	add_child(_scroll)
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_grid)
	_nothing = LobbyKit.centered(self, "NIEMAND GEFUNDEN", 568, 180, 26, Kit.MUTED)
	about.position = Vector2(1174, 12)
	add_child(about)
	about.taken.connect(_take)
	hide()


## Shows all of `p_kind` ("hero" or "villain") with `id` on show. `owners` have taken theirs.
func open(p_kind: String, title: String, id: String, owners: Dictionary, team_size: int) -> void:
	kind = p_kind
	current = id
	_owners = owners
	_size = clampi(team_size, 2, 4)
	_title.text = title
	_team = ""
	_favorites = false
	search.text = ""
	show()
	_build_chips()
	refresh()
	_show_current()
	_bring_into_sight.call_deferred()


## Others have taken a hero or given it back.
func update(owners: Dictionary, team_size: int) -> void:
	if owners == _owners and clampi(team_size, 2, 4) == _size:
		return
	_owners = owners
	_size = clampi(team_size, 2, 4)
	for id: String in _tiles:
		_mark(_tiles[id])
	_show_current()


func _actors() -> Dictionary:
	return _selection._db.heroes if kind == "hero" else _selection._db.villains


func _build_chips() -> void:
	for child in _chips.get_children():
		_chips.remove_child(child)
		child.queue_free()
	var entries := [["ALLE", func() -> void: _filter("", false)], ["FAVORITEN", func() -> void: _filter("", true)]]
	if kind == "hero":
		for team: String in _largest_teams():
			entries.append([SHORT.get(team, team.to_upper()), _filter.bind(team, false)])
	entries.append(["ZUFALL", _random])
	var x := 522.0
	for i in entries.size():
		var words: String = entries[i][0]
		var wide := ceilf(Kit.Art._type(0).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x) + 26.0
		var on: bool = (i == 0 and _team.is_empty() and not _favorites) or (i == 1 and _favorites) or (i > 1 and not _team.is_empty() and words == SHORT.get(_team, _team.to_upper()))
		var chip := LobbyKit.key(_chips, words, Rect2(x, 12, wide, 34), 15, null, LobbyKit.SKY if on else Color.TRANSPARENT)
		chip.name = words.capitalize().replace(" ", "")
		chip.pressed.connect(entries[i][1])
		x += wide + 8.0


func _largest_teams() -> Array:
	var counts := {}
	for actor: Dictionary in _actors().values():
		for team: String in RosterCatalog.teams(actor):
			if team != "Nicht zugeordnet":
				counts[team] = int(counts.get(team, 0)) + 1
	var teams := counts.keys()
	teams.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b] if counts[a] != counts[b] else a < b)
	return teams.slice(0, TEAMS)


func _filter(team: String, favorites: bool) -> void:
	_team = team
	_favorites = favorites
	_build_chips.call_deferred()
	refresh()


## The tiles that fit the search, favourites first.
func refresh() -> void:
	var catalog: RosterCatalog = _selection._catalog
	var ids := catalog.sorted_ids(_actors(), kind, search.text, _team, "", _favorites, 2)
	if kind == "hero":
		ids = ids.filter(func(id: String) -> bool: return not _selection._hidden_heroes.has(id))
	for id: String in _tiles.keys():
		if id not in ids:
			_tiles[id].queue_free()
			_tiles.erase(id)
	for i in ids.size():
		var id: String = ids[i]
		if not _tiles.has(id):
			_tiles[id] = _make_tile(id)
		_tiles[id].position = Vector2(6.0 + (i % COLUMNS) * STEP.x, 6.0 + floori(float(i) / COLUMNS) * STEP.y)
		_mark(_tiles[id])
	_grid.custom_minimum_size = Vector2(COLUMNS * STEP.x + 6.0, 6.0 + ceilf(float(ids.size()) / COLUMNS) * STEP.y)
	_nothing.visible = ids.is_empty()


func _make_tile(id: String) -> RosterTile:
	var tile := RosterTile.new(id, str(_actors()[id].name))
	tile.tooltip_text = "Rechtsklick: Favorit"
	tile.chosen.connect(_choose.bind(id))
	tile.meant.connect(func() -> void:
		_choose(id)
		_take())
	tile.starred.connect(func() -> void:
		_selection._catalog.toggle_favorite(kind, id)
		refresh())
	_grid.add_child(tile)
	return tile


func _mark(tile: RosterTile) -> void:
	tile.shown = tile.id == current
	tile.owner_name = _owners.get(tile.id, "") if kind == "hero" else ""
	tile.favorite = _selection._catalog.is_favorite(kind, tile.id)
	tile.z_index = int(tile.shown)
	tile.queue_redraw()


func _choose(id: String) -> void:
	if id == current:
		return
	var before := current
	current = id
	for known: String in [before, id]:
		if _tiles.has(known):
			_mark(_tiles[known])
	_show_current()
	looked.emit(id)


func _random() -> void:
	var free := _tiles.keys().filter(func(id: String) -> bool: return id != current and (kind != "hero" or not _owners.has(id)))
	if not free.is_empty():
		_choose(free.pick_random())
		_bring_into_sight()


func _show_current() -> void:
	about.visible = _actors().has(current)
	if not about.visible:
		return
	if kind == "villain":
		about.show_foe(_actors()[current], _size)
		about.button.say(LobbyButton.Look.GOLD, "DIESEN GEGNER NEHMEN")
		return
	about.show_hero(_actors()[current])
	if _owners.has(current):
		about.button.say(LobbyButton.Look.OFF, "SCHON VERGEBEN")
	else:
		about.button.say(LobbyButton.Look.GREEN, "DIESEN HELDEN NEHMEN")


func _take() -> void:
	if _actors().has(current) and not about.button.disabled:
		taken.emit(current)


func _bring_into_sight() -> void:
	if _tiles.has(current):
		_scroll.scroll_vertical = int(maxf(0.0, _tiles[current].position.y - STEP.y))


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	for tile: RosterTile in _tiles.values():
		if tile.picture == null:
			tile.picture = _selection._previews.texture("actor", tile.id)
			if tile.picture != null:
				tile.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if visible and key != null and key.pressed and not key.echo and key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_take()
