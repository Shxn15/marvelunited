extends Control
## The gallery in the style of the main menu, in teal: heroes or villains in a
## card grid, filtered by season on the left, with a spotlight of the pointed
## character. A click opens the detail page with the familiar tabs; its cards
## tilt and shimmer, special cards show their German text.
## The selection (selection_panels.gd) owns the card loader queue and _page.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const MenuSky := preload("res://scripts/view/menu/menu_sky.gd")
const UI := preload("res://scripts/view/match_ui.gd")
const TEAL := Kit.Draft.TEAL
const PANEL := Color("#062a33e8")
const DEEP := Color("#03161ce6")
const COLS := 7
const TILE := Vector2(158, 214)
const STEP := Vector2(164, 258)

## The hero selection (selection_panels.gd).
var selection: Node
var villains := false
## "" shows every season.
var season := ""
## Detail page container while a character is open (also selection._page).
var page: Control
var shown_id := ""
## Built tiles by id (only the rows that were in view so far, see _build_visible).
var tiles: Dictionary = {}
## Ids in the grid with the current kind, season and search, in order.
var shown_ids: Array = []
var season_buttons: Array[Button] = []
var kind_buttons: Array[Button] = []
var _canvas: Control
var _browse: Control
var _detail: Control
var _grid: Control
var _scroll: ScrollContainer
var _status: Label
var _search: LineEdit
var _spot: Control
var _reader: Panel
var _placeholder: Label
var _from_browse := false


func setup(p_selection: Node) -> void:
	selection = p_selection
	name = "GalleryScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	MenuSky.add(self, 0.36, Color(0.72, 1.0, 0.96), 1)
	_canvas = Layout.make_canvas(self)
	_reader = Panel.new()
	UI.panel(_reader)
	_reader.z_index = 80
	_reader.hide()
	add_child(_reader)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func _db() -> ContentDB:
	return selection._db


func _header(parent: Control, title: String, subtitle: String) -> void:
	Kit.box(parent, Rect2(-2, -4, 1604, 80), Color("#021419ee"), Color(TEAL, 0.45), 0)
	Layout.place(parent, preload("res://scripts/view/brand.gd").new(), Rect2(38, 5, 109, 66))
	Layout.make_line(parent, Rect2(169, 16, 1, 44), Color(TEAL, 0.4))
	var t := Kit.label(parent, title, Rect2(194, 9, 560, 36), 26, Kit.WHITE, Kit.Draft.title)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Kit.body(parent, subtitle, Rect2(196, 43, 400, 22), 13, Kit.Draft.TEAL_TEXT)


# ---------------------------------------------------------------- browse

func browse(show_villains := false) -> void:
	villains = show_villains
	if _detail != null:
		_detail.queue_free()
		_detail = null
		page = null
		selection._page = null
		selection._gallery_pending.clear()
	if _browse != null:
		_browse.queue_free()
	_browse = Control.new()
	_browse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.place(_canvas, _browse, Rect2(0, 0, 1600, 900))
	_header(_browse, "GALERIE", "Alle Helden und Schurken mit ihren Karten")
	kind_buttons.clear()
	for i in 2:
		var b := Kit.button(_browse, "", Rect2(600 + i * 200, 14, 190, 49), 18, "teal_flat")
		b.name = "Heroes" if i == 0 else "Villains"
		b.toggle_mode = true
		var villain := i == 1
		b.pressed.connect(func() -> void:
			if villain != villains:
				browse(villain))
		kind_buttons.append(b)
	_search = Layout.make_search_box(_browse, "Suchen …", Rect2(1030, 17, 380, 44))
	_search.text_changed.connect(func(_q: String) -> void: _fill())
	var back := Kit.button(_browse, "ZURÜCK", Rect2(1432, 14, 130, 49), 18, "teal")
	back.name = "Back"
	back.tooltip_text = "Galerie schließen (Esc)"
	back.pressed.connect(close)
	_sidebar()
	var box := Kit.box(_browse, Rect2(350, 100, 1210, 776), DEEP, Color(TEAL, 0.35), 16)
	_status = Kit.label(box, "", Rect2(24, 12, 800, 32), 22, Kit.WHITE)
	_scroll = Kit.scroll(box, Rect2(12, 54, 1190, 712))
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _build_visible())
	_grid = Control.new()
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_grid)
	_fill()
	for i in kind_buttons.size():
		kind_buttons[i].set_pressed_no_signal((i == 1) == villains)
		Kit.Draft.style(kind_buttons[i], 18, "gold" if (i == 1) == villains else "teal_flat")
		kind_buttons[i].text = ("SCHURKEN  %d" if i == 1 else "HELDEN  %d") % _ids(i == 1, "").size()
	_search.grab_focus.call_deferred()


