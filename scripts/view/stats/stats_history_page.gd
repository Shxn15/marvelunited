extends RefCounted
## Chronicle: every match as a card, newest first, filterable by result.
## Personal bests are marked REKORD.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const FILTERS := ["ALLE", "SIEGE", "NIEDERLAGEN", "PUNKTEJAGD"]


static func build(screen: Control, page: Control) -> void:
	var list := Control.new()
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.Layout.place(page, list, Rect2(0, 70, 1520, 716))
	var buttons: Array[Button] = []
	for i in FILTERS.size():
		var b := Kit.button(page, FILTERS[i], Rect2(i * 168, 0, 160, 50), 18, "gold" if i == 0 else "flat")
		buttons.append(b)
	var count := Kit.label(page, "", Rect2(700, 10, 600, 32), 20, Kit.PALE)
	var render := func(mode: int):
		for i in buttons.size():
			Kit.Draft.style(buttons[i], 18, "gold" if i == mode else "flat")
		_fill(screen, list, mode, count)
	for i in buttons.size():
		var mode := i
		buttons[i].pressed.connect(func(): render.call(mode))
	render.call(0)


static func _fill(screen: Control, list: Control, mode: int, count: Label) -> void:
	for child in list.get_children():
		child.queue_free()
	var rows: Array = screen.rows.duplicate()
	rows.reverse()
	if mode == 1:
		rows = rows.filter(func(r: Dictionary) -> bool: return r.won)
	elif mode == 2:
		rows = rows.filter(func(r: Dictionary) -> bool: return not r.won and not r.scored)
	elif mode == 3:
		rows = rows.filter(func(r: Dictionary) -> bool: return r.scored)
	count.text = "%d PARTIEN" % rows.size()
	if rows.is_empty():
		var box := Kit.box(list, Rect2(0, 0, 1520, 200), Kit.PANEL, Color(Kit.RIM, 0.7), 14)
		Kit.label(box, "HIER IST NOCH NICHTS", Rect2(0, 60, 1520, 46), 36, Kit.WHITE, Kit.Draft.title, true)
		Kit.body(box, "Jede abgeschlossene Partie bekommt hier eine eigene Karte.", Rect2(460, 112, 600, 30), 15).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var t: Dictionary = screen.totals
	var scroll := Kit.scroll(list, Rect2(0, 0, 1520, 716))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.custom_minimum_size.x = 1500
	scroll.add_child(column)
	for i in rows.size():
		var card := _card(screen, rows[i], t)
		column.add_child(card)
		if i < 10:
			Kit.appear(card, 0.04 * i, 12)


static func _card(screen: Control, r: Dictionary, t: Dictionary) -> Control:
	var card := Control.new()
	card.custom_minimum_size = Vector2(1500, 104)
	var color: Color = Kit.GOLD if r.scored else Kit.WIN if r.won else Kit.LOSS
	Kit.box(card, Rect2(0, 0, 1500, 104), Kit.PANEL, Color(color, 0.55), 12)
	var stripe := Kit.box(card, Rect2(0, 0, 150, 104), Color(color, 0.2), color, 12)
	Kit.label(stripe, "%d PKT." % r.points if r.scored else "SIEG" if r.won else "NIEDERLAGE", Rect2(0, 22, 150, 34), 26 if r.won else 21, color, Kit.Draft.title, true)
	Kit.body(stripe, MatchStats.date(r.date), Rect2(8, 60, 134, 22), 12).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Kit.portrait(card, r.villain, Rect2(166, 8, 66, 88))
	Kit.label(card, "GEGEN " + screen.actor_name(r.villain).to_upper(), Rect2(246, 12, 380, 32), 24, Kit.WHITE)
	var reason: String = r.reason if not r.reason.is_empty() else ("Partie gewonnen." if r.won else "")
	Kit.body(card, reason, Rect2(248, 46, 390, 48), 13)
	var x := 660.0
	for h in r.heroes:
		var p := Kit.portrait(card, h, Rect2(x, 14, 56, 76))
		p.tooltip_text = screen.actor_name(h)
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		x += 62
	var stats := [["clock", MatchStats.duration(r.seconds)], ["civilian", str(r.rescued)], ["thug", str(r.thugs)], ["mission", str(r.missions)]]
	for i in stats.size():
		var sx := 920 + i * 110
		Kit.icon(card, stats[i][0], Rect2(sx, 34, 34, 34))
		Kit.label(card, stats[i][1], Rect2(sx + 40, 34, 66, 34), 24, Kit.WHITE, Kit.Draft.title)
	var badges: PackedStringArray = []
	if r.won and r.seconds > 0 and r.seconds == t.fastest_win:
		badges.append("REKORD · SCHNELLSTER SIEG")
	if r.rescued > 0 and r.rescued == t.best_rescued:
		badges.append("REKORD · RETTUNGEN")
	if not badges.is_empty():
		var tag := Kit.label(card, "  ★  ".join(badges), Rect2(930, 4, 520, 22), 13, Kit.INK)
		tag.add_theme_stylebox_override("normal", Kit.Draft.panel(Kit.GOLD, Kit.GOLD, 4))
		tag.size.x = tag.get_minimum_size().x + 16
	if not r.get("replay", {}).is_empty():
		var watch := Kit.button(card, "ANSEHEN", Rect2(1370, 30, 116, 46), 16)
		watch.name = "Watch"
		watch.tooltip_text = "Diese Partie Schritt für Schritt nachspielen"
		watch.pressed.connect(func() -> void:
			if MatchHistory.replay_matches(screen.db, r.replay):
				watch_match(screen, r)
			else:
				watch.disabled = true
				watch.text = "VERALTET"
				watch.tooltip_text = "Diese Partie wurde mit einer älteren Version gespielt und läuft mit den heutigen Regeln anders ab.")
	card.tooltip_text = "Orte: " + ", ".join(r.locations.map(func(id: String) -> String: return str(screen.db.locations.get(id, {}).get("name", id))))
	return card


## Opens the replay viewer (replay_bar.gd) for a recorded match.
static func watch_match(screen: Control, r: Dictionary) -> void:
	var session := ReleaseSessionService.lookup(screen)
	if session == null:
		return
	var replay: Dictionary = r.replay
	session.watch = {"seed": int(replay.get("seed", 0)), "scenario": replay.get("scenario", {}),
		"journal": replay.get("journal", []), "position": 0}
	screen.get_tree().reload_current_scene()
