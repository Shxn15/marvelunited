extends RefCounted
## The score attack ends with a review instead of the usual victory/defeat.
const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Parts := preload("res://scripts/view/end/end_parts.gd")
const QUIPS := [
	"Das war schlimmer als mein erster Filmauftritt. Und da hatte ich nicht mal einen Mund.",
	"Ich hätte euch eine Urkunde gedruckt. Aber der Drucker hat auch aufgegeben.",
	"Für die Straße reicht’s. Bleibt auf dem Gehweg.",
	"Fast wäre ich ins Schwitzen gekommen. Fast.",
	"Ich klatsche ganz langsam. Hört ihr das? Das ist Respekt.",
	"Moment. Wer von euch hat die Zahlen im Quellcode geändert?"
]


static func present(parent: Control, g: GameController) -> void:
	var value := g.points()
	var s := g.score
	var tier := 0
	for boundary in [0, 10, 25, 40, 50]:
		if value >= boundary:
			tier += 1
	var title := Parts.slam(parent, "DEADPOOL HAT GENUG!", Rect2(140, 27, 1320, 114), 98, Kit.GOLD, 0.1, parent)
	title.name = "ScoreFinal"
	var line := Kit.body(parent, "„%s“" % QUIPS[tier], Rect2(155, 159, 1290, 58), 22, Kit.WHITE)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Kit.appear(line, 0.8, 8)
	var panel := Kit.box(parent, Rect2(40, 236, 480, 560), Kit.PANEL, Color(Kit.GOLD, 0.7), 16)
	Kit.heading(panel, "DEADPOOLS URTEIL", Vector2(26, 19))
	var face := Kit.portrait(panel, g.villain.id, Rect2(128, 62, 224, 294))
	face.pivot_offset = face.size * 0.5
	face.rotation = -0.07
	Kit.appear(face, 0.17, 26)
	var ribbon := HudSkin.picture(panel, preload("res://assets/gui/deadpool/ribbon.svg"), Rect2(30, 293, 420, 125))
	ribbon.pivot_offset = ribbon.size / 2
	var rank := Kit.label(ribbon, g.score_rank(), Rect2(52, 33, 306, 57), 35, Kit.GOLD, Kit.Draft.title, true)
	rank.pivot_offset = rank.size / 2
	rank.rotation = -0.064
	ribbon.modulate.a = 0.0
	var pop := ribbon.create_tween().set_parallel()
	pop.tween_property(ribbon, "modulate:a", 1.0, 0.12).set_delay(1.0)
	pop.tween_property(ribbon, "scale", Vector2.ONE, 0.26).from(Vector2.ONE * 1.54).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(1.0)
	var number := Kit.counter(panel, value, Rect2(20, 397, 440, 105), 100, Kit.int_text, Kit.GOLD, 0.2)
	number.name = "FinalPoints"
	Kit.label(panel, "PUNKTE", Rect2(16, 503, 448, 32), 21, Kit.WHITE, Kit.Draft.title, true)
	var ledger := Kit.box(parent, Rect2(540, 236, 500, 560), Kit.DEEP, Color(Kit.RIM, 0.7), 16)
	Kit.heading(ledger, "EURE ABRECHNUNG", Vector2(24, 19))
	var facts := [
		["civilian", "Zivilisten gerettet", g.rescued_total, 1],
		["thug", "Handlanger besiegt", g.defeated_total, 1],
		["mission", "Bedrohungen beseitigt", s.clears - s.jackpots, 5],
		["team", "Verschwendung eurer Joker", s.jackpots, 10],
		["skull", "Helden ausgeschieden", s.eliminated, -10]
	]
	for i in facts.size():
		var f: Array = facts[i]
		var row := Kit.box(ledger, Rect2(18, 68 + 79 * i, 464, 72), Kit.PANEL, Color(Kit.RIM, 0.4), 7)
		Kit.icon(row, f[0], Rect2(13, 15, 42, 42))
		Kit.label(row, f[1], Rect2(70, 7, 282, 29), 18, Kit.WHITE)
		Kit.label(row, "%d × %d" % [f[2], f[3]], Rect2(70, 37, 235, 24), 15, Kit.PALE)
		var pts: int = f[2] * f[3]
		Kit.label(row, "%+d" % pts if pts != 0 else "0", Rect2(354, 10, 94, 51), 36,
			Kit.LOSS if pts < 0 else Kit.GOLD if pts > 0 else Kit.PALE, HudSkin.count_font, true)
		Kit.appear(row, 0.18 + i * 0.085, 12)
	Kit.body(ledger, "Deadpool hat sich %d-mal regeneriert.\n%s" % [s.heals, str(g.game_over_reason).get_slice(" · ", 0)], Rect2(30, 478, 440, 68), 16)
