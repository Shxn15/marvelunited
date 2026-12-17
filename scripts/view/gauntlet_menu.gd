extends Control
## Infinity Gauntlet campaign screen: route of four battles, Thanos's glove,
## unlocked power-ups, choice of the next opponent, the team and the start.
## Uses only small portraits and card art; the full 3D assets load in the match.

const Campaign := preload("res://scripts/core/gauntlet.gd")
const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Backdrop := preload("res://scripts/view/selection_backdrop.gd")
const Parts := preload("res://scripts/view/menu/gauntlet_parts.gd")
const Confirm := preload("res://scripts/view/menu/menu_confirm.gd")

var db: ContentDB
var state: Dictionary
var team: Array
var pool: Array
var candidates: Array
## The finale has a fixed opponent (Thanos).
var locked := false
var choice := ""
var begin: Button
var use_pool: Button
var _begin_title: Label
var _start: Callable
var _choose_team: Callable
var _canvas: Control
var _foe: Control
var _strip: HBoxContainer
var _route: Control


## start(team) launches the match; choose_team() opens the hero selection.
func setup(content: ContentDB, progress: Dictionary, selected: Array, regular: Array, start: Callable, choose_team := Callable()) -> void:
	db = content
	state = progress
	team = selected
	pool = regular
	_start = start
	_choose_team = choose_team
	candidates = Campaign.candidates(db, state)
	var previous: Array = state.get("opponents", [])
	locked = previous.size() == 3
	choice = candidates[0]
	name = "GauntletMenu"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	var backdrop := Backdrop.new()
	add_child(backdrop)
	backdrop.setup()
	var tint := ColorRect.new()
	tint.color = Color("#2a061866")
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(tint)
	_canvas = Layout.make_canvas(self)
	_header(previous)
	_route = Parts.route(_canvas, Rect2(40, 92, 1520, 170), db, previous, choice)
	var gems := {}
	var data: Dictionary = db._load_json("res://data/gauntlet.json")
	for gem in data.stones:
		gems[gem.id] = gem
	Parts.glove(_canvas, Rect2(40, 278, 470, 330), gems, state.get("stones", []))
	Parts.powers(_canvas, Rect2(40, 622, 470, 160), data.powers, state.get("unlocked", []))
	_foe = Control.new()
	_foe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.place(_canvas, _foe, Rect2(530, 278, 540, 504))
	_opponents()
	Parts.rules(_canvas, Rect2(1090, 278, 470, 340), locked)
	_team_box()
	_footer(previous)
	_select(choice)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func _header(previous: Array) -> void:
	Kit.box(_canvas, Rect2(-2, -4, 1604, 80), Color("#12040bee"), Color(Kit.SCARLET, 0.45), 0)
	Layout.place(_canvas, preload("res://scripts/view/brand.gd").new(), Rect2(38, 5, 109, 66))
	Layout.make_line(_canvas, Rect2(169, 16, 1, 44), Color(Kit.PALE, 0.35))
	Kit.label(_canvas, "THE INFINITY GAUNTLET", Rect2(194, 9, 520, 36), 30, Kit.GOLD, Kit.Draft.title)
	var where := "Finale gegen Thanos" if locked else "Kampf %d von 4" % (previous.size() + 1)
	Kit.body(_canvas, "Kampagne · " + where, Rect2(196, 45, 400, 22), 13)
	var back := Kit.button(_canvas, "ZURÜCK", Rect2(1432, 14, 130, 49), 18)
	back.tooltip_text = "Zurück (Esc)"
	back.pressed.connect(close)


## Large portrait of the chosen opponent and the strip of possible opponents.
func _opponents() -> void:
	var box := Kit.box(_foe, Rect2(0, 0, 540, 504), Kit.PANEL, Color(Kit.GOLD, 0.45), 14)
	Kit.heading(box, "FINALE · DER LETZTE GEGNER" if locked else "WÄHLE DEINEN NÄCHSTEN GEGNER", Vector2(20, 14), 480)
	if locked:
		Kit.body(box, "Nach drei Kämpfen stellt sich Thanos selbst. Er bringt alle Steine mit, die er gesammelt hat.", Rect2(22, 440, 496, 50), 14)
		return
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	Layout.place(box, scroll, Rect2(16, 398, 508, 100))
	_strip = HBoxContainer.new()
	_strip.add_theme_constant_override("separation", 6)
	scroll.add_child(_strip)
	for id in candidates:
		var tile := Control.new()
		tile.custom_minimum_size = Vector2(58, 78)
		tile.set_meta("id", id)
		var p := Kit.portrait(tile, id, Rect2(0, 0, 58, 78))
		tile.set_meta("portrait", p)
		tile.tooltip_text = str(db.villains[id].name) + ("  · Kind des Thanos" if Campaign.CHILDREN.has(id) else "")
		if Campaign.CHILDREN.has(id):
			Kit.icon(tile, "star", Rect2(36, 2, 20, 20), Kit.GOLD)
		var pick: String = id
		Kit.on_click(tile, func(): _select(pick))
		_strip.add_child(tile)


