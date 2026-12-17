extends RefCounted
## Achievements: three tiers (bronze, silver, gold) each, with progress to the next.
## Tiers reached since the last visit glow and carry a NEU badge.

const Kit := preload("res://scripts/view/stats/stats_kit.gd")


static func build(screen: Control, page: Control) -> void:
	var awards: Array = screen.awards
	var total := MatchStats.tier_count(awards)
	var possible := awards.size() * 3
	var head := Kit.box(page, Rect2(0, 0, 1520, 92), Kit.PANEL, Color(Kit.GOLD, 0.55), 14)
	Kit.icon(head, "trophy", Rect2(22, 16, 60, 60), Kit.GOLD)
	Kit.label(head, "ERFOLGE", Rect2(98, 10, 300, 42), 34, Kit.WHITE, Kit.Draft.title)
	Kit.body(head, "Jeder Erfolg hat drei Stufen: Bronze, Silber und Gold.", Rect2(100, 54, 600, 24), 14)
	Kit.counter(head, float(total), Rect2(1060, 10, 120, 46), 42, Kit.int_text, Kit.GOLD, 0.1, false).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Kit.label(head, "/ %d STUFEN" % possible, Rect2(1188, 20, 200, 32), 22, Kit.PALE)
	Kit.bar(head, Rect2(1060, 62, 436, 14), float(total) / maxf(1.0, float(possible)), Kit.GOLD, 0.2)
	Kit.appear(head)
	var scroll := Kit.scroll(page, Rect2(0, 106, 1520, 680))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(grid)
	var ordered: Array = awards.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var fa: bool = screen.fresh.has(a.id)
		var fb: bool = screen.fresh.has(b.id)
		return fa and not fb if fa != fb else float(a.tier) + float(a.progress) > float(b.tier) + float(b.progress))
	for i in ordered.size():
		var card := _card(ordered[i], screen.fresh.has(ordered[i].id))
		grid.add_child(card)
		Kit.appear(card, 0.04 * i, 12)


static func _card(a: Dictionary, is_new: bool) -> Control:
	var tier := int(a.tier)
	var card := Control.new()
	card.custom_minimum_size = Vector2(492, 160)
	var rim: Color = Kit.TIERS[tier] if tier > 0 else Color(Kit.RIM, 0.6)
	Kit.box(card, Rect2(0, 0, 492, 160), Kit.PANEL if tier > 0 else Color("#081830dd"), rim, 12)
	var medal := Medal.new()
	medal.tier = tier
	medal.kind = str(a.icon)
	Kit.Layout.place(card, medal, Rect2(16, 22, 112, 112))
	Kit.label(card, str(a.title).to_upper(), Rect2(144, 14, 260, 32), 26, Kit.WHITE if tier > 0 else Kit.PALE, Kit.Draft.title)
	for s in 3:
		Kit.icon(card, "star", Rect2(410 + s * 24, 18, 22, 22), Kit.TIERS[s + 1] if s < tier else Color("#2a4262"))
	var next := int(a.next)
	var line := ("Alle Stufen erreicht · " + MatchStats.value_text(a)) if next < 0 else "%s · Stufe %s" % [MatchStats.target_text(a, next), Kit.TIER_NAMES[tier + 1]]
	Kit.body(card, line, Rect2(146, 50, 330, 40), 14)
	var color: Color = Kit.TIERS[mini(tier + 1, 3)]
	Kit.bar(card, Rect2(146, 104, 250, 16), float(a.progress), color, 0.3)
	var progress := "%s / %s" % [MatchStats.value_text(a), (MatchStats.clock(next) if a.id == "speed" else str(next))] if next >= 0 else "GOLD"
	Kit.label(card, progress, Rect2(402, 96, 80, 30), 17, Kit.GOLD, null, true)
	Kit.body(card, Kit.TIER_NAMES[tier].to_upper() if tier > 0 else "NOCH OFFEN", Rect2(146, 126, 200, 22), 12, rim)
	if is_new:
		var tag := Kit.label(card, "NEU", Rect2(424, 128, 52, 22), 14, Kit.INK, null, true)
		tag.add_theme_stylebox_override("normal", Kit.Draft.panel(Kit.GOLD, Kit.GOLD, 4))
		var glow := card.create_tween().set_loops(4)
		glow.tween_property(card, "modulate", Color(1.25, 1.2, 1.0), 0.45)
		glow.tween_property(card, "modulate", Color.WHITE, 0.45)
	card.tooltip_text = "\n".join(a.targets.map(func(v: int) -> String: return MatchStats.target_text(a, v)))
	Kit.hover_lift(card)
	return card


## Round medal in the tier colour with the achievement's icon.
class Medal extends Control:
	var tier := 0
	var kind := ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := Kit.icon(self, kind, Rect2(28, 28, 56, 56), Kit.INK if tier > 0 else Color("#7f9bbd"))
		if tier == 0:
			icon.modulate = Color(0.55, 0.62, 0.75, 0.8)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		var color: Color = Kit.TIERS[tier]
		draw_circle(c, r, Color(color, 0.25 if tier == 0 else 0.35))
		draw_circle(c, r * 0.84, color if tier > 0 else Color("#16304f"))
		draw_arc(c, r * 0.84, 0, TAU, 48, Color(1, 1, 1, 0.45 if tier > 0 else 0.15), 2.0, true)
		if tier > 0:
			draw_circle(c + Vector2(-r * 0.25, -r * 0.3), r * 0.22, Color(1, 1, 1, 0.18))
