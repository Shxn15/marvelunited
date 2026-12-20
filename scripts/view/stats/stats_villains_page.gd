extends RefCounted
## Villains as a collection album: beaten villains in full colour, faced ones
## dimmed, unknown ones locked. The right panel shows the selected villain.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const TILE := Vector2(128, 172)


static func build(screen: Control, page: Control, focus: String) -> void:
	var ids: Array = screen.album_villains()
	var beatable := ids.filter(func(id): return screen.db.villains[id].get("mode") != "score")
	var beaten: Array = ids.filter(func(id: String) -> bool: return screen.rows.any(func(r: Dictionary) -> bool: return r.won and r.villain == id))
	var head := Kit.box(page, Rect2(0, 0, 1000, 92), Kit.PANEL, Color(Kit.GOLD, 0.55), 14)
	Kit.label(head, "SCHURKEN-ALBUM", Rect2(22, 10, 400, 40), 32, Kit.WHITE, Kit.Draft.title)
	Kit.body(head, "Besiege jeden Schurken mindestens einmal, um das Album zu vervollständigen.", Rect2(24, 52, 560, 24), 14)
	Kit.counter(head, float(beaten.size()), Rect2(640, 8, 130, 48), 42, Kit.int_text, Kit.GOLD, 0.1, false).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Kit.label(head, "/ %d BEZWUNGEN" % beatable.size(), Rect2(778, 18, 200, 34), 22, Kit.PALE)
	Kit.bar(head, Rect2(640, 62, 336, 14), float(beaten.size()) / maxf(1.0, float(ids.size())), Kit.GOLD, 0.2)
	Kit.appear(head)
	var album := Kit.box(page, Rect2(0, 106, 1000, 680), Kit.PANEL, Color(Kit.RIM, 0.7), 14)
	var scroll := Kit.scroll(album, Rect2(14, 14, 976, 652))
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.custom_minimum_size.x = 950
	scroll.add_child(grid)
	var detail := Control.new()
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.Layout.place(page, detail, Rect2(1020, 0, 500, 786))
	var cards: Array = []
	for i in ids.size():
		var id: String = ids[i]
		var card := _card(screen, id)
		grid.add_child(card)
		cards.append(card)
		Kit.appear(card, 0.02 * mini(i, 24), 10)
	var show := func(id: String):
		for c in cards:
			var p: Kit.Portrait = c.get_meta("portrait")
			p.state = "selected" if c.get_meta("id") == id else str(c.get_meta("state"))
			p.queue_redraw()
		_detail(screen, detail, id)
	for c in cards:
		var id: String = c.get_meta("id")
		Kit.on_click(c, func(): show.call(id))
	var first: String = focus if ids.has(focus) else (beaten[0] if not beaten.is_empty() else (ids[0] if not ids.is_empty() else ""))
	if not first.is_empty():
		show.call(first)


static func _card(screen: Control, id: String) -> Control:
	var rows := MatchStats.for_villain(screen.rows, id)
	var wins := rows.filter(func(r: Dictionary) -> bool: return r.won).size()
	var scored := not rows.is_empty() and bool(rows.front().scored)
	var state := "" if wins > 0 or scored else ("dim" if not rows.is_empty() else "locked")
	var card := Control.new()
	card.custom_minimum_size = TILE + Vector2(0, 26)
	card.set_meta("id", id)
	card.set_meta("state", state)
	var p := Kit.portrait(card, id, Rect2(Vector2.ZERO, TILE), state)
	card.set_meta("portrait", p)
	var caption := "%d SIEGE" % wins if wins > 0 else ("%d/%d" % [wins, rows.size()] if not rows.is_empty() else "UNBEKANNT")
	if scored:
		caption = "%d PKT." % rows.map(func(r): return r.points).max()
	Kit.label(card, caption, Rect2(0, TILE.y + 2, TILE.x, 22), 15, Kit.GOLD if wins > 0 else Kit.PALE, null, true)
	if wins > 0:
		Kit.icon(card, "star", Rect2(TILE.x - 30, 6, 24, 24), Kit.GOLD)
	card.tooltip_text = screen.actor_name(id)
	Kit.hover_lift(card)
	return card


static func _detail(screen: Control, detail: Control, id: String) -> void:
	for child in detail.get_children():
		child.queue_free()
	var rows := MatchStats.for_villain(screen.rows, id)
	var t := MatchStats.totals(rows)
	var box := Kit.box(detail, Rect2(0, 0, 500, 786), Kit.DEEP, Color(Kit.SCARLET, 0.5), 14)
	var art := Kit.portrait(box, id, Rect2(110, 22, 280, 360), "" if t.wins > 0 or t.scored > 0 else ("dim" if t.matches > 0 else "locked"))
	art.modulate.a = 0.0
	art.create_tween().tween_property(art, "modulate:a", 1.0, 0.3)
	Kit.label(box, screen.actor_name(id).to_upper(), Rect2(20, 392, 460, 50), 40, Kit.WHITE, Kit.Draft.title, true)
	var status := "PUNKTEJAGD" if t.scored > 0 else "BEZWUNGEN" if t.wins > 0 else ("NOCH UNBESIEGT" if t.matches > 0 else "NOCH NIE GEGENÜBERGETRETEN")
	Kit.label(box, status, Rect2(20, 440, 460, 26), 18, Kit.GOLD if t.wins > 0 else Kit.LOSS, null, true)
	var tiles := [
		["matches", "Partien", t.matches, Kit.int_text],
		["trophy", "Siege", t.wins, Kit.int_text],
		["rate", "Quote", t.rate, func(v: float) -> String: return "%d %%" % roundi(v)],
	]
	if t.scored > 0:
		var scores := rows.map(func(r): return r.points)
		tiles[1] = ["trophy", "Rekord", scores.max(), Kit.int_text]
		tiles[2] = ["star", "Zuletzt", scores.back(), Kit.int_text]
	for i in tiles.size():
		var e: Array = tiles[i]
		Kit.tile(box, Rect2(20 + i * 156, 478, 148, 130), e[0], e[1], float(e[2]), e[3], 0.05 * i)
	var lines: PackedStringArray = []
	if t.scored > 0:
		lines.append("Deadpool bleibt unbesiegbar. Eure Punkte zählen unabhängig von der Siegquote.")
	if t.fastest_win > 0:
		lines.append("Schnellster Sieg: " + MatchStats.duration(t.fastest_win))
	var team: Array = []
	for r in rows:
		if r.won:
			team.append(", ".join(r.heroes.map(func(h: String) -> String: return screen.actor_name(h))))
	var best_team := MatchStats.most_common(team)
	if not best_team.is_empty():
		lines.append("Bestes Team: " + best_team)
	var reasons := MatchStats.most_common(rows.filter(func(r: Dictionary) -> bool: return not r.won and not r.scored).map(func(r: Dictionary) -> String: return r.reason))
	if not reasons.is_empty():
		lines.append("Häufigste Niederlage: " + reasons)
	if lines.is_empty():
		lines.append("Wähle diesen Schurken im Hauptmenü und schreib die erste Zeile seiner Akte." if t.matches == 0 else "Noch kein Sieg. Probier ein anderes Team oder trainiere im Trainingsraum.")
	Kit.body(box, "\n".join(lines), Rect2(30, 626, 440, 150), 15, Kit.WHITE)