func _sidebar() -> void:
	var side := Kit.box(_browse, Rect2(40, 100, 290, 776), PANEL, Color(TEAL, 0.5), 16)
	Kit.heading(side, "SEASONS", Vector2(22, 18), 240, Kit.WHITE)
	season_buttons.clear()
	var seasons := [""]
	for actor in _actors(villains).values():
		var s := RosterCatalog.season(actor)
		if s not in seasons:
			seasons.append(s)
	seasons.sort_custom(func(a: String, b: String) -> bool: return a.is_empty() or (not b.is_empty() and a < b))
	for i in seasons.size():
		var value: String = seasons[i]
		var b := Kit.button(side, "", Rect2(20, 56 + i * 68, 250, 60), 18, "teal")
		b.name = "Season%d" % i
		b.toggle_mode = true
		Kit.label(b, "ALLE" if value.is_empty() else value.to_upper(), Rect2(18, 6, 160, 30), 24, Kit.WHITE, Kit.Draft.title)
		Kit.body(b, "%d Figuren" % _ids(villains, value).size(), Rect2(19, 34, 160, 20), 12, Kit.Draft.TEAL_TEXT)
		b.set_meta("season", value)
		b.pressed.connect(func() -> void:
			season = value
			_fill())
		season_buttons.append(b)
	if season not in seasons:
		season = ""
	_spot = Control.new()
	_spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.place(side, _spot, Rect2(0, 76 + seasons.size() * 68, 290, 776 - 76 - seasons.size() * 68))


