extends Control
## Rule book in the main-menu style: chapters, an A–Z of terms and the special
## rules of every villain (from its dashboard text), all searchable. Opened from
## the main menu, the pause menu and with F1 during a match. Texts: data/rules.json.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const MenuSky := preload("res://scripts/view/menu/menu_sky.gd")
const PATH := "res://data/rules.json"
const TABS := ["REGELN", "BEGRIFFE", "SCHURKEN"]

var db: ContentDB
var tab := -1
## Entries of the open tab: [{"title", "text"}], filtered by the search.
var entries: Array = []
var selected := 0
var tabs: Array[Button] = []
var search: LineEdit
var _data: Dictionary = {}
var _canvas: Control
var _list: VBoxContainer
var _title: Label
var _text: Label
var _count: Label


static func open(parent: Node, p_db: ContentDB) -> Control:
	var existing := parent.get_node_or_null("RulesScreen") as Control
	if existing != null:
		return existing
	var screen := new()
	screen.db = p_db
	parent.add_child(screen)
	screen._build()
	return screen


static func load_rules() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return parsed if parsed is Dictionary else {}


func _build() -> void:
	name = "RulesScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	_data = load_rules()
	MenuSky.add(self, 0.38)
	_canvas = Layout.make_canvas(self)
	Kit.box(_canvas, Rect2(-2, -4, 1604, 80), Color("#040e1eea"), Color(Kit.RIM, 0.55), 0)
	Layout.place(_canvas, preload("res://scripts/view/brand.gd").new(), Rect2(38, 5, 109, 66))
	Layout.make_line(_canvas, Rect2(169, 16, 1, 44), Color(Kit.PALE, 0.35))
	Kit.label(_canvas, "REGELBUCH", Rect2(194, 9, 240, 36), 26, Kit.WHITE, Kit.Draft.title)
	Kit.body(_canvas, "Regeln, Begriffe, Schurken", Rect2(196, 43, 240, 22), 13)
	for i in TABS.size():
		var b := Kit.button(_canvas, TABS[i], Rect2(440 + i * 170, 14, 160, 49), 18, "flat")
		b.name = "Tab%d" % i
		b.toggle_mode = true
		b.pressed.connect(open_tab.bind(i))
		tabs.append(b)
	search = Layout.make_search_box(_canvas, "Im Regelbuch suchen …", Rect2(980, 17, 430, 44))
	search.name = "Search"
	search.text_changed.connect(func(_q: String) -> void: _fill())
	var back := Kit.button(_canvas, "ZURÜCK", Rect2(1432, 14, 130, 49), 18)
	back.name = "Back"
	back.tooltip_text = "Regelbuch schließen (Esc)"
	back.pressed.connect(close)
	var side := Kit.box(_canvas, Rect2(40, 100, 420, 776), Kit.PANEL, Color(Kit.RIM, 0.55), 16)
	_count = Kit.label(side, "", Rect2(22, 14, 380, 28), 18, Kit.PALE)
	var scroll := Kit.scroll(side, Rect2(12, 52, 396, 712))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var page := Kit.box(_canvas, Rect2(480, 100, 1080, 776), Kit.DEEP, Color(Kit.GOLD, 0.45), 16)
	Kit.heading(page, "", Vector2(32, 26))
	_title = Kit.label(page, "", Rect2(32, 56, 1010, 60), 46, Kit.WHITE, Kit.Draft.title)
	_text = Kit.body(page, "", Rect2(34, 132, 1010, 620), 22, Kit.WHITE)
	open_tab(0)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	search.grab_focus.call_deferred()


func open_tab(index: int) -> void:
	tab = index
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i == index)
		Kit.Draft.style(tabs[i], 18, "gold" if i == index else "flat")
	selected = 0
	_fill()


## All entries of a tab, before the search.
func all_entries(index: int) -> Array:
	match index:
		0:
			return _data.get("chapters", []).map(func(c: Dictionary) -> Dictionary: return {"title": c.title, "text": c.text})
		1:
			var terms: Array = _data.get("terms", []).map(func(t: Dictionary) -> Dictionary: return {"title": t.term, "text": t.text})
			terms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.title).nocasecmp_to(str(b.title)) < 0)
			return terms
		2:
			var result := []
			if db != null:
				for id: String in db.villains:
					var v: Dictionary = db.villains[id]
					if id.begins_with("synthetic_"):
						continue
					var lines: Array = [str(v.get("description", ""))]
					if not str(v.get("setup_text", "")).is_empty():
						lines.append("Aufbau: " + str(v.setup_text))
					var hp: Dictionary = v.get("health", {})
					if hp.has("2"):
						lines.append("Lebenspunkte: %s / %s / %s bei 2 / 3 / 4 Helden." % [hp.get("2"), hp.get("3"), hp.get("4")])
					result.append({"title": str(v.get("name", id)), "text": "\n\n".join(lines.filter(func(l: String) -> bool: return not l.is_empty()))})
			result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.title).nocasecmp_to(str(b.title)) < 0)
			return result
	return []


func _fill() -> void:
	var query := search.text.strip_edges().to_lower()
	entries = all_entries(tab).filter(func(e: Dictionary) -> bool:
		return query.is_empty() or str(e.title).to_lower().contains(query) or str(e.text).to_lower().contains(query))
	for child in _list.get_children():
		child.queue_free()
	_count.text = "%d %s" % [entries.size(), ["KAPITEL", "BEGRIFFE", "SCHURKEN"][tab]]
	for i in entries.size():
		var b := Kit.button(_list, "   " + str(entries[i].title).to_upper(), Rect2(0, 0, 380, 52), 18, "flat")
		b.custom_minimum_size = Vector2(380, 52)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(show_entry.bind(i))
	selected = clampi(selected, 0, maxi(0, entries.size() - 1))
	show_entry(selected)


func show_entry(index: int) -> void:
	selected = index
	for i in _list.get_child_count():
		var b := _list.get_child(i) as Button
		if b != null and not b.is_queued_for_deletion():
			Kit.Draft.style(b, 18, "gold" if i == index else "flat")
	if entries.is_empty():
		_title.text = "NICHTS GEFUNDEN"
		_text.text = "Versuche ein anderes Suchwort."
		return
	_title.text = str(entries[index].title).to_upper()
	_text.text = str(entries[index].text)
	_text.modulate.a = 0.0
	_text.create_tween().tween_property(_text, "modulate:a", 1.0, 0.15)


func close() -> void:
	if is_queued_for_deletion():
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.14)
	t.tween_callback(queue_free)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_F1]:
		get_viewport().set_input_as_handled()
		close()
