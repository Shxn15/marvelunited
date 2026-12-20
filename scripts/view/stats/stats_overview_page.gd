extends RefCounted
## Overview: agent rank with XP, stat highlights, recent form, next goals,
## personal records and the favourite hero.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")


static func build(screen: Control, page: Control) -> void:
	var t: Dictionary = screen.totals
	var rows: Array = screen.rows
	_rank(page, rows, t)
	Kit.heading(page, "STAT-HIGHLIGHTS", Vector2(0, 166))
	var tiles := [
		["clock", "Spielzeit", t.seconds / 3600.0, func(v: float) -> String: return "%.1f h" % v],
		["matches", "Partien", t.matches, Kit.int_text],
		["trophy", "Siege", t.wins, Kit.int_text],
		["rate", "Siegquote", t.rate, func(v: float) -> String: return "%d %%" % roundi(v)],
		["streak", "Beste Serie", t.best_streak, Kit.int_text],
		["skull", "Schurken besiegt", t.villains_beaten, Kit.int_text],
	]
	var w := (980.0 - 5 * 12) / 6.0
	for i in tiles.size():
		var e: Array = tiles[i]
		Kit.tile(page, Rect2(i * (w + 12), 200, w, 160), e[0], e[1], float(e[2]), e[3], 0.05 * i)
	_form(page, rows)
	_goals(screen, page)
	_records(page, t)
	_favourite(screen, page, rows)


static func _rank(page: Control, rows: Array, t: Dictionary) -> void:
	var r := MatchStats.rank(rows)
	var box := Kit.box(page, Rect2(0, 0, 980, 150), Kit.PANEL, Color(Kit.GOLD, 0.6), 14)
	var emblem := Emblem.new()
	emblem.level = int(r.level)
	Kit.Layout.place(box, emblem, Rect2(22, 14, 122, 122))
	Kit.label(box, "AGENTENRANG", Rect2(166, 14, 300, 22), 15, Kit.PALE)
	Kit.label(box, str(r.name).to_upper(), Rect2(164, 34, 460, 52), 44, Kit.WHITE, Kit.Draft.title)
	Kit.bar(box, Rect2(168, 94, 560, 18), float(r.into) / float(r.needed), Kit.GOLD, 0.25)
	Kit.body(box, "%d / %d XP bis Stufe %d  ·  %s XP gesamt" % [r.into, r.needed, int(r.level) + 1, Kit.int_text(r.xp)], Rect2(168, 116, 560, 22), 14)
	var streak := Kit.box(box, Rect2(760, 18, 200, 114), Kit.DEEP, Color(Kit.RIM, 0.6), 10)
	Kit.icon(streak, "streak", Rect2(14, 22, 64, 64))
	Kit.label(streak, "AKTUELLE SERIE", Rect2(84, 18, 110, 20), 13, Kit.PALE)
	Kit.counter(streak, float(t.current_streak), Rect2(84, 38, 110, 44), 40, Kit.int_text, Kit.GOLD, 0.3, false)
	Kit.body(streak, "Siege in Folge", Rect2(84, 82, 110, 20), 12)
	box.tooltip_text = "XP pro Partie: Sieg 100, Niederlage 35, +2 je Rettung und Handlanger, +10 je Mission."
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	Kit.appear(box)


static func _form(page: Control, rows: Array) -> void:
	Kit.heading(page, "FORM · LETZTE 10 PARTIEN", Vector2(0, 380), 500)
	var recent: Array = rows.slice(maxi(0, rows.size() - 10))
	for i in 10:
		var rect := Rect2(i * 98, 414, 88, 44)
		if i >= recent.size():
			var empty := Kit.box(page, rect, Color("#0a1a33aa"), Color(Kit.RIM, 0.35), 8)
			Kit.label(empty, "–", Rect2(0, 6, 88, 30), 20, Color(Kit.PALE, 0.4), null, true)
			continue
		var r: Dictionary = recent[i]
		var color: Color = Kit.GOLD if r.scored else Kit.WIN if r.won else Kit.LOSS
		var pip := Kit.box(page, rect, Color(color, 0.22), color, 8)
		Kit.label(pip, "%d PKT." % r.points if r.scored else "SIEG" if r.won else "NIEDERL.", Rect2(0, 10, 88, 24), 16, color, null, true)
		pip.tooltip_text = "%s gegen %s\n%s · %s" % ["%d Punkte" % r.points if r.scored else "Sieg" if r.won else "Niederlage", _name(page, r.villain), MatchStats.date(r.date), MatchStats.duration(r.seconds)]
		pip.mouse_filter = Control.MOUSE_FILTER_PASS
		Kit.appear(pip, 0.3 + i * 0.04, 10)


