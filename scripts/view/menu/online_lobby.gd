extends Control
## The online lobby in the main-menu style: a host opens it and gets a code, friends type the code
## in (OnlineSession). Lobbies are not listed anywhere. For now the host chooses all heroes in the
## usual selection, and they are dealt out in turn. The look is provisional.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const MenuSky := preload("res://scripts/view/menu/menu_sky.gd")
const Server := preload("res://scripts/tv/local_server.gd")
const ALONE := ["127.0.0.1"]

## The host goes on to the selection of heroes.
signal chosen

var player_name: LineEdit
var seats: Array[Control] = []
var _session: OnlineSession
var _canvas: Control
var _light: Pulse
var _status: Label
var _about: Label
## What the middle shows at the moment, and its last content.
var _middle: Control
var _room: Control
var _field: LineEdit
var _news: Label


func setup(session: OnlineSession) -> void:
	name = "OnlineLobby"
	_session = session
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	MenuSky.add(self, 0.4)
	_canvas = Layout.make_canvas(self)
	_header()
	_profile()
	session.changed.connect(refresh)
	refresh()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.22)


func _header() -> void:
	Kit.box(_canvas, Rect2(-2, -4, 1604, 80), Color("#040e1eea"), Color(Kit.RIM, 0.55), 0)
	Layout.place(_canvas, preload("res://scripts/view/brand.gd").new(), Rect2(38, 5, 109, 66))
	Layout.make_line(_canvas, Rect2(169, 16, 1, 44), Color(Kit.PALE, 0.35))
	Kit.label(_canvas, "ONLINE", Rect2(194, 9, 240, 36), 26, Kit.WHITE, Kit.Draft.title)
	Kit.body(_canvas, "Gemeinsam mit Freunden", Rect2(196, 43, 260, 22), 13)
	var badge := Kit.label(_canvas, "TESTVERSION", Rect2(620, 22, 360, 34), 20, Kit.INK, null, true)
	badge.add_theme_stylebox_override("normal", Kit.Draft.panel(Kit.GOLD, Kit.GOLD, 6))
	var back := Kit.button(_canvas, "ZURÜCK", Rect2(1432, 14, 130, 49), 18)
	back.name = "Back"
	back.tooltip_text = "Zurück zum Hauptmenü (Esc)"
	back.pressed.connect(close)


## Player name (stored locally) and the connection status.
func _profile() -> void:
	var box := Kit.box(_canvas, Rect2(40, 100, 360, 770), Kit.PANEL, Color(Kit.GOLD, 0.5), 16)
	Kit.heading(box, "DEIN PROFIL", Vector2(22, 18))
	var rank := MatchStats.rank(MatchStats.normalize(MatchHistory.load_history()))
	Kit.label(box, "STUFE %d" % int(rank.level), Rect2(24, 56, 160, 40), 32, Kit.GOLD, Kit.Draft.title)
	Kit.label(box, str(rank.name).to_upper(), Rect2(170, 62, 170, 30), 22, Kit.WHITE, Kit.Draft.title)
	Kit.body(box, "Spielername", Rect2(24, 110, 300, 20), 13)
	player_name = Layout.make_search_box(box, "Name eingeben …", Rect2(22, 134, 316, 44))
	player_name.name = "PlayerName"
	player_name.clear_button_enabled = false
	player_name.max_length = OnlineSession.NAME_LENGTH
	player_name.text = OnlineSession.my_name()
	player_name.text_changed.connect(OnlineSession.remember_name)
	Kit.heading(box, "VERBINDUNG", Vector2(22, 210))
	_light = Pulse.new()
	Layout.place(box, _light, Rect2(26, 252, 18, 18))
	_status = Kit.label(box, "", Rect2(54, 244, 280, 32), 22, Kit.WHITE)
	_status.name = "Status"
	_about = Kit.body(box, "", Rect2(24, 284, 314, 110), 14)
	Kit.heading(box, "SO LÄUFT ES", Vector2(22, 420))
	var steps := ["Einer erstellt die Partie und schickt den Code", "Die anderen geben den Code ein", "Der Gastgeber wählt Helden und Schurken", "Jeder spielt an seinem eigenen Bildschirm"]
	for i in steps.size():
		var n := Kit.label(box, str(i + 1), Rect2(24, 460 + i * 66, 34, 34), 20, Kit.INK, null, true)
		n.add_theme_stylebox_override("normal", Kit.Draft.panel(Kit.GOLD, Kit.GOLD, 4))
		Kit.body(box, steps[i], Rect2(70, 462 + i * 66, 270, 40), 15, Kit.WHITE)


