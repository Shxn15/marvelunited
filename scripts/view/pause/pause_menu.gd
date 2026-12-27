extends Control
## In-game menu in the style of the main menu, opened by the gear or Esc:
## continue, save, restart, settings, TV mode and back to the main menu.
## Leaving asks first and offers to save on the way out.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const BIG := Vector2(520, 78)
## The dark band leans to the right; title and buttons follow its edge at the same distance.
const LEAN := 0.25
const FOOT := Vector2(80, 742)
const ROOM := 52.0

## The match HUD (hud.gd).
var hud: Node
var _canvas: Control
var _toast: Label
var _confirm: Control
var _entries: Array[Control] = []


static func open(p_hud: Node) -> Control:
	var menu := new()
	menu.hud = p_hud
	p_hud.add_child(menu)
	menu._build()
	return menu


func _build() -> void:
	name = "PauseMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	var shade := Shade.new()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas = Layout.make_canvas(self)
	_canvas.add_child(Band.new())
	var game: GameController = hud.game
	var head := Kit.label(_canvas, "PAUSE", Rect2(_left(118), 70, 500, 96), 88, Kit.WHITE, Kit.Draft.title)
	_entries.append(head)
	var sub := Kit.body(_canvas, "Partie gegen %s · Spielzeit %s" % [game.villain.name, MatchStats.clock(int(game.elapsed_ms() / 1000.0))], Rect2(_left(118) + 4, 166, 560, 26), 16)
	_entries.append(sub)
	var items := [
		["WEITERSPIELEN", "Zurück an den Spieltisch (Esc)", "speed", "gold", close],
		["SPEICHERN", "Später im Hauptmenü weiterspielen", "check", "", _save],
		["NEU STARTEN", "Gleiches Team, gleicher Schurke", "streak", "", _restart],
		["EINSTELLUNGEN", "Anzeige, Audio, Kamera, Spielhilfen", "rate", "", _settings],
		["REGELBUCH", "Regeln, Begriffe und Schurken nachschlagen (F1)", "matches", "", _rules],
		["TV-MODUS", "Ein Handy als Controller verbinden", "team", "", _tv],
		["HAUPTMENÜ", "Partie beenden und zurück zum Menü", "skull", "ruby", _leave],
	]
	if _online().in_match():
		# The match belongs to everybody: only the host may start it again.
		items = items.filter(func(e: Array) -> bool: return e[0] != "SPEICHERN" and (e[0] != "NEU STARTEN" or _hosts()))
		items.insert(1, ["CODE KOPIEREN", "Bringt Freunde an diesen Tisch, auch mitten in der Partie", "page", "", _copy_code])
		if _hosts() and not SecondWindow.started.is_empty() and _lost_place() > 0:
			items.insert(2, ["ZWEITES FENSTER", "Noch einmal öffnen, es kommt an seinen Platz zurück", "hero", "", _open_second])
		items[-1][1] = "Partie für alle beenden, die Lobby bleibt offen" if _hosts() else "Partie verlassen, der Bot spielt für dich weiter"
	elif game.tutorial_mode():
		items = items.filter(func(e: Array) -> bool: return e[0] not in ["SPEICHERN", "NEU STARTEN"])
	elif game.training_mode():
		items.insert(4, ["TRAININGSRAUM", "Helden, Brett und Schurke umbauen", "hero", "", _training])
	var step := BIG.y + (3.0 if items.size() > 7 else 10.0 if items.size() > 6 else 14.0)
	var top := 196.0 if items.size() > 7 else 214.0
	for i in items.size():
		var e: Array = items[i]
		var y := top + i * step
		var b := _big_button(Rect2(_left(y), y, BIG.x, BIG.y), e[0], e[1], e[2], e[3])
		b.name = str(e[0]).replace(" ", "").replace("Ü", "UE").capitalize().replace(" ", "")
		b.pressed.connect(e[4])
		_entries.append(b)
	_entries.append(_match_card(game))
	_toast = Kit.label(_canvas, "", Rect2(80, 856, 900, 32), 18, Kit.GOLD)
	_present()
	(_entries[2] as Button).grab_focus.call_deferred()


## Where a button at this height begins.
static func _left(y: float) -> float:
	return roundf(FOOT.x + (FOOT.y - y) * LEAN)


