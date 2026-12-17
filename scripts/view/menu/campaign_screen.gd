extends Control
## Campaigns: OFFIZIELL (Infinity Gauntlet, Sinister Six) and INOFFIZIELL
## (still empty). Opened from the main menu; Esc or ZURÜCK closes it.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Backdrop := preload("res://scripts/view/selection_backdrop.gd")
const Campaign := preload("res://scripts/core/gauntlet.gd")
const TABS := ["OFFIZIELL", "INOFFIZIELL"]

var menu: Control
var _canvas: Control
var _page: Control
var _tabs: Array[Button] = []


func setup(p_menu: Control) -> void:
	menu = p_menu
	name = "CampaignScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := Backdrop.new()
	add_child(backdrop)
	backdrop.setup()
	var sky := TextureRect.new()
	sky.texture = preload("res://assets/gui/selection/skyline.webp")
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sky.modulate = Color(1, 1, 1, 0.45)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sky)
	_canvas = Layout.make_canvas(self)
	Kit.box(_canvas, Rect2(-2, -4, 1604, 80), Color("#040e1eea"), Color(Kit.RIM, 0.55), 0)
	Layout.place(_canvas, preload("res://scripts/view/brand.gd").new(), Rect2(38, 5, 109, 66))
	Layout.make_line(_canvas, Rect2(169, 16, 1, 44), Color(Kit.PALE, 0.35))
	Kit.label(_canvas, "KAMPAGNEN", Rect2(194, 9, 240, 36), 26, Kit.WHITE, Kit.Draft.title)
	Kit.body(_canvas, "Mehrere Partien, ein Ziel", Rect2(196, 43, 240, 22), 13)
	for i in TABS.size():
		var b := Kit.button(_canvas, TABS[i], Rect2(470 + i * 190, 14, 180, 49), 18, "flat")
		var index := i
		b.pressed.connect(func(): open_tab(index))
		_tabs.append(b)
	var back := Kit.button(_canvas, "ZURÜCK", Rect2(1432, 14, 130, 49), 18)
	back.tooltip_text = "Zurück zum Hauptmenü (Esc)"
	back.pressed.connect(close)
	open_tab(0)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.22)


func open_tab(index: int) -> void:
	for i in _tabs.size():
		Kit.Draft.style(_tabs[i], 18, "gold" if i == index else "flat")
	if _page != null:
		_page.queue_free()
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.place(_canvas, _page, Rect2(40, 100, 1520, 780))
	if index == 0:
		_official()
	else:
		_unofficial()


func _official() -> void:
	Kit.heading(_page, "OFFIZIELLE KAMPAGNEN", Vector2(0, 0), 500)
	Kit.body(_page, "Aus den offiziellen Erweiterungen. Wählt eine Kampagne und stellt euer Team zusammen.", Rect2(28, 32, 900, 24), 15)
	var state := Campaign.load_point()
	var progress := "Noch nicht begonnen" if state.is_empty() else ("Kampf %d von 4 · Thanos hat %d / 6 Steine" % [state.opponents.size() + 1, state.stones.size()] if state.opponents.size() < 3 else "Bereit fürs Finale gegen Thanos")
	_card(Rect2(0, 76, 748, 690), "thanos", "THE INFINITY GAUNTLET", "KAMPAGNE · 4 KÄMPFE",
		"Drei Kämpfe gegen Schurken eurer Wahl, dann das Finale gegen Thanos. Haltet ihn davon ab, alle sechs Infinity-Steine zu sammeln, und schaltet unterwegs Power-ups frei.",
		progress, "WEITERKÄMPFEN" if not state.is_empty() else "KAMPAGNE STARTEN", menu.open_gauntlet, 0.05, _stones(state),
		[["skull", "4 Kämpfe", "3 freie Gegner, dann Thanos"], ["streak", "6 Steine", "Thanos darf nicht alle bekommen"], ["hero", "7 Power-ups", "für Aktionen und Missionen"]])
	_card(Rect2(772, 76, 748, 690), "sinister_six", "RETURN OF THE SINISTER SIX", "SONDERMODUS · 1 PARTIE",
		"Alle sechs Gegner gleichzeitig: 16 Masterpläne, sechs Schwachstellen und keine Missionen. Besiegt jedes Mitglied, bevor sie die Stadt übernehmen.",
		"Team wählen und direkt loslegen", "TEAM WÄHLEN", menu.play_sinister_six, 0.12, null,
		[["skull", "6 Gegner", "alle gleichzeitig auf dem Brett"], ["matches", "16 Masterpläne", "ein gemeinsamer Stapel"], ["rate", "6 Schwachstellen", "statt Missionen"]])