static func _goals(screen: Control, page: Control) -> void:
	Kit.heading(page, "NÄCHSTE ZIELE", Vector2(0, 476))
	var goals := MatchStats.next_goals(screen.awards, 3)
	var w := (980.0 - 2 * 12) / 3.0
	for i in goals.size():
		var a: Dictionary = goals[i]
		var card := Kit.box(page, Rect2(i * (w + 12), 510, w, 130), Kit.DEEP, Color(Kit.RIM, 0.6), 10)
		Kit.icon(card, str(a.icon), Rect2(14, 16, 44, 44), Kit.TIERS[int(a.tier) + 1] if int(a.tier) < 3 else Kit.GOLD)
		Kit.label(card, str(a.title).to_upper(), Rect2(70, 12, w - 84, 26), 20)
		Kit.body(card, "%s · Stufe %s" % [MatchStats.target_text(a, int(a.next)), Kit.TIER_NAMES[int(a.tier) + 1]], Rect2(70, 40, w - 84, 40), 13)
		Kit.bar(card, Rect2(14, 92, w - 100, 14), float(a.progress), Kit.TIERS[int(a.tier) + 1], 0.4 + i * 0.1)
		Kit.label(card, "%d %%" % roundi(100.0 * float(a.progress)), Rect2(w - 80, 84, 66, 28), 20, Kit.GOLD, null, true)
		Kit.on_click(card, func(): screen.open_page(4))
		card.tooltip_text = "Zu den Erfolgen"
		Kit.hover_lift(card)
		Kit.appear(card, 0.35 + i * 0.06)


static func _records(page: Control, t: Dictionary) -> void:
	Kit.heading(page, "PERSÖNLICHE REKORDE", Vector2(0, 656))
	var records := [
		["speed", "Schnellster Sieg", MatchStats.duration(t.fastest_win) if t.fastest_win > 0 else "—"],
		["civilian", "Meiste Rettungen", str(t.best_rescued) if t.matches > 0 else "—"],
		["thug", "Meiste Handlanger", str(t.best_thugs) if t.matches > 0 else "—"],
		["mission", "Missionen gesamt", str(t.missions)],
	]
	var w := (980.0 - 3 * 12) / 4.0
	for i in records.size():
		var e: Array = records[i]
		var chip := Kit.box(page, Rect2(i * (w + 12), 690, w, 96), Kit.DEEP, Color(Kit.RIM, 0.6), 10)
		Kit.icon(chip, e[0], Rect2(14, 24, 48, 48))
		Kit.label(chip, str(e[1]).to_upper(), Rect2(74, 18, w - 84, 22), 14, Kit.PALE)
		Kit.label(chip, e[2], Rect2(74, 40, w - 84, 40), 30, Kit.WHITE, Kit.Draft.title)
		Kit.appear(chip, 0.45 + i * 0.05)


static func _favourite(screen: Control, page: Control, rows: Array) -> void:
	var box := Kit.box(page, Rect2(1000, 0, 520, 786), Kit.PANEL, Color(Kit.RIM, 0.7), 14)
	Kit.appear(box, 0.1)
	var ranking := MatchStats.hero_ranking(rows)
	if ranking.is_empty():
		Kit.heading(box, "LIEBLINGSHELD", Vector2(24, 20))
		Kit.icon(box, "trophy", Rect2(200, 220, 120, 120), Color(Kit.GOLD, 0.6))
		Kit.label(box, "NOCH KEINE PARTIE", Rect2(20, 370, 480, 40), 30, Kit.WHITE, Kit.Draft.title, true)
		Kit.body(box, "Spiel deine erste Partie: Hier erscheinen dann dein Lieblingsheld, deine Rekorde und dein Rang. Trainingspartien zählen nicht.", Rect2(60, 420, 400, 90), 15)
		return
	var fav: Dictionary = ranking[0]
	Kit.heading(box, "LIEBLINGSHELD", Vector2(24, 20))
	var art := Kit.portrait(box, str(fav.id), Rect2(40, 62, 440, 520))
	art.pivot_offset = art.size * 0.5
	art.scale = Vector2.ONE * 0.94
	art.create_tween().tween_property(art, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Kit.label(box, screen.actor_name(fav.id).to_upper(), Rect2(30, 596, 460, 56), 44, Kit.WHITE, Kit.Draft.title, true)
	Kit.body(box, "%s gespielt · %d Partien · %d %% Siege" % [MatchStats.hours(fav.seconds), fav.matches, roundi(100.0 * fav.wins / maxi(1, fav.matches))], Rect2(30, 652, 460, 24), 15).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var open := Kit.button(box, "HELDENPROFIL", Rect2(150, 700, 220, 52), 19, "gold")
	var id := str(fav.id)
	open.pressed.connect(func(): screen.open_page(1, id))


static func _name(page: Control, id: String) -> String:
	var node: Node = page
	while node != null and not node.has_method("actor_name"):
		node = node.get_parent()
	return node.actor_name(id) if node != null else id


## Gold rank badge with the level number.
class Emblem extends Control:
	var level := 1
	var _spin := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := create_tween()
		t.tween_property(self, "_spin", 1.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_callback(queue_redraw)

	func _process(_delta: float) -> void:
		if _spin < 1.0:
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in 6:
			var a := TAU * i / 6.0 + (1.0 - _spin) * PI
			outer.append(c + Vector2.UP.rotated(a) * r * _spin)
			inner.append(c + Vector2.UP.rotated(a) * r * 0.8 * _spin)
		if _spin <= 0.05:
			return
		draw_colored_polygon(outer, Kit.GOLD)
		draw_colored_polygon(inner, Color("#0b2140"))
		var font: Font = Kit.Draft.title
		var text := str(level)
		var fs := int(r * (0.95 if text.length() < 3 else 0.7) * _spin)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w * 0.5, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Kit.GOLD)
		Kit.Draft.text(self, Kit.Draft.bold, c + Vector2(-r, r * 0.72), "STUFE", int(r * 0.22), r * 2, Kit.PALE, true)
