extends RefCounted
## Pieces of the Infinity Gauntlet screen (route and steps also in phoenix_menu.gd): the route of four battles, Thanos's
## glove with the six stones, unlocked power-ups and the rules in four steps.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const STONE_ORDER := ["stone_soul", "stone_reality", "stone_space", "stone_power", "stone_mind", "stone_time"]
const STONE_COLORS := {
	"stone_soul": Color("#ff9a3c"), "stone_reality": Color("#ff4a4a"), "stone_space": Color("#4aa8ff"),
	"stone_power": Color("#b56cff"), "stone_mind": Color("#ffd34a"), "stone_time": Color("#4ce08a"),
}


## The stations: done (portrait + check), current (gold, pulsing), open, and the last
## one with a fixed opponent (`finale`, may be empty).
static func route(parent: Control, rect: Rect2, db: ContentDB, done: Array, current: String, stations := 4, finale := "thanos") -> Control:
	var box := Kit.box(parent, rect, Kit.PANEL, Color(Kit.GOLD, 0.45), 14)
	var line := RouteLine.new()
	line.progress = clampf(done.size() / float(stations - 1), 0.0, 1.0)
	Kit.Layout.place(box, line, Rect2(150, 64, rect.size.x - 300, 8))
	var step := (rect.size.x - 300) / float(stations - 1)
	for i in stations:
		var x := 150 + i * step
		var id := ""
		var state := "locked"
		var caption := "OFFEN"
		if i < done.size():
			id = done[i]
			state = ""
			caption = str(db.villains.get(id, {}).get("name", id)).to_upper()
		elif i == done.size():
			id = current
			state = "selected"
			caption = str(db.villains.get(id, {}).get("name", id)).to_upper() if not id.is_empty() else "WÄHLEN"
		var last := i == stations - 1 and not finale.is_empty()
		if last:
			id = finale
			caption = str(db.villains[finale].name).to_upper()
			if state == "locked":
				state = "dim"
		var p: Control = Kit.portrait(box, id, Rect2(x - 38, 16, 76, 100), state) if not id.is_empty() else null
		if p == null:
			var empty := Kit.box(box, Rect2(x - 38, 16, 76, 100), Color("#0a1a33"), Color(Kit.RIM, 0.6), 10)
			Kit.label(empty, "?", Rect2(0, 24, 76, 50), 40, Color(Kit.PALE, 0.5), Kit.Draft.title, true)
			p = empty
		if state == "selected":
			_pulse(p)
		if i < done.size():
			Kit.icon(box, "check", Rect2(x + 18, 8, 30, 30), Kit.GOLD)
		Kit.label(box, ("KAMPF %d" % (i + 1)) if not last else "FINALE", Rect2(x - 90, 118, 180, 20), 14, Kit.GOLD if i == done.size() else Kit.PALE, null, true)
		Kit.label(box, caption, Rect2(x - 110, 136, 220, 24), 17, Kit.WHITE if i <= done.size() else Color(Kit.PALE, 0.6), null, true)
		Kit.appear(p, 0.1 + i * 0.08, 14)
	return box


static func _pulse(node: Control) -> void:
	node.pivot_offset = node.size * 0.5
	var t := node.create_tween().set_loops()
	t.tween_property(node, "scale", Vector2.ONE * 1.06, 0.7).set_trans(Tween.TRANS_SINE)
	t.tween_property(node, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_SINE)


## Six stone slots; Thanos's stones glow, the others are dark.
static func glove(parent: Control, rect: Rect2, gems: Dictionary, held: Array) -> Control:
	var box := Kit.box(parent, rect, Kit.DEEP, Color(Kit.SCARLET, 0.5), 14)
	Kit.heading(box, "THANOS' HANDSCHUH", Vector2(20, 14), 300)
	Kit.counter(box, float(held.size()), Rect2(rect.size.x - 160, 6, 80, 40), 36, Kit.int_text, Kit.LOSS, 0.2, false).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Kit.label(box, "/ 6", Rect2(rect.size.x - 74, 14, 60, 30), 22, Kit.PALE)
	Kit.bar(box, Rect2(20, 52, rect.size.x - 40, 10), held.size() / 6.0, Kit.LOSS, 0.3)
	var w := (rect.size.x - 40 - 2 * 10) / 3.0
	for i in STONE_ORDER.size():
		var id: String = STONE_ORDER[i]
		var gem: Dictionary = gems.get(id, {})
		var has := held.has(id)
		var cell := Kit.box(box, Rect2(20 + (i % 3) * (w + 10), 76 + int(i / 3.0) * 122, w, 112),
			Color(STONE_COLORS[id], 0.22) if has else Color("#0a1a33"), STONE_COLORS[id] if has else Color(Kit.RIM, 0.4), 10)
		var art := TextureRect.new()
		art.texture = load(str(gem.get("art", "")))
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.modulate = Color.WHITE if has else Color(0.3, 0.35, 0.45, 0.8)
		Kit.Layout.place(cell, art, Rect2(8, 6, w - 16, 66))
		Kit.label(cell, str(gem.get("name", id)).to_upper(), Rect2(4, 74, w - 8, 18), 13, Kit.WHITE if has else Kit.PALE, null, true)
		Kit.label(cell, "BEI THANOS" if has else "FREI", Rect2(4, 90, w - 8, 16), 11, STONE_COLORS[id] if has else Color(Kit.PALE, 0.6), null, true)
		cell.tooltip_text = "%s\nIm Finale: %s" % [gem.get("name", id), gem.get("special", {}).get("text", "")]
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		Kit.appear(cell, 0.25 + i * 0.07, 10)
		if has:
			var glow := cell.create_tween().set_loops()
			glow.tween_property(art, "modulate", Color(1.35, 1.35, 1.35), 0.9).set_delay(i * 0.15)
			glow.tween_property(art, "modulate", Color.WHITE, 0.9)
	return box