func _card(rect: Rect2, art: String, title: String, kicker: String, text: String, progress: String, action: String, run: Callable, delay: float, extra: Control, facts: Array) -> void:
	var card := Kit.box(_page, rect, Kit.PANEL, Color(Kit.GOLD, 0.45), 16)
	var picture := Kit.portrait(card, art, Rect2(24, 24, 300, 400))
	picture.pivot_offset = picture.size * 0.5
	Kit.label(card, kicker, Rect2(350, 28, 380, 24), 16, Kit.GOLD)
	var heading := Kit.label(card, title, Rect2(348, 50, 380, 90), 38, Kit.WHITE, Kit.Draft.title)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Kit.body(card, text, Rect2(350, 150, 372, 160), 16, Kit.WHITE)
	Kit.label(card, progress.to_upper(), Rect2(350, 330, 380, 26), 17, Kit.PALE)
	if extra != null:
		Layout.place(card, extra, Rect2(350, 364, 372, 56))
	var w := (700.0 - 2 * 12) / 3.0
	for i in facts.size():
		var f: Array = facts[i]
		var chip := Kit.box(card, Rect2(24 + i * (w + 12), 448, w, 128), Kit.DEEP, Color(Kit.RIM, 0.6), 10)
		Kit.icon(chip, f[0], Rect2(16, 18, 44, 44))
		Kit.label(chip, f[1].to_upper(), Rect2(70, 16, w - 80, 30), 22, Kit.WHITE, Kit.Draft.title)
		Kit.body(chip, f[2], Rect2(16, 70, w - 28, 48), 13)
		Kit.appear(chip, delay + 0.2 + i * 0.06, 10)
	var go := Kit.button(card, action, Rect2(24, 600, 700, 66), 26, "ruby")
	go.pressed.connect(run)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.mouse_entered.connect(func(): picture.create_tween().tween_property(picture, "scale", Vector2.ONE * 1.03, 0.2))
	card.mouse_exited.connect(func(): picture.create_tween().tween_property(picture, "scale", Vector2.ONE, 0.2))
	Kit.appear(card, delay, 26)


## The six stones; the ones Thanos holds are lit.
func _stones(state: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var held: Array = state.get("stones", [])
	for id in ["stone_soul", "stone_reality", "stone_space", "stone_power", "stone_mind", "stone_time"]:
		var tex := TextureRect.new()
		tex.texture = load("res://assets/textures/gauntlet/%s.webp" % id)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.custom_minimum_size = Vector2(54, 54)
		tex.modulate = Color.WHITE if held.has(id) else Color(0.3, 0.36, 0.48, 0.7)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tex)
	return row


func _unofficial() -> void:
	Kit.heading(_page, "INOFFIZIELLE KAMPAGNEN", Vector2(0, 0), 500)
	var box := Kit.box(_page, Rect2(0, 76, 1520, 400), Kit.PANEL, Color(Kit.RIM, 0.7), 16)
	Kit.icon(box, "lock", Rect2(700, 70, 120, 120))
	Kit.label(box, "NOCH KEINE INOFFIZIELLEN KAMPAGNEN", Rect2(0, 214, 1520, 50), 38, Kit.WHITE, Kit.Draft.title, true)
	Kit.body(box, "Fan- und eigene Kampagnen erscheinen hier, sobald es welche gibt.", Rect2(360, 270, 800, 30), 16).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Kit.appear(box, 0.05)


func close() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.15)
	t.tween_callback(queue_free)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
