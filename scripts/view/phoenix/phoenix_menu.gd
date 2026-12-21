extends Control
## Phoenix Five campaign screen: route of five battles, choice of the next villain, the
## BAM! powers inherited so far, the heroes not available yet, the team and the start.
## Progress and rules between matches: scripts/core/phoenix_campaign.gd.

const Campaign := preload("res://scripts/core/phoenix_campaign.gd")
const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Backdrop := preload("res://scripts/view/selection_backdrop.gd")
const Parts := preload("res://scripts/view/menu/gauntlet_parts.gd")
const Confirm := preload("res://scripts/view/menu/menu_confirm.gd")
const RULES := [
	"Wählt vor jedem Kampf den nächsten Gegner, das Team und die Orte neu. Nach dem fünften Sieg ist die Kampagne gewonnen, eine Niederlage beendet sie.",
	"Hope trainieren: Eine Bewegung und ein Angriff im selben Zug legen ein Markerpaar auf die Mission. Drei Paare erfüllen sie.",
	"Pro besiegtem Schurken hat der nächste 1 Leben mehr, und eine Bedrohung wird durch die Phoenix Force ersetzt.",
	"Die BAM!-Effekte aller Besiegten kommen dazu, zuletzt Besiegte zuerst.",
]

var db: ContentDB
var state: Dictionary
var team: Array
var pool: Array
var candidates: Array
var choice := ""
var begin: Button
var _start: Callable
var _choose_team: Callable
var _canvas: Control
var _foe: Control
var _powers: Control
var _route: Control
var _tiles: Array[Control] = []


## start(team) launches the match; choose_team(blocked heroes) opens the hero selection.
func setup(content: ContentDB, progress: Dictionary, selected: Array, locations: Array, start: Callable, choose_team: Callable) -> void:
	db = content
	state = progress
	pool = locations
	_start = start
	_choose_team = choose_team
	team = selected if Campaign.allowed(db, state, selected) else []
	candidates = Campaign.candidates(db, state)
	name = "PhoenixMenu"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	var backdrop := Backdrop.new()
	add_child(backdrop)
	backdrop.setup()
	var tint := ColorRect.new()
	tint.color = Color("#4a180066")
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(tint)
	_canvas = Layout.make_canvas(self)
	_header()
	_powers = _holder(Rect2(40, 278, 470, 504))
	_foe = _holder(Rect2(530, 278, 540, 504))
	Parts.steps(_canvas, Rect2(1090, 278, 470, 340), RULES)
	_opponents()
	_team_box()
	_footer()
	select(candidates[0])
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func _holder(rect: Rect2) -> Control:
	var node := Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.place(_canvas, node, rect)
	return node


func _header() -> void:
	Kit.box(_canvas, Rect2(-2, -4, 1604, 80), Color("#12040bee"), Color(Kit.SCARLET, 0.45), 0)
	Layout.place(_canvas, preload("res://scripts/view/brand.gd").new(), Rect2(38, 5, 109, 66))
	Layout.make_line(_canvas, Rect2(169, 16, 1, 44), Color(Kit.PALE, 0.35))
	Kit.label(_canvas, "PHOENIX FIVE", Rect2(194, 9, 520, 36), 30, Kit.GOLD, Kit.Draft.title)
	Kit.body(_canvas, "Kampagne · Kampf %d von 5" % (Campaign.defeated(state).size() + 1), Rect2(196, 45, 400, 22), 13)
	var back := Kit.button(_canvas, "ZURÜCK", Rect2(1432, 14, 130, 49), 18)
	back.tooltip_text = "Zurück (Esc)"
	back.pressed.connect(close)


## The villains still to be fought, large enough to compare them at a glance.
func _opponents() -> void:
	var box := Kit.box(_foe, Rect2(0, 0, 540, 504), Kit.PANEL, Color(Kit.GOLD, 0.45), 14)
	Kit.heading(box, "WÄHLT DEN NÄCHSTEN GEGNER" if candidates.size() > 1 else "DER LETZTE GEGNER", Vector2(20, 14), 480)
	for i in candidates.size():
		var tile := Kit.portrait(box, candidates[i], Rect2(20 + i * 101, 366, 93, 124))
		tile.tooltip_text = str(db.villains[candidates[i]].name)
		tile.set_meta("id", candidates[i])
		Kit.on_click(tile, select.bind(candidates[i]))
		_tiles.append(tile)