static func powers(parent: Control, rect: Rect2, all: Array, unlocked: Array) -> Control:
	var box := Kit.box(parent, rect, Kit.DEEP, Color(Kit.RIM, 0.6), 14)
	Kit.heading(box, "POWER-UPS · %d FREI" % unlocked.size(), Vector2(20, 14), 360)
	if unlocked.is_empty():
		Kit.body(box, "Noch keine. Pro Kampf könnt ihr zwei freischalten: eins mit den angezeigten Aktionen, eins mit allen drei Missionen. Im Finale helfen sie euch.", Rect2(22, 50, rect.size.x - 44, 90), 14)
		return box
	var x := 20.0
	for p in all:
		if not unlocked.has(int(p.id)):
			continue
		var art := TextureRect.new()
		art.texture = load(str(p.art))
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.tooltip_text = "Power-up %d" % int(p.id)
		Kit.Layout.place(box, art, Rect2(x, 52, 70, 90))
		Kit.appear(art, 0.4, 8)
		x += 78
	return box


static func rules(parent: Control, rect: Rect2, finale: bool) -> Control:
	var list := [
		"Vier Kämpfe hintereinander: drei gegen Schurken eurer Wahl, dann das Finale gegen Thanos.",
		"In jedem Masterplan-Stapel liegen drei Infinity-Steine. Kommt einer an die Reihe, nimmt Thanos ihn. Verliert ihr, bekommt er alle übrigen.",
		"Schaltet Power-ups frei: eins über Aktionen, eins mit allen drei Missionen.",
		"Hat Thanos alle sechs Steine, ist die Kampagne verloren.",
	]
	if finale:
		list = [
			"Thanos mischt seine Steine in sein Deck. Jeder Stein löst seinen Effekt aus.",
			"Eure freigeschalteten Power-ups gelten ab jetzt.",
			"Wer K.O. geht, scheidet aus. Im nächsten Zug wählt ihr Ersatz und Startort.",
			"So viele K.O. wie Starthelden bedeuten das Ende.",
		]
	return steps(parent, rect, list)


## The rules of a campaign in a few numbered steps.
static func steps(parent: Control, rect: Rect2, list: Array) -> Control:
	var box := Kit.box(parent, rect, Kit.PANEL, Color(Kit.RIM, 0.7), 14)
	Kit.heading(box, "SO FUNKTIONIERT'S", Vector2(20, 14))
	var y := 52.0
	for i in list.size():
		var n := Kit.label(box, str(i + 1), Rect2(20, y, 34, 34), 22, Kit.INK, Kit.Draft.title, true)
		n.add_theme_stylebox_override("normal", Kit.Draft.panel(Kit.GOLD, Kit.GOLD, 6))
		var text := Kit.body(box, list[i], Rect2(66, y + 2, rect.size.x - 86, 20), 14, Kit.WHITE)
		text.size.y = text.get_minimum_size().y
		Kit.appear(n, 0.2 + i * 0.08, 8)
		Kit.appear(text, 0.2 + i * 0.08, 8)
		y += maxf(44.0, text.size.y + 14.0)
	return box


## Gold line between the stations; fills up to the current battle.
class RouteLine extends Control:
	var progress := 0.0
	var _shown := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := create_tween()
		t.tween_method(func(v: float):
			_shown = v
			queue_redraw(), 0.0, progress, 0.9).set_delay(0.2).set_trans(Tween.TRANS_CUBIC)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1c3d66"))
		draw_rect(Rect2(0, 0, size.x * _shown, size.y), Kit.GOLD)