func _big_button(rect: Rect2, title: String, subtitle: String, icon: String, style: String) -> Button:
	var b := Kit.button(_canvas, "", rect, 26, style)
	var dark := style == "gold"
	Kit.icon(b, icon, Rect2(22, 17, 44, 44), Kit.INK if dark else Kit.WHITE)
	Kit.label(b, title, Rect2(86, 6, 380, 40), 32, Kit.INK if dark else Kit.WHITE, Kit.Draft.title)
	Kit.body(b, subtitle, Rect2(88, 46, 380, 22), 14, Color("#3a2a00") if dark else (Kit.Draft.ROSE if style == "ruby" else Kit.PALE))
	b.draw.connect(func() -> void:
		var c := Kit.INK if dark else Kit.WHITE
		b.draw_polyline(PackedVector2Array([Vector2(rect.size.x - 46, 28), Vector2(rect.size.x - 34, 40), Vector2(rect.size.x - 46, 52)]), c, 4, true))
	b.mouse_entered.connect(func() -> void:
		b.create_tween().tween_property(b, "position:x", rect.position.x + 12, 0.12).set_trans(Tween.TRANS_CUBIC))
	b.mouse_exited.connect(func() -> void:
		b.create_tween().tween_property(b, "position:x", rect.position.x, 0.12).set_trans(Tween.TRANS_CUBIC))
	return b


## The match at a glance: villain, health, missions and the team.
func _match_card(game: GameController) -> Control:
	var box := Kit.box(_canvas, Rect2(1010, 214, 520, 560), Kit.PANEL, Color(Kit.GOLD, 0.5), 16)
	Kit.heading(box, "LAUFENDE PARTIE", Vector2(24, 18))
	var art := Kit.portrait(box, game.villain.id, Rect2(24, 58, 170, 222))
	art.pivot_offset = art.size * 0.5
	Kit.label(box, game.villain.name.to_upper(), Rect2(214, 56, 290, 40), 30, Kit.WHITE, Kit.Draft.title)
	Kit.body(box, "Lebenspunkte", Rect2(216, 104, 200, 20), 13)
	Kit.label(box, "%d / %d" % [game.villain.health, game.villain.max_health], Rect2(216, 122, 200, 34), 28, Kit.LOSS)
	Kit.bar(box, Rect2(216, 160, 280, 12), float(game.villain.health) / maxf(1.0, game.villain.max_health), Kit.LOSS, 0.15)
	Kit.body(box, "Missionen", Rect2(216, 190, 200, 20), 13)
	Kit.label(box, "%d / %d" % [game.missions_completed, game.missions.size()], Rect2(216, 208, 200, 34), 28, Kit.GOLD)
	Kit.bar(box, Rect2(216, 246, 280, 12), float(game.missions_completed) / maxf(1.0, game.missions.size()), Kit.GOLD, 0.25)
	Kit.heading(box, "TEAM", Vector2(24, 304))
	var n := game.heroes.size()
	var w := minf(110.0, (472.0 - (n - 1) * 12.0) / n)
	for i in n:
		var hero: HeroState = game.heroes[i]
		var x := 24 + i * (w + 12)
		Kit.portrait(box, hero.id, Rect2(x, 344, w, w * 1.3), "dim" if hero.ko else "")
		Kit.label(box, hero.name.to_upper(), Rect2(x - 6, 350 + w * 1.3, w + 12, 24), 15, Kit.WHITE, null, true)
	var stats := "Gerettet %d   ·   Handlanger besiegt %d" % [game.rescued_total, game.defeated_total]
	Kit.body(box, stats, Rect2(24, 524, 472, 24), 15, Kit.WHITE)
	return box


func _present() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.16)
	for i in _entries.size():
		var node := _entries[i]
		var target := node.position
		node.position = target + Vector2(-36 if target.x < 800 else 36, 0)
		node.modulate.a = 0.0
		var t := node.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(node, "position", target, 0.32).set_delay(i * 0.03)
		t.tween_property(node, "modulate:a", 1.0, 0.26).set_delay(i * 0.03)


func close() -> void:
	if is_queued_for_deletion():
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.12)
	t.tween_callback(queue_free)


func toast(text: String, good := true) -> void:
	_toast.text = ("✓  " if good else "!  ") + text
	_toast.add_theme_color_override("font_color", Kit.GOLD if good else Kit.LOSS)
	_toast.modulate.a = 1.0
	var t := _toast.create_tween()
	t.tween_interval(2.6)
	t.tween_property(_toast, "modulate:a", 0.0, 0.5)


func _save() -> void:
	var result: Dictionary = hud.save_game()
	toast(str(result.text), bool(result.ok))


func _online() -> OnlineSession:
	return OnlineSession.of(ReleaseSessionService.lookup(hud))


func _hosts() -> bool:
	return _online().role == OnlineSession.Role.HOST


func _copy_code() -> void:
	DisplayServer.clipboard_set(_online().code)
	toast("Code kopiert: %s" % _online().code)