func _select(id: String) -> void:
	choice = id
	if _strip != null:
		for tile in _strip.get_children():
			var p = tile.get_meta("portrait")
			p.state = "selected" if tile.get_meta("id") == id else ""
			p.queue_redraw()
	var box: Control = _foe.get_child(0)
	for child in box.get_children():
		if child.has_meta("detail"):
			child.queue_free()
	var v: Dictionary = db.villains[id]
	var art := Kit.portrait(box, id, Rect2(20, 52, 210, 290))
	art.set_meta("detail", true)
	art.modulate.a = 0.0
	var fade := art.create_tween().set_parallel()
	fade.tween_property(art, "modulate:a", 1.0, 0.25)
	fade.tween_property(art, "position:x", 20.0, 0.3).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var name_label := Kit.label(box, str(v.name).to_upper(), Rect2(246, 52, 276, 80), 34, Kit.WHITE, Kit.Draft.title)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.set_meta("detail", true)
	var kicker := "KIND DES THANOS" if Campaign.CHILDREN.has(id) else ("THANOS" if locked else str(v.get("expansion", "SCHURKE")).to_upper())
	var tag := Kit.label(box, kicker, Rect2(248, 134, 276, 22), 15, Kit.GOLD)
	tag.set_meta("detail", true)
	var text := Kit.body(box, str(v.get("description", "")), Rect2(248, 160, 274, 140), 14, Kit.WHITE)
	text.set_meta("detail", true)
	var bam := Kit.body(box, "BAM!  " + str(v.get("bam", {}).get("text", "")), Rect2(248, 300, 274, 90), 13)
	bam.set_meta("detail", true)
	var line: Control = _route
	if line != null and not locked:
		# Show the choice on the route as well.
		line.queue_free()
		_route = Parts.route(_canvas, Rect2(40, 92, 1520, 170), db, state.get("opponents", []), id)
		_canvas.move_child(_route, 1)


func _team_box() -> void:
	var box := Kit.box(_canvas, Rect2(1090, 632, 470, 150), Kit.DEEP, Color(Kit.RIM, 0.6), 14)
	Kit.heading(box, "DEIN TEAM", Vector2(20, 14))
	if team.size() < 2:
		Kit.body(box, "Noch kein Team. Wähle zwei bis vier Helden; vor jedem Kampf darf es sich ändern.", Rect2(22, 46, 260, 80), 14, Kit.WHITE)
	else:
		for i in team.size():
			var p := Kit.portrait(box, team[i], Rect2(22 + i * 64, 46, 56, 76))
			p.tooltip_text = str(db.heroes.get(team[i], {}).get("name", team[i]))
			p.mouse_filter = Control.MOUSE_FILTER_PASS
			Kit.appear(p, 0.3 + i * 0.06, 8)
	var change := Kit.button(box, "TEAM WÄHLEN" if team.size() < 2 else "TEAM ÄNDERN", Rect2(296, 60, 156, 48), 16, "gold" if team.size() < 2 else "")
	change.pressed.connect(func():
		if _choose_team.is_valid():
			_choose_team.call()
		queue_free())


func _footer(previous: Array) -> void:
	Kit.box(_canvas, Rect2(-2, 800, 1604, 101), Color("#12040bf2"), Color(Kit.SCARLET, 0.45), 0)
	if not locked:
		use_pool = Kit.button(_canvas, "ORTE: GAUNTLET-ORTE", Rect2(40, 826, 300, 52), 16, "ruby")
		use_pool.toggle_mode = true
		use_pool.tooltip_text = "Umschalten: die sechs blauen Gauntlet-Orte oder dein eigener Orts-Pool aus der Schurkenauswahl."
		use_pool.toggled.connect(func(on: bool): use_pool.text = "ORTE: EIGENER POOL" if on else "ORTE: GAUNTLET-ORTE")
	else:
		Kit.label(_canvas, "FINALE · SECHS GOLDENE ORTE", Rect2(40, 836, 420, 32), 20, Kit.GOLD)
	if not state.is_empty():
		var new_run := Kit.button(_canvas, "NEUE KAMPAGNE", Rect2(360, 826, 220, 52), 16, "ruby")
		new_run.pressed.connect(func():
			Confirm.ask(self, "NEUE KAMPAGNE?", "Der bisherige Fortschritt (Steine und Power-ups) wird ersetzt, sobald die erste neue Partie beginnt.", "NEU BEGINNEN", func():
				var next: Control = get_script().new()
				get_parent().add_child(next)
				next.setup(db, {}, team, pool, _start, _choose_team)
				queue_free()))
	var hint := "Wähle zuerst ein Team." if team.size() < 2 else ("Thanos wartet." if locked else "Bereit für Kampf %d." % (previous.size() + 1))
	Kit.label(_canvas, hint, Rect2(700, 838, 480, 30), 20, Kit.PALE).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	begin = Kit.button(_canvas, "", Rect2(1200, 818, 360, 70), 30, "ruby")
	_begin_title = Kit.label(begin, "FINALE STARTEN" if locked else "KAMPF %d STARTEN" % (previous.size() + 1), Rect2(26, 12, 290, 44), 32, Kit.WHITE, Kit.Draft.title)
	begin.draw.connect(func() -> void:
		begin.draw_polyline(PackedVector2Array([Vector2(318, 24), Vector2(332, 35), Vector2(318, 46)]), Kit.WHITE, 5, true))
	begin.disabled = team.size() < 2
	if not begin.disabled:
		begin.pivot_offset = begin.size * 0.5
		var pulse := begin.create_tween().set_loops()
		pulse.tween_property(begin, "scale", Vector2.ONE * 1.03, 0.8).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(begin, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_SINE)
	begin.pressed.connect(_launch)


func _launch() -> void:
	if begin.disabled:
		return
	var own: Array = pool if use_pool != null and use_pool.button_pressed else []
	if Campaign.configure(db, state, choice, own):
		begin.disabled = true
		_begin_title.text = "LÄDT …"
		_start.call(team.duplicate())


func close() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.15)
	t.tween_callback(queue_free)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not has_node("MenuConfirm"):
		get_viewport().set_input_as_handled()
		close()
