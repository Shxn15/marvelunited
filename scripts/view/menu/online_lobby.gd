extends Control
## Online lobby in the main-menu style, prepared for the online mode that comes
## later: player card, open lobbies, a lobby with four seats and a chat. Nothing
## connects yet; the buttons that would need a server are disabled and say so.
## Matches are already plain action dictionaries (GameController.perform), which
## is what a server would relay.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const MenuSky := preload("res://scripts/view/menu/menu_sky.gd")
const NAME_PATH := "user://online_profile.cfg"
const SOON := "Kommt mit dem Online-Modus"
## Example rows that show how the lobby list will look.
const SAMPLES := [
	["Avengers-Abend", "Ultron", 2, 4, "Standard"],
	["Gauntlet-Runde", "Infinity Gauntlet", 3, 4, "Kampagne"],
	["Schnelle Partie", "Zufälliger Schurke", 1, 3, "Moderat"],
	["Sinister Six", "Sinister Six", 4, 4, "Voll"],
]

var player_name: LineEdit
var seats: Array[Control] = []
var _canvas: Control
var _status: Label


func setup() -> void:
	name = "OnlineLobby"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	MenuSky.add(self, 0.4)
	_canvas = Layout.make_canvas(self)
	_header()
	var blocks: Array[Control] = [_profile(), _browser(), _room()]
	for i in blocks.size():
		Kit.appear(blocks[i], 0.05 + i * 0.08, 22)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.22)


func _header() -> void:
	Kit.box(_canvas, Rect2(-2, -4, 1604, 80), Color("#040e1eea"), Color(Kit.RIM, 0.55), 0)
	Layout.place(_canvas, preload("res://scripts/view/brand.gd").new(), Rect2(38, 5, 109, 66))
	Layout.make_line(_canvas, Rect2(169, 16, 1, 44), Color(Kit.PALE, 0.35))
	Kit.label(_canvas, "ONLINE", Rect2(194, 9, 240, 36), 26, Kit.WHITE, Kit.Draft.title)
	Kit.body(_canvas, "Gemeinsam über das Internet", Rect2(196, 43, 260, 22), 13)
	var badge := Kit.label(_canvas, "IN VORBEREITUNG", Rect2(620, 22, 360, 34), 20, Kit.INK, null, true)
	badge.add_theme_stylebox_override("normal", Kit.Draft.panel(Kit.GOLD, Kit.GOLD, 6))
	var back := Kit.button(_canvas, "ZURÜCK", Rect2(1432, 14, 130, 49), 18)
	back.name = "Back"
	back.tooltip_text = "Zurück zum Hauptmenü (Esc)"
	back.pressed.connect(close)


## Player name (stored locally) and the connection status.
func _profile() -> Control:
	var box := Kit.box(_canvas, Rect2(40, 100, 360, 770), Kit.PANEL, Color(Kit.GOLD, 0.5), 16)
	Kit.heading(box, "DEIN PROFIL", Vector2(22, 18))
	var rows := MatchStats.normalize(MatchHistory.load_history())
	var rank := MatchStats.rank(rows)
	Kit.label(box, "STUFE %d" % int(rank.level), Rect2(24, 56, 160, 40), 32, Kit.GOLD, Kit.Draft.title)
	Kit.label(box, str(rank.name).to_upper(), Rect2(170, 62, 170, 30), 22, Kit.WHITE, Kit.Draft.title)
	Kit.body(box, "Spielername", Rect2(24, 110, 300, 20), 13)
	player_name = Layout.make_search_box(box, "Name eingeben …", Rect2(22, 134, 316, 44))
	player_name.name = "PlayerName"
	player_name.clear_button_enabled = false
	player_name.max_length = 20
	var config := ConfigFile.new()
	config.load(NAME_PATH)
	player_name.text = str(config.get_value("profile", "name", ""))
	player_name.text_changed.connect(func(text: String) -> void:
		var c := ConfigFile.new()
		c.set_value("profile", "name", text.strip_edges())
		c.save(NAME_PATH)
		if not seats.is_empty():
			_seat(seats[0], text, true))
	Kit.heading(box, "VERBINDUNG", Vector2(22, 210))
	var dot := Pulse.new()
	Layout.place(box, dot, Rect2(26, 252, 18, 18))
	_status = Kit.label(box, "OFFLINE", Rect2(54, 244, 280, 32), 22, Kit.WHITE)
	Kit.body(box, "Der Online-Modus ist in Arbeit. Lobbys, Einladungen und das gemeinsame Spiel über das Internet folgen in einem späteren Update.", Rect2(24, 284, 314, 110), 14)
	Kit.heading(box, "SO WIRD ES LAUFEN", Vector2(22, 420))
	var steps := ["Lobby erstellen oder mit Code beitreten", "Jeder wählt seinen Helden", "Der Gastgeber wählt Schurke und Modus", "Alle bereit – los geht's"]
	for i in steps.size():
		var n := Kit.label(box, str(i + 1), Rect2(24, 460 + i * 54, 34, 34), 20, Kit.INK, null, true)
		n.add_theme_stylebox_override("normal", Kit.Draft.panel(Kit.GOLD, Kit.GOLD, 4))
		Kit.body(box, steps[i], Rect2(70, 462 + i * 54, 270, 40), 15, Kit.WHITE)
	return box


