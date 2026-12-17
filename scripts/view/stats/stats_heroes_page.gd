extends RefCounted
## Heroes: list by time played (left), highlights and a stat table for the
## selected hero (centre), large portrait and the villains this hero has beaten.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const ROW := 64.0


static func build(screen: Control, page: Control, focus: String) -> void:
	var ranking := MatchStats.hero_ranking(screen.rows)
	var list_box := Kit.box(page, Rect2(0, 0, 330, 786), Kit.PANEL, Color(Kit.RIM, 0.7), 14)
	Kit.heading(list_box, "HELDEN · SPIELZEIT", Vector2(18, 14), 280)
	Kit.appear(list_box)
	if ranking.is_empty():
		Kit.body(list_box, "Noch keine Helden gespielt. Nach deiner ersten Partie erscheinen sie hier, sortiert nach Spielzeit.", Rect2(22, 60, 286, 120), 15)
		var empty := Kit.box(page, Rect2(350, 0, 1170, 786), Kit.PANEL, Color(Kit.RIM, 0.7), 14)
		Kit.icon(empty, "hero", Rect2(525, 250, 120, 120))
		Kit.label(empty, "DEIN TEAM WARTET", Rect2(0, 400, 1170, 50), 40, Kit.WHITE, Kit.Draft.title, true)
		return
	var selected := focus if not focus.is_empty() and ranking.any(func(e: Dictionary) -> bool: return e.id == focus) else str(ranking[0].id)
	var detail := Control.new()
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.Layout.place(page, detail, Rect2(350, 0, 1170, 786))
	var scroll := Kit.scroll(list_box, Rect2(10, 52, 314, 724))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.custom_minimum_size.x = 296
	scroll.add_child(column)
	var most := float(ranking[0].seconds)
	var rows: Array[Control] = []
	for i in ranking.size():
		var e: Dictionary = ranking[i]
		var row := _row(screen, e, most)
		column.add_child(row)
		rows.append(row)
		Kit.appear(row, 0.03 * mini(i, 12), 8)
	var show := func(id: String):
		for r in rows:
			r.set_meta("selected", r.get_meta("id") == id)
			r.queue_redraw()
		_detail(screen, detail, id)
	for r in rows:
		var id: String = r.get_meta("id")
		Kit.on_click(r, func(): show.call(id))
	show.call(selected)


static func _row(screen: Control, e: Dictionary, most: float) -> Control:
	var row := HeroRow.new()
	row.custom_minimum_size = Vector2(296, ROW)
	row.set_meta("id", e.id)
	row.set_meta("selected", false)
	row.ratio = float(e.seconds) / maxf(1.0, most)
	row.caption = MatchStats.hours(int(e.seconds))
	row.tooltip_text = "%s · %d Partien" % [screen.actor_name(e.id), e.matches]
	Kit.portrait(row, str(e.id), Rect2(4, 4, 52, ROW - 8))
	return row