## Everything that depends on the lobby is built anew.
func refresh() -> void:
	var host := _session.role == OnlineSession.Role.HOST
	var seated := _session.seated()
	player_name.editable = _session.role == OnlineSession.Role.NONE
	_light.tint = Kit.WIN if seated else Color("#8aa0b8")
	_status.text = "LOBBY OFFEN" if host else "VERBUNDEN" if seated else "VERBINDE …" if _session.role == OnlineSession.Role.GUEST else "OFFLINE"
	_about.text = "Freunde kommen mit dem Code herein, auf diesem PC oder im selben WLAN. Über das Internet geht es noch nicht." if host \
		else "Du bist in der Lobby von %s." % _session.name_of(OnlineSession.HOST) if seated \
		else "Niemand sieht dich. Eine Partie finden nur Leute, die den Code haben."
	var typed := _field.text if is_instance_valid(_field) else ""
	for old: Control in [_middle, _room]:
		if old != null:
			old.hide()
			old.queue_free()
	_middle = Kit.box(_canvas, Rect2(420, 100, 600, 770), Kit.DEEP, Color(Kit.RIM, 0.6), 16)
	if host:
		_hosting()
	elif _session.role == OnlineSession.Role.GUEST:
		_waiting(seated)
	else:
		_entrance(typed)
	_build_room(host)


## Nobody's guest yet: open a lobby or type in a code.
func _entrance(typed: String) -> void:
	Kit.heading(_middle, "PARTIE ERSTELLEN", Vector2(22, 18))
	Kit.body(_middle, "Du bekommst einen Code für deine Freunde und wählst Helden und Schurken.", Rect2(24, 50, 550, 24), 15)
	var create := Kit.button(_middle, "PARTIE ERSTELLEN", Rect2(22, 88, 556, 84), 30, "ruby")
	create.name = "Create"
	create.pressed.connect(open_lobby)
	Kit.heading(_middle, "CODE EINGEBEN", Vector2(22, 230))
	Kit.body(_middle, "Du hast von einem Freund einen Code bekommen.", Rect2(24, 262, 550, 24), 15)
	_field = Layout.make_search_box(_middle, "Code …", Rect2(22, 300, 556, 60))
	_field.name = "Code"
	_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field.add_theme_font_size_override("font_size", 24)
	_field.text = typed
	_field.text_submitted.connect(func(_text: String) -> void: join())
	var enter := Kit.button(_middle, "BEITRETEN", Rect2(22, 374, 556, 64), 26, "gold")
	enter.name = "Join"
	enter.pressed.connect(join)
	_news = Kit.body(_middle, _session.problem, Rect2(24, 456, 550, 60), 17, Kit.LOSS)
	_news.name = "Problem"


func _hosting() -> void:
	Kit.heading(_middle, "DEIN CODE", Vector2(22, 18))
	Kit.body(_middle, "Schick ihn deinen Freunden. Er gilt, solange diese Lobby offen ist.", Rect2(24, 50, 550, 24), 15)
	var plate := Kit.box(_middle, Rect2(22, 90, 556, 112), Kit.PANEL, Color(Kit.GOLD, 0.8), 14)
	var code := Kit.label(plate, _session.code, Rect2(14, 10, 528, 92), 44, Kit.GOLD, null, true)
	code.name = "Code"
	code.add_theme_font_size_override("font_size", TableStyle.fit(_session.code, code.get_theme_font("font"), 44, 520))
	var copy := Kit.button(_middle, "CODE KOPIEREN", Rect2(22, 220, 556, 64), 24, "gold")
	copy.name = "Copy"
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_session.code)
		copy.text = "KOPIERT ✓")
	Kit.heading(_middle, "ZUM AUSPROBIEREN", Vector2(22, 344))
	Kit.body(_middle, "Öffnet das Spiel ein zweites Mal neben diesem Fenster. Es kommt von selbst in deine Lobby, dann spielst du beide Seiten.", Rect2(24, 376, 550, 50), 15)
	var second := Kit.button(_middle, "ZWEITES FENSTER ÖFFNEN" if _session.players.size() < 2 else "NOCH EIN FENSTER ÖFFNEN", Rect2(22, 436, 556, 60), 21)
	second.name = "SecondWindow"
	second.disabled = _session.players.size() >= OnlineSession.PLAYERS
	second.pressed.connect(func() -> void:
		second.disabled = true
		second.text = "WIRD GEÖFFNET …" if SecondWindow.open(_session.code, _session.players.size() + 1, get_window()) else "DAS HAT NICHT GEKLAPPT")
	_leave_button("LOBBY SCHLIESSEN")