## Spotlight: the character under the pointer, large, with its set and team.
func _spotlight(id: String) -> void:
	if _spot == null or not is_instance_valid(_spot):
		return
	for child in _spot.get_children():
		child.queue_free()
	if id.is_empty():
		return
	var actor: Dictionary = _actors(villains)[id]
	var h := minf(330.0, _spot.size.y - 120.0)
	var w := h * 0.76
	var art := Kit.portrait(_spot, id, Rect2((290 - w) * 0.5, 10, w, h), "selected")
	Kit.appear(art, 0.0, 10)
	Kit.label(_spot, str(actor.name).to_upper(), Rect2(14, 20 + h, 262, 34), 26, Kit.WHITE, Kit.Draft.title, true)
	var lines: Array = [RosterCatalog.expansion(actor)]
	if not villains:
		lines.append(", ".join(RosterCatalog.teams(actor)))
	var info := "\n".join(lines.filter(func(t: String) -> bool: return t != "Nicht zugeordnet"))
	var l := Kit.body(_spot, info, Rect2(14, 56 + h, 262, 48), 13, Kit.Draft.TEAL_TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _actors(villain: bool) -> Dictionary:
	return _db().villains if villain else _db().heroes


## Ids of one kind in one season ("" = all), by name; ignores test and helper entries.
func _ids(villain: bool, in_season: String) -> Array:
	var actors := _actors(villain)
	var ids: Array = actors.keys().filter(func(id: String) -> bool:
		return not id.begins_with("synthetic_") and (in_season.is_empty() or RosterCatalog.season(actors[id]) == in_season))
	ids.sort_custom(func(a: String, b: String) -> bool:
		return str(actors[a].get("name", a)).nocasecmp_to(str(actors[b].get("name", b))) < 0)
	return ids


func _fill() -> void:
	for b in season_buttons:
		var on: bool = str(b.get_meta("season")) == season
		b.set_pressed_no_signal(on)
		Kit.Draft.style(b, 18, "gold" if on else "teal")
		for child in b.get_children():
			if child is Label:
				child.add_theme_color_override("font_color", Kit.INK if on else (Kit.WHITE if child.get_index() == 0 else Kit.Draft.TEAL_TEXT))
	for child in _grid.get_children():
		child.queue_free()
	tiles.clear()
	var query := RosterCatalog.normalize(_search.text.strip_edges())
	var actors := _actors(villains)
	var ids := _ids(villains, season).filter(func(id: String) -> bool:
		return query.is_empty() or RosterCatalog.normalize(str(actors[id].get("name", id))).contains(query) or RosterCatalog.normalize(id).contains(query))
	_status.text = "%d %s · %s" % [ids.size(), "SCHURKEN" if villains else "HELDEN", "ALLE SEASONS" if season.is_empty() else season.to_upper()]
	_grid.custom_minimum_size = Vector2(1170, ceili(ids.size() / float(COLS)) * STEP.y + 10)
	shown_ids = ids
	_scroll.scroll_vertical = 0
	_build_visible()
	_spotlight(ids[0] if not ids.is_empty() else "")


## Builds the tiles of the rows in view plus one row of buffer; tiles stay once built.
## A season with many characters only loads the portraits the player scrolls to.
func _build_visible() -> void:
	if shown_ids.is_empty() or not is_instance_valid(_scroll):
		return
	var top := float(_scroll.scroll_vertical)
	var height := maxf(_scroll.size.y, 712.0)
	var first := maxi(0, floori((top - 10.0) / STEP.y) - 1) * COLS
	var last := mini(shown_ids.size(), (ceili((top + height) / STEP.y) + 1) * COLS)
	var actors := _actors(villains)
	for i in range(first, last):
		var id: String = shown_ids[i]
		if tiles.has(id):
			continue
		var tile := Control.new()
		tile.name = id
		Layout.place(_grid, tile, Rect2(10 + (i % COLS) * STEP.x, 10 + floori(i / float(COLS)) * STEP.y, TILE.x, TILE.y + 34))
		var art := Kit.portrait(tile, id, Rect2(Vector2.ZERO, TILE))
		var name_label := Kit.label(tile, str(actors[id].name).to_upper(), Rect2(-6, TILE.y + 4, TILE.x + 12, 26), 16, Kit.WHITE, null, true)
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		Kit.on_click(tile, open.bind(id, 0, true))
		tile.mouse_entered.connect(func() -> void:
			art.state = "selected"
			art.queue_redraw()
			_spotlight(id))
		tile.mouse_exited.connect(func() -> void:
			art.state = ""
			art.queue_redraw())
		Kit.hover_lift(tile)
		Kit.appear(tile, minf(i - first, 28) * 0.018, 14)
		tiles[id] = tile



# ---------------------------------------------------------------- detail

## Opens one character with its tabs. from_browse: ZURÜCK returns to the grid.
func open(id: String, tab := 0, from_browse := false) -> void:
	var hero := _db().heroes.has(id)
	if not hero and not _db().villains.has(id):
		return
	_from_browse = from_browse
	shown_id = id
	villains = not hero
	if _browse != null:
		_browse.hide()
	if _detail != null:
		_detail.queue_free()
	_reader.hide()
	var actor: Dictionary = _db().heroes[id] if hero else _db().villains[id]
	_detail = Control.new()
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.place(_canvas, _detail, Rect2(0, 0, 1600, 900))
	_header(_detail, str(actor.name).to_upper(), ("HELD" if hero else "SCHURKE") + " · " + RosterCatalog.expansion(actor) + " · " + RosterCatalog.season(actor))
	var back := Kit.button(_detail, "‹  ZURÜCK", Rect2(1432, 14, 130, 49), 18, "teal")
	back.name = "Back"
	back.tooltip_text = "Zurück (Esc)"
	back.pressed.connect(self.back)
	var tabs := ["PROFIL", "KARTEN", "AUSRÜSTUNG"] if hero else ["MASTERPLAN", "GEFAHREN", "DASHBOARD"]
	if hero and actor.has("team_card"):
		tabs.append("TEAMKARTE")
	if not hero and actor.has("members"):
		tabs[1] = "SCHWACHSTELLEN"
	if not hero and actor.has("dashboard_back"):
		tabs.append("AUFBAU")
	var step := 168.0 if tabs.size() == 4 else 210.0
	var buttons: Array[Button] = []
	var group := ButtonGroup.new()
	for i in tabs.size():
		var b := Kit.button(_detail, tabs[i], Rect2(1420 - step * (tabs.size() - i), 14, step - 8, 49), 18, "teal_flat")
		b.name = "Tab%d" % i
		b.toggle_mode = true
		b.button_group = group
		buttons.append(b)
	page = Control.new()
	page.name = "Page"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.place(_detail, page, Rect2(74, 104, 1452, 702))
	selection._page = page
	_placeholder = Kit.label(_detail, "AUSRÜSTUNG FOLGT", Rect2(74, 380, 1452, 60), 46, Color(Kit.WHITE, 0.6), Kit.Draft.title, true)
	var hint := Kit.body(_detail, "Fahre über eine Karte, um sie zu kippen. Spezialkarten zeigen ihren Text auf Deutsch.", Rect2(74, 830, 1452, 26), 15, Kit.Draft.TEAL_TEXT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var show_tab := func(index: int) -> void:
		for j in buttons.size():
			buttons[j].set_pressed_no_signal(j == index)
			Kit.Draft.style(buttons[j], 18, "gold" if j == index else "teal_flat")
		_reader.hide()
		selection._show_page(actor, index, hero)
		_placeholder.visible = page.get_child_count() == 0
		page.modulate.a = 0.0
		page.create_tween().tween_property(page, "modulate:a", 1.0, 0.2)
	for i in buttons.size():
		buttons[i].pressed.connect(show_tab.bind(i))
	show_tab.call(clampi(tab, 0, tabs.size() - 1))
	back.grab_focus.call_deferred()


## Esc and ZURÜCK: from a character back to the grid, otherwise close.
func back() -> void:
	if _detail != null and _from_browse and _browse != null:
		_detail.queue_free()
		_detail = null
		page = null
		selection._page = null
		selection._gallery_pending.clear()
		_reader.hide()
		_browse.show()
		_browse.modulate.a = 0.0
		_browse.create_tween().tween_property(_browse, "modulate:a", 1.0, 0.16)
		return
	close()


func close() -> void:
	selection._close_gallery()


## Reader next to a hovered card (tilt_card.gd): title and German text.
func show_reader(card: Control, on: bool) -> void:
	if not on or str(card.get("text")).is_empty():
		_reader.hide()
		return
	UI.clear(_reader)
	var width := 360.0
	var y := 16.0
	var title := str(card.get("title"))
	if not title.is_empty():
		HudSkin.picture(_reader, HudSkin.art("special_sticker"), Rect2(18, y, 34, 34))
		UI.title(_reader, title.to_upper(), Rect2(60, y, width - 79, 32), 23, UI.GOLD)
		UI.rule(_reader, y + 38, width, UI.GOLD)
		y += 49
	var text := UI.paragraph(_reader, str(card.get("text")), Vector2(21, y), width - 42, 17)
	var bottom := text.position.y + text.size.y
	var explained := preload("res://scripts/view/glossary.gd").lines(str(card.get("text")))
	if not explained.is_empty():
		UI.rule(_reader, bottom + 8, width, TableStyle.MUTED)
		var terms := UI.paragraph(_reader, explained, Vector2(21, bottom + 16), width - 42, 13, TableStyle.MUTED)
		bottom = terms.position.y + terms.size.y
	_reader.size = Vector2(width, bottom + 18)
	var rect := card.get_global_rect()
	var bounds := size
	var pos := Vector2(rect.end.x + 16, rect.position.y + 12)
	if rect.get_center().x > bounds.x * 0.5:
		pos.x = rect.position.x - _reader.size.x - 16
	_reader.position = pos.clamp(Vector2(12, 12), (bounds - _reader.size - Vector2(12, 12)).max(Vector2(12, 12))).round()
	_reader.pivot_offset = _reader.size * 0.5
	UI.reveal(_reader)