## A place whose player is gone, 0 for none.
func _lost_place() -> int:
	for place: Dictionary in _online().room.places:
		if place.away:
			return place.id
	return 0


func _open_second() -> void:
	if SecondWindow.open(_online().code, _lost_place(), get_window()):
		close()
	else:
		toast("Das zweite Fenster lässt sich nicht öffnen.", false)


func _restart() -> void:
	_ask("NEU STARTEN?", "Die Partie beginnt von vorn – mit demselben Team gegen denselben Schurken. Der aktuelle Fortschritt geht verloren.",
		[["NEU STARTEN", "ruby", func() -> void: hud.restart_requested.emit()]])


func _leave() -> void:
	if _online().in_match():
		_ask("ONLINE-PARTIE VERLASSEN?", "Die Partie endet dann für alle. Die Lobby bleibt offen." if _hosts() \
			else "Solange spielt der Bot für dich. Mit demselben Code kommst du an deinen Platz zurück.",
			[["VERLASSEN", "ruby", func() -> void: hud.menu_requested.emit()]])
		return
	var options := [["OHNE SPEICHERN", "flat", func() -> void: hud.menu_requested.emit()]]
	if not hud.game.training_mode():
		options.append(["SPEICHERN & BEENDEN", "ruby", func() -> void:
			var result: Dictionary = hud.save_game()
			if result.ok:
				hud.menu_requested.emit()
			else:
				toast(str(result.text), false)])
	_ask("PARTIE BEENDEN?", "Zurück zum Hauptmenü. Gespeicherte Partien gehen dort mit WEITERSPIELEN weiter.", options)


func _settings() -> void:
	hud.open_settings()


func _rules() -> void:
	hud.open_rules()


func _tv() -> void:
	close()
	hud.tv_requested.emit()


func _training() -> void:
	close()
	if hud.training_room != null:
		hud.training_room.open()


## A question in the menu style with ABBRECHEN plus the given choices [caption, style, action].
func _ask(title: String, text: String, choices: Array) -> void:
	if is_instance_valid(_confirm):
		_confirm.queue_free()
	_confirm = Control.new()
	_confirm.name = "Confirm"
	_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	Layout.place(_canvas, _confirm, Rect2(0, 0, 1600, 900))
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.03, 0.08, 0.6)
	Layout.place(_confirm, dim, Rect2(-1000, -1000, 3600, 2900))
	var size := Vector2(700, 280)
	var box := Kit.box(_confirm, Rect2((Vector2(1600, 900) - size) * 0.5, size), Kit.PANEL, Color(Kit.GOLD, 0.7), 16)
	Kit.label(box, title, Rect2(32, 22, 620, 48), 38, Kit.WHITE, Kit.Draft.title)
	Kit.body(box, text, Rect2(34, 80, 630, 80), 16, Kit.WHITE)
	var cancel := Kit.button(box, "ABBRECHEN", Rect2(32, 196, 180, 52), 18)
	cancel.pressed.connect(_confirm.queue_free)
	var x := size.x - 32.0
	for i in range(choices.size() - 1, -1, -1):
		var c: Array = choices[i]
		var w := 240.0 if str(c[0]).length() > 12 else 200.0
		x -= w
		var b := Kit.button(box, c[0], Rect2(x, 196, w, 52), 18, c[1])
		b.name = str(c[0]).replace(" ", "").replace("&", "")
		var action: Callable = c[2]
		b.pressed.connect(func() -> void:
			_confirm.queue_free()
			action.call())
		x -= 12
		if i == choices.size() - 1:
			b.grab_focus.call_deferred()
	box.pivot_offset = size * 0.5
	box.scale = Vector2.ONE * 0.92
	box.create_tween().tween_property(box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if is_instance_valid(_confirm) and not _confirm.is_queued_for_deletion():
			_confirm.queue_free()
		else:
			close()


## Dark wash over the table.
class Shade extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.08, 0.74))


## The darker band behind the buttons with its gold edge, in the measure of the canvas and
## beyond it on screens of another shape.
class Band extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var edge := func(y: float) -> Vector2: return Vector2(FOOT.x + BIG.x + ROOM + (FOOT.y + BIG.y * 0.5 - y) * LEAN, y)
		draw_colored_polygon(PackedVector2Array([Vector2(-3000, -900), edge.call(-900.0), edge.call(1800.0), Vector2(-3000, 1800)]), Color("#040e1ecc"))
		draw_line(edge.call(-900.0), edge.call(1800.0), Color(Kit.GOLD, 0.55), 3.0, true)
