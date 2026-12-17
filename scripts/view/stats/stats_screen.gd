extends Control
## Statistics screen ("Karriere"), opened from the main menu. Header and backdrop
## follow the menu; the pages live in stats_*_page.gd. Esc or ZURÜCK closes it.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Backdrop := preload("res://scripts/view/selection_backdrop.gd")
const Overview := preload("res://scripts/view/stats/stats_overview_page.gd")
const Heroes := preload("res://scripts/view/stats/stats_heroes_page.gd")
const Villains := preload("res://scripts/view/stats/stats_villains_page.gd")
const History := preload("res://scripts/view/stats/stats_history_page.gd")
const Awards := preload("res://scripts/view/stats/stats_awards_page.gd")
const SEEN_PATH := "user://stats_seen.cfg"
const TABS := ["ÜBERSICHT", "HELDEN", "SCHURKEN", "CHRONIK", "ERFOLGE"]
const PAGE := Rect2(40, 96, 1520, 790)

signal closed

var db: ContentDB
var rows: Array = []
var totals: Dictionary = {}
var awards: Array = []
## Achievement ids whose tier rose since the screen was last opened.
var fresh: Array = []
var page_index := -1
var _canvas: Control
var _page: Control
var _tabs: Array[Button] = []


func setup(p_db: ContentDB, history: Array) -> void:
	db = p_db
	rows = MatchStats.normalize(history)
	totals = MatchStats.totals(rows)
	awards = MatchStats.achievements(rows)
	fresh = _new_tiers(awards)
	name = "StatsScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	var backdrop := Backdrop.new()
	add_child(backdrop)
	backdrop.setup()
	var sky := TextureRect.new()
	sky.texture = preload("res://assets/gui/selection/skyline.webp")
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sky.modulate = Color(1, 1, 1, 0.38)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sky)
	_canvas = Layout.make_canvas(self)
	_build_header()
	open_page(0)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func _build_header() -> void:
	Kit.box(_canvas, Rect2(-2, -4, 1604, 80), Color("#040e1eea"), Color(Kit.RIM, 0.55), 0)
	Layout.place(_canvas, preload("res://scripts/view/brand.gd").new(), Rect2(38, 5, 109, 66))
	Layout.make_line(_canvas, Rect2(169, 16, 1, 44), Color(Kit.PALE, 0.35))
	Kit.label(_canvas, "KARRIERE", Rect2(194, 9, 200, 36), 26, Kit.WHITE, Kit.Draft.title)
	Kit.body(_canvas, "Deine Statistiken", Rect2(196, 43, 200, 22), 13)
	for i in TABS.size():
		var b := Kit.button(_canvas, TABS[i], Rect2(400 + i * 162, 14, 154, 49), 18, "flat")
		b.toggle_mode = true
		var index := i
		b.pressed.connect(func(): open_page(index))
		_tabs.append(b)
		if i == 4 and not fresh.is_empty():
			var dot := Kit.label(b, "NEU", Rect2(112, -4, 40, 18), 12, Kit.INK, null, true)
			dot.add_theme_stylebox_override("normal", Kit.Draft.panel(Kit.GOLD, Kit.GOLD, 4))
	var back := Kit.button(_canvas, "ZURÜCK", Rect2(1432, 14, 130, 49), 18)
	back.tooltip_text = "Zurück zum Hauptmenü (Esc)"
	back.pressed.connect(close)


func open_page(index: int, focus := "") -> void:
	if index == page_index and focus.is_empty():
		_tabs[index].button_pressed = true
		return
	page_index = index
	for i in _tabs.size():
		_tabs[i].button_pressed = i == index
		Kit.Draft.style(_tabs[i], 18, "gold" if i == index else "flat")
	if _page != null:
		var old := _page
		var t := old.create_tween().set_parallel()
		t.tween_property(old, "modulate:a", 0.0, 0.12)
		t.tween_property(old, "position:x", old.position.x - 30, 0.12)
		t.chain().tween_callback(old.queue_free)
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.place(_canvas, _page, PAGE)
	match index:
		0: Overview.build(self, _page)
		1: Heroes.build(self, _page, focus)
		2: Villains.build(self, _page, focus)
		3: History.build(self, _page)
		4: Awards.build(self, _page)
	_page.modulate.a = 0.0
	_page.position.x += 30
	var t2 := _page.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t2.tween_property(_page, "modulate:a", 1.0, 0.22)
	t2.tween_property(_page, "position:x", PAGE.position.x, 0.26)
	var session := ReleaseSessionService.lookup(self)
	if session != null and is_inside_tree():
		session.sound("click")


func close() -> void:
	_remember_tiers()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.16)
	t.tween_callback(func():
		closed.emit()
		queue_free())


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func actor_name(id: String) -> String:
	if db.heroes.has(id):
		return str(db.heroes[id].get("name", id))
	return str(db.villains.get(id, {}).get("name", id))


## Villains a player can pick freely (the album), plus any already faced.
func album_villains() -> Array:
	var ids: Array = db.villains.keys().filter(func(id: String) -> bool:
		return not db.villains[id].get("campaign_only", false) or rows.any(func(r: Dictionary) -> bool: return r.villain == id))
	ids.sort_custom(func(a: String, b: String) -> bool: return actor_name(a).nocasecmp_to(actor_name(b)) < 0)
	return ids


# ---------------------------------------------------------------- new achievements

func _new_tiers(list: Array) -> Array:
	var config := ConfigFile.new()
	config.load(SEEN_PATH)
	var result: Array = []
	for a in list:
		if int(a.tier) > int(config.get_value("tiers", str(a.id), 0)):
			result.append(a.id)
	return result


func _remember_tiers() -> void:
	var config := ConfigFile.new()
	for a in awards:
		config.set_value("tiers", str(a.id), int(a.tier))
	if config.save(SEEN_PATH) != OK:
		push_warning("Erfolge konnten nicht gemerkt werden.")