## Open lobbies (examples until a server lists real ones).
func _browser() -> Control:
	var box := Kit.box(_canvas, Rect2(420, 100, 600, 770), Kit.DEEP, Color(Kit.RIM, 0.6), 16)
	Kit.heading(box, "OFFENE LOBBYS", Vector2(22, 18))
	Kit.body(box, "Beispiele: So sehen Lobbys aus, sobald der Online-Modus da ist.", Rect2(24, 48, 550, 22), 13)
	for i in SAMPLES.size():
		var s: Array = SAMPLES[i]
		var row := Kit.box(box, Rect2(22, 84 + i * 104, 556, 92), Kit.PANEL, Color(Kit.RIM, 0.5), 10)
		row.modulate = Color(1, 1, 1, 0.62)
		Kit.portrait(row, "ultron" if i == 0 else "thanos" if i == 1 else "sinister_six" if i == 3 else "red_skull", Rect2(12, 10, 54, 72))
		Kit.label(row, str(s[0]).to_upper(), Rect2(82, 10, 300, 30), 22, Kit.WHITE, Kit.Draft.title)
		Kit.body(row, "%s · %s" % [s[1], s[4]], Rect2(84, 44, 300, 20), 14)
		Kit.label(row, "%d / %d" % [s[2], s[3]], Rect2(390, 14, 70, 30), 24, Kit.GOLD)
		Kit.body(row, "Spieler", Rect2(392, 46, 70, 20), 12)
		var join := Kit.button(row, "BEITRETEN", Rect2(462, 22, 82, 46), 14, "flat")
		join.disabled = true
		join.tooltip_text = SOON
	var code := Layout.make_search_box(box, "Lobby-Code …", Rect2(22, 528, 250, 50))
	code.name = "Code"
	code.editable = false
	code.tooltip_text = SOON
	var by_code := Kit.button(box, "MIT CODE BEITRETEN", Rect2(284, 528, 294, 50), 17)
	by_code.disabled = true
	by_code.tooltip_text = SOON
	var create := Kit.button(box, "LOBBY ERSTELLEN", Rect2(22, 600, 556, 72), 26, "ruby")
	create.name = "Create"
	create.disabled = true
	create.tooltip_text = SOON
	var quick := Kit.button(box, "SCHNELLSUCHE", Rect2(22, 684, 556, 60), 20, "flat")
	quick.disabled = true
	quick.tooltip_text = SOON
	return box


## The lobby itself: four seats, settings, chat and the ready button.
func _room() -> Control:
	var box := Kit.box(_canvas, Rect2(1040, 100, 520, 770), Kit.PANEL, Color(Kit.RIM, 0.6), 16)
	Kit.heading(box, "DEINE LOBBY", Vector2(22, 18))
	for i in 4:
		var seat := Kit.box(box, Rect2(22 + (i % 2) * 244, 56 + floori(i / 2.0) * 132, 232, 120), Kit.DEEP, Color(Kit.RIM, 0.5), 10)
		seat.name = "Seat%d" % i
		seats.append(seat)
		_seat(seat, player_name.text if i == 0 else "", i == 0)
	Kit.heading(box, "EINSTELLUNGEN", Vector2(22, 336))
	var settings := [["SCHURKE", "Vom Gastgeber gewählt"], ["MODUS", "Standard · Solo · Kampagne"], ["HERAUSFORDERUNG", "Wie im Hauptmenü"]]
	for i in settings.size():
		Kit.label(box, settings[i][0], Rect2(24, 372 + i * 40, 200, 26), 17, Kit.PALE)
		Kit.body(box, settings[i][1], Rect2(220, 375 + i * 40, 280, 24), 15, Kit.WHITE)
	Kit.heading(box, "CHAT", Vector2(22, 500))
	var chat := Kit.box(box, Rect2(22, 534, 476, 120), Kit.DEEP, Color(Kit.RIM, 0.4), 8)
	Kit.body(chat, "Der Chat erscheint hier, sobald andere Spieler da sind.", Rect2(14, 12, 440, 40), 14, Color(Kit.PALE, 0.8))
	var ready := Kit.button(box, "BEREIT", Rect2(22, 672, 476, 72), 28, "gold")
	ready.name = "Ready"
	ready.disabled = true
	ready.tooltip_text = SOON
	return box


func _seat(seat: Control, who: String, own: bool) -> void:
	for child in seat.get_children():
		child.queue_free()
	if own:
		Kit.label(seat, (who.strip_edges() if not who.strip_edges().is_empty() else "DU").to_upper(), Rect2(14, 14, 204, 34), 24, Kit.GOLD, Kit.Draft.title)
		Kit.body(seat, "Gastgeber · Held noch offen", Rect2(16, 52, 204, 22), 13, Kit.WHITE)
		Kit.label(seat, "NICHT BEREIT", Rect2(14, 82, 204, 26), 16, Kit.PALE)
	else:
		Kit.icon(seat, "lock", Rect2(94, 20, 44, 44), Kit.PALE)
		var wait := Kit.body(seat, "Freier Platz", Rect2(14, 74, 204, 24), 14, Kit.PALE)
		wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func close() -> void:
	if is_queued_for_deletion():
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.15)
	t.tween_callback(queue_free)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


## Slowly pulsing status light (grey while offline).
class Pulse extends Control:
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r * (1.0 + 0.4 * (0.5 + 0.5 * sin(_t * 2.4))), Color(Kit.PALE, 0.15))
		draw_circle(c, r * 0.7, Color("#8aa0b8"))