func select(id: String) -> void:
	choice = id
	for tile in _tiles:
		tile.state = "selected" if tile.get_meta("id") == id else ""
		tile.queue_redraw()
	var box: Control = _foe.get_child(0)
	for child in box.get_children():
		if child.has_meta("detail"):
			child.queue_free()
	var v: Dictionary = db.villains[id]
	var older := Campaign.defeated(state).size()
	var title := Kit.label(box, short_name(id), Rect2(248, 52, 276, 44), 38, Kit.WHITE, Kit.Draft.title)
	var details: Array[Control] = [Kit.portrait(box, id, Rect2(20, 52, 210, 290)), title,
		Kit.label(box, "%d LEBEN" % (int(v.health[str(maxi(2, team.size()))]) + older), Rect2(250, 98, 270, 24), 17, Kit.GOLD),
		Kit.body(box, str(v.description), Rect2(248, 128, 274, 150), 14, Kit.WHITE),
		Kit.body(box, "BAM!  " + str(v.bam.text), Rect2(248, 286, 274, 74), 14)]
	for node in details:
		node.set_meta("detail", true)
	Kit.appear(details[0], 0.0, 12)
	if _route != null:
		_route.queue_free()
	_route = Parts.route(_canvas, Rect2(40, 92, 1520, 170), db, Campaign.defeated(state), id, 5, "")
	_show_powers()


func short_name(id: String) -> String:
	return str(db.villains[id].name).get_slice(" (", 0).to_upper()


## Every BAM! line of the next battle in the order it is resolved, and the heroes who
## are still on the other side.
func _show_powers() -> void:
	for child in _powers.get_children():
		child.queue_free()
	var box := Kit.box(_powers, Rect2(0, 0, 470, 504), Kit.DEEP, Color(Kit.SCARLET, 0.5), 14)
	Kit.heading(box, "BAM! IN DIESEM KAMPF", Vector2(20, 14), 400)
	var order := Campaign.defeated(state).duplicate()
	order.reverse()
	order.push_front(choice)
	for i in order.size():
		var y := 50 + i * 66
		var face := Kit.portrait(box, order[i], Rect2(20, y, 44, 58))
		var lines := Kit.body(box, str(db.villains[order[i]].bam.text), Rect2(78, y + 20, 372, 40), 13, Kit.WHITE)
		Kit.label(box, short_name(order[i]), Rect2(78, y - 2, 372, 22), 16, Kit.GOLD if i == 0 else Kit.PALE)
		Kit.appear(face, 0.1 + i * 0.05, 8)
		Kit.appear(lines, 0.1 + i * 0.05, 8)
	var blocked := Campaign.banned(db, state)
	if not blocked.is_empty():
		var names := blocked.map(func(id: String) -> String: return str(db.heroes[id].name))
		Kit.body(box, "Noch nicht spielbar: %s. Erst muss die Phoenix-Version besiegt sein." % ", ".join(names), Rect2(22, 440, 426, 50), 14)


func _team_box() -> void:
	var box := Kit.box(_canvas, Rect2(1090, 632, 470, 150), Kit.DEEP, Color(Kit.RIM, 0.6), 14)
	Kit.heading(box, "DEIN TEAM", Vector2(20, 14))
	if team.size() < 2:
		Kit.body(box, "Noch kein Team. Wählt zwei bis vier Helden; vor jedem Kampf darf es sich ändern.", Rect2(22, 46, 260, 80), 14, Kit.WHITE)
	else:
		for i in team.size():
			var p := Kit.portrait(box, team[i], Rect2(22 + i * 64, 46, 56, 76))
			p.tooltip_text = str(db.heroes[team[i]].name)
			Kit.appear(p, 0.3 + i * 0.06, 8)
	var change := Kit.button(box, "TEAM WÄHLEN" if team.size() < 2 else "TEAM ÄNDERN", Rect2(296, 60, 156, 48), 16, "gold" if team.size() < 2 else "")
	change.name = "Team"
	change.pressed.connect(func():
		_choose_team.call(Campaign.banned(db, state))
		queue_free())


func _footer() -> void:
	Kit.box(_canvas, Rect2(-2, 800, 1604, 101), Color("#12040bf2"), Color(Kit.SCARLET, 0.45), 0)
	if not state.is_empty():
		var new_run := Kit.button(_canvas, "NEUE KAMPAGNE", Rect2(40, 826, 220, 52), 16, "ruby")
		new_run.pressed.connect(func():
			Confirm.ask(self, "NEUE KAMPAGNE?", "Der bisherige Fortschritt wird ersetzt, sobald die erste neue Partie endet.", "NEU BEGINNEN", func():
				var next: Control = get_script().new()
				get_parent().add_child(next)
				next.setup(db, {}, team, pool, _start, _choose_team)
				queue_free()))
	var hint := "Wählt zuerst ein Team." if team.size() < 2 else "Bereit für Kampf %d." % (Campaign.defeated(state).size() + 1)
	Kit.label(_canvas, hint, Rect2(700, 838, 480, 30), 20, Kit.PALE).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	begin = Kit.button(_canvas, "KAMPF %d STARTEN   »" % (Campaign.defeated(state).size() + 1), Rect2(1200, 818, 360, 70), 30, "ruby")
	begin.name = "Begin"
	begin.disabled = team.size() < 2
	begin.pressed.connect(_launch)


func _launch() -> void:
	if not begin.disabled and Campaign.configure(db, state, choice, team, pool):
		begin.disabled = true
		begin.text = "LÄDT …"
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