func _waiting(seated: bool) -> void:
	var host := _session.name_of(OnlineSession.HOST)
	Kit.heading(_middle, "DU BIST DABEI" if seated else "EINEN MOMENT …", Vector2(22, 18))
	Kit.body(_middle, "%s wählt jetzt Helden und Schurken. Die Partie beginnt von selbst." % host if seated else "Die Lobby deines Freundes wird gesucht.", Rect2(24, 54, 550, 60), 18, Kit.WHITE)
	_leave_button("LOBBY VERLASSEN" if seated else "ABBRECHEN")


func _leave_button(caption: String) -> void:
	var leave := Kit.button(_middle, caption, Rect2(22, 684, 556, 60), 20, "flat")
	leave.name = "Leave"
	leave.pressed.connect(_session.leave)


## The four seats and the way on.
func _build_room(host: bool) -> void:
	_room = Kit.box(_canvas, Rect2(1040, 100, 520, 770), Kit.PANEL, Color(Kit.RIM, 0.6), 16)
	Kit.heading(_room, "DEINE LOBBY", Vector2(22, 18))
	seats.clear()
	for i in OnlineSession.PLAYERS:
		var seat := Kit.box(_room, Rect2(22 + (i % 2) * 244, 56 + floori(i / 2.0) * 132, 232, 120), Kit.DEEP, Color(Kit.RIM, 0.5), 10)
		seat.name = "Seat%d" % i
		seats.append(seat)
		_seat(seat, _session.players[i] if i < _session.players.size() else {})
	Kit.heading(_room, "EINSTELLUNGEN", Vector2(22, 336))
	var settings := [["HELDEN", "Reihum verteilt, der Gastgeber beginnt"], ["SCHURKE", "Vom Gastgeber gewählt"], ["HERAUSFORDERUNG", "Wie im Hauptmenü des Gastgebers"]]
	for i in settings.size():
		Kit.label(_room, settings[i][0], Rect2(24, 372 + i * 40, 200, 26), 17, Kit.PALE)
		Kit.body(_room, settings[i][1], Rect2(200, 375 + i * 40, 300, 24), 15, Kit.WHITE)
	var alone := _session.players.size() < 2
	var go := Kit.button(_room, "HELDEN WÄHLEN" if host and not alone else "WARTE AUF FREUNDE …" if alone else "WARTE AUF DEN GASTGEBER …", Rect2(22, 672, 476, 72), 26, "gold")
	go.name = "Go"
	go.disabled = not host or alone
	go.pressed.connect(func() -> void:
		chosen.emit()
		close())


func _seat(seat: Control, player: Dictionary) -> void:
	if player.is_empty():
		Kit.icon(seat, "lock", Rect2(94, 20, 44, 44), Kit.PALE)
		var wait := Kit.body(seat, "Freier Platz", Rect2(14, 74, 204, 24), 14, Kit.PALE)
		wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var who: String = player.name.to_upper()
	Kit.label(seat, who, Rect2(14, 14, 204, 34), TableStyle.fit(who, Kit.Draft.title, 24, 200), Kit.GOLD if player.id == _session.me else Kit.WHITE, Kit.Draft.title)
	Kit.body(seat, "Gastgeber" if player.id == OnlineSession.HOST else "Mitspieler", Rect2(16, 52, 204, 22), 13, Kit.WHITE)
	Kit.label(seat, "DAS BIST DU" if player.id == _session.me else "VERBUNDEN", Rect2(14, 82, 204, 26), 16, Kit.PALE)


func open_lobby() -> void:
	_session.open_lobby(player_name.text, addresses())


func join() -> void:
	_session.join(_field.text, player_name.text)


## Where friends reach this computer. Networks of virtual machines and the like only when there is
## nothing else, as every address makes the code longer.
static func addresses() -> Array:
	var all := Server.interfaces()
	var home := all.filter(func(address: String) -> bool: return not address.begins_with("172."))
	return home.slice(0, 3) if not home.is_empty() else all.slice(0, 2) if not all.is_empty() else ALONE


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
	var tint := Color("#8aa0b8")
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r * (1.0 + 0.4 * (0.5 + 0.5 * sin(_t * 2.4))), Color(tint, 0.2))
		draw_circle(c, r * 0.7, tint)
