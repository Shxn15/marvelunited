extends Control
## Settings in the menu style: one window with tabs on the left (display, audio,
## camera, table, play aids, WIP). Changes apply at once; only the display mode waits
## for ÜBERNEHMEN. Opened from the main menu, the selection and the pause menu.
## With a HUD (in a match) table and camera changes reach the board immediately.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Pages := preload("res://scripts/view/settings/settings_pages.gd")
const TABS := [
	["ANZEIGE", "Fenster, Vollbild und Auflösung", "speed"],
	["AUDIO", "Musik und Soundeffekte", "streak"],
	["KAMERA", "Empfindlichkeit und Bewegung", "rate"],
	["SPIELTISCH", "Stadtkarte und Verkehr", "matches"],
	["SPIELHILFEN", "Hinweise und Animationen", "hero"],
	["WIP-EINSTELLUNGEN", "Gefühl von Karten und Figuren", "attack"],
]
const WINDOW := Rect2(230, 92, 1140, 716)
const PAGE := Rect2(300, 100, 816, 596)

signal closed

## The match HUD, or null in the menus.
var hud: Node
var tab_index := -1
var tabs: Array[Button] = []
var page: Control
var _window: Panel


static func open(parent: Node, p_hud: Node = null, tab := 0) -> Control:
	var existing := parent.get_node_or_null("SettingsScreen") as Control
	if existing != null:
		return existing
	var screen := new()
	screen.hud = p_hud
	parent.add_child(screen)
	screen._build(tab)
	return screen


func _build(tab: int) -> void:
	name = "SettingsScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = TableStyle.theme()
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.03, 0.08, 0.78)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var canvas := Layout.make_canvas(self)
	_window = Kit.box(canvas, WINDOW, Color("#081a33f4"), Color(Kit.GOLD, 0.6), 18)
	_window.mouse_filter = Control.MOUSE_FILTER_STOP
	var head := Kit.box(_window, Rect2(0, 0, WINDOW.size.x, 82), Color("#040e1ef0"), Color(Kit.RIM, 0.5), 18)
	Layout.place(head, preload("res://scripts/view/brand.gd").new(), Rect2(26, 8, 108, 66))
	Layout.make_line(head, Rect2(152, 18, 1, 46), Color(Kit.PALE, 0.35))
	Kit.label(head, "EINSTELLUNGEN", Rect2(176, 8, 400, 42), 32, Kit.WHITE, Kit.Draft.title)
	Kit.body(head, "Änderungen gelten sofort und werden gespeichert.", Rect2(178, 48, 460, 22), 13)
	var done := Kit.button(head, "FERTIG", Rect2(WINDOW.size.x - 186, 16, 160, 50), 19, "gold")
	done.name = "Done"
	done.tooltip_text = "Einstellungen schließen (Esc)"
	done.pressed.connect(close)
	for i in TABS.size():
		var entry: Array = TABS[i]
		var b := Kit.button(_window, "", Rect2(22, 104 + i * 86, 252, 76), 18, "flat")
		b.toggle_mode = true
		b.name = "Tab%d" % i
		Kit.icon(b, entry[2], Rect2(14, 18, 40, 40), Kit.WHITE)
		Kit.label(b, entry[0], Rect2(66, 10, 180, 30), TableStyle.fit(entry[0], Kit.Draft.bold, 22, 180), Kit.WHITE)
		Kit.body(b, entry[1], Rect2(67, 40, 180, 22), 12)
		var index := i
		b.pressed.connect(func() -> void: open_tab(index))
		tabs.append(b)
	Kit.body(_window, "Esc schließt dieses Fenster.", Rect2(26, WINDOW.size.y - 40, 240, 22), 12, Color(Kit.PALE, 0.6))
	open_tab(tab)
	modulate.a = 0.0
	_window.pivot_offset = WINDOW.size * 0.5
	_window.scale = Vector2.ONE * 0.94
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "modulate:a", 1.0, 0.16)
	t.tween_property(_window, "scale", Vector2.ONE, 0.26)
	tabs[tab].grab_focus.call_deferred()


func open_tab(index: int) -> void:
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i == index)
		Kit.Draft.style(tabs[i], 18, "gold" if i == index else "flat")
		for child in tabs[i].get_children():
			var dark := i == index
			if child is Label:
				child.add_theme_color_override("font_color", Kit.INK if dark else (Kit.WHITE if child.get_index() == 1 else Kit.PALE))
			elif child.has_method("queue_redraw"):
				child.set("tint", Kit.INK if dark else Kit.WHITE)
				child.modulate = Color(0.05, 0.08, 0.14) if dark else Color.WHITE
	if index == tab_index:
		return
	tab_index = index
	if page != null:
		page.queue_free()
	page = Kit.box(_window, PAGE, Kit.DEEP, Color(Kit.RIM, 0.5), 14)
	page.name = "Page"
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	Kit.label(page, TABS[index][0], Rect2(24, 16, 500, 40), 30, Kit.GOLD, Kit.Draft.title)
	Kit.body(page, TABS[index][1], Rect2(26, 54, 600, 22), 14)
	var body := Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	Layout.place(page, body, Rect2(0, 92, PAGE.size.x, PAGE.size.y - 100))
	match index:
		0: Pages.display(self, body)
		1: Pages.audio(self, body)
		2: Pages.camera(self, body)
		3: Pages.table(self, body)
		4: Pages.aids(self, body)
		5: Pages.feel(self, body)
	body.modulate.a = 0.0
	body.position.x += 20
	var t := body.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(body, "modulate:a", 1.0, 0.18)
	t.tween_property(body, "position:x", 0.0, 0.22)
	var session := ReleaseSessionService.lookup(self)
	if session != null:
		session.sound("click")


## Stores a table or camera preference and hands it to the running match.
func set_preference(key: String, value: Variant) -> void:
	preload("res://scripts/view/settings/table_preferences.gd").store(key, value)
	if hud != null and hud.has_method("apply_preference"):
		hud.apply_preference(key, value)


func close() -> void:
	if is_queued_for_deletion():
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.12)
	t.tween_callback(func() -> void:
		closed.emit()
		queue_free())


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