static func _detail(screen: Control, detail: Control, id: String) -> void:
	for child in detail.get_children():
		child.queue_free()
	var rows := MatchStats.for_hero(screen.rows, id)
	var t := MatchStats.totals(rows)
	var hero: Dictionary = screen.db.heroes.get(id, {})
	var centre := Kit.box(detail, Rect2(0, 0, 700, 786), Kit.PANEL, Color(Kit.RIM, 0.7), 14)
	Kit.label(centre, str(hero.get("name", id)).to_upper(), Rect2(24, 14, 520, 56), 46, Kit.WHITE, Kit.Draft.title)
	var teams: Array = hero.get("teams", [])
	Kit.body(centre, " · ".join(teams) if not teams.is_empty() else str(hero.get("expansion", "Grundspiel")), Rect2(26, 68, 600, 22), 14)
	Kit.heading(centre, "STAT-HIGHLIGHTS", Vector2(24, 100))
	var tiles := [
		["clock", "Zeit", t.seconds / 3600.0, func(v: float) -> String: return "%.1f h" % v],
		["matches", "Partien", t.matches, Kit.int_text],
		["trophy", "Siege", t.wins, Kit.int_text],
		["rate", "Quote", t.rate, func(v: float) -> String: return "%d %%" % roundi(v)],
		["streak", "Serie", t.best_streak, Kit.int_text],
	]
	var w := (652.0 - 4 * 10) / 5.0
	for i in tiles.size():
		var e: Array = tiles[i]
		Kit.tile(centre, Rect2(24 + i * (w + 10), 134, w, 140), e[0], e[1], float(e[2]), e[3], 0.04 * i)
	_table(centre, t)
	_beaten(screen, centre, rows)
	var right := Kit.box(detail, Rect2(720, 0, 450, 786), Kit.DEEP, Color(Kit.GOLD, 0.45), 14)
	var art := Kit.portrait(right, id, Rect2(24, 24, 402, 560))
	art.modulate.a = 0.0
	var fade := art.create_tween().set_parallel()
	fade.tween_property(art, "modulate:a", 1.0, 0.35)
	fade.tween_property(art, "position:y", 24.0, 0.45).from(54.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var share: float = 100.0 * t.matches / maxf(1.0, float(screen.rows.size()))
	Kit.label(right, "IN %d %% DEINER PARTIEN" % roundi(share), Rect2(24, 604, 402, 30), 20, Kit.GOLD, null, true)
	var partner := _best_partner(screen, rows, id)
	Kit.body(right, ("Bester Partner: %s" % partner) if not partner.is_empty() else "Gewinne mit einem Partner, um ihn hier zu sehen.", Rect2(34, 640, 382, 44), 15).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var play := Kit.button(right, "ZURÜCK INS MENÜ", Rect2(105, 706, 240, 52), 18, "gold")
	play.tooltip_text = "Statistik schließen und weiterspielen"
	play.pressed.connect(screen.close)


## Statistic | Total | Best | Per match.
static func _table(parent: Control, t: Dictionary) -> void:
	var top := 296.0
	var head := Kit.box(parent, Rect2(24, top, 652, 36), Color("#1c3d66"), Color(Kit.RIM, 0.6), 6)
	var cols := [[16, 250, "STATISTIK"], [266, 120, "GESAMT"], [386, 120, "BESTWERT"], [506, 130, "Ø PRO PARTIE"]]
	for c in cols:
		Kit.label(head, c[2], Rect2(c[0], 6, c[1], 24), 16, Kit.PALE, null, c[0] > 16)
	var n := maxf(1.0, float(t.matches))
	var lines := [
		["civilian", "Zivilisten gerettet", str(t.rescued), str(t.best_rescued), "%.1f" % (t.rescued / n)],
		["thug", "Handlanger besiegt", str(t.thugs), str(t.best_thugs), "%.1f" % (t.thugs / n)],
		["mission", "Missionen erfüllt", str(t.missions), "—", "%.1f" % (t.missions / n)],
		["speed", "Partiedauer", MatchStats.duration(t.seconds), MatchStats.duration(t.fastest_win) if t.fastest_win > 0 else "—", MatchStats.duration(t.avg_seconds)],
		["trophy", "Siege / Niederlagen", "%d / %d" % [t.wins, t.losses], "Serie %d" % t.best_streak, "%d %%" % roundi(t.rate)],
	]
	for i in lines.size():
		var e: Array = lines[i]
		var y := top + 42 + i * 44
		var row := Kit.box(parent, Rect2(24, y, 652, 40), Color("#0a1a33") if i % 2 == 0 else Color("#0d2140"), Color(0, 0, 0, 0), 4)
		Kit.icon(row, e[0], Rect2(10, 6, 28, 28))
		Kit.label(row, e[1], Rect2(46, 8, 220, 24), 17, Kit.WHITE)
		for k in 3:
			Kit.label(row, e[k + 2], Rect2(cols[k + 1][0], 8, cols[k + 1][1], 24), 18, Kit.GOLD if k == 1 else Kit.WHITE, null, true)
		Kit.appear(row, 0.2 + i * 0.05, 8)


static func _beaten(screen: Control, parent: Control, rows: Array) -> void:
	var won := {}
	for r in rows:
		if r.won:
			won[r.villain] = int(won.get(r.villain, 0)) + 1
	Kit.heading(parent, "BEZWUNGENE SCHURKEN · %d" % won.size(), Vector2(24, 584), 400)
	if won.is_empty():
		Kit.body(parent, "Noch kein Sieg mit diesem Helden. Dein erster Sieg füllt dieses Regal.", Rect2(52, 624, 600, 40), 15)
		return
	var x := 24.0
	var ids: Array = won.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return won[a] > won[b])
	for id in ids.slice(0, 9):
		var p := Kit.portrait(parent, id, Rect2(x, 622, 64, 84))
		p.tooltip_text = "%s · %d Siege" % [screen.actor_name(id), won[id]]
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		Kit.label(parent, "×%d" % won[id], Rect2(x, 710, 64, 24), 16, Kit.GOLD, null, true)
		Kit.appear(p, 0.3 + (x - 24) / 72.0 * 0.04, 10)
		x += 72


static func _best_partner(screen: Control, rows: Array, id: String) -> String:
	var partners: Array = []
	for r in rows:
		if r.won:
			for h in r.heroes:
				if h != id:
					partners.append(h)
	var best := MatchStats.most_common(partners)
	return screen.actor_name(best) if not best.is_empty() else ""


## One line of the hero list: portrait, time bar and caption; gold when selected.
class HeroRow extends Control:
	var ratio := 0.0
	var caption := ""
	var _shown := 0.0

	func _ready() -> void:
		var t := create_tween()
		t.tween_property(self, "_shown", ratio, 0.7).set_delay(0.15).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		t.parallel().tween_method(func(_v: float): queue_redraw(), 0.0, 1.0, 0.85)

	func _draw() -> void:
		var on: bool = get_meta("selected", false)
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("#1c3d66") if on else Color("#0a1a33"))
		var bar := Rect2(62, 8, (size.x - 70) * _shown, size.y - 16)
		draw_rect(bar, Color(Kit.PALE, 0.28) if not on else Color(Kit.GOLD, 0.35))
		draw_rect(r, Kit.GOLD if on else Color(Kit.RIM, 0.5), false, 2.0 if on else 1.0)
		Kit.Draft.text(self, Kit.Draft.title, Vector2(70, size.y * 0.5 + 10), caption, 26, size.x - 82, Kit.WHITE)
