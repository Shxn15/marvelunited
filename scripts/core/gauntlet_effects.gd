extends RefCounted
## Dashboard, threat and master plan effects, including standalone fights.
const Rules := preload("res://scripts/core/villain_rules.gd")
## Ops of the Gauntlet campaign itself. The ops of Thanos and his children live in
## their rule files (scripts/core/villains/<id>.gd) and use the helpers below.
const OPS := ["infinity_stone"]


static func register_into(library: EffectLibrary) -> void:
	for op in OPS:
		library.register(op, execute)


static func execute(g: GameController, p: Dictionary, _ctx: Dictionary) -> void:
	match str(p.op):
		"infinity_stone":
			g.gauntlet.play_stone(g, p.stone)


static func discard_civilians(g: GameController, loc: LocationState, limit := 99) -> int:
	var count := 0
	while count < limit and loc.remove_token(Sym.CIVILIAN):
		count += 1
	if count > 0:
		g.log_msg("  %s · %d Zivilisten abgelegt." % [loc.name, count])
		g.cue({"kind":"discard_tokens", "location":loc.index, "message":"%d Zivilisten abgelegt" % count})
	return count


static func protect(g: GameController, loc: LocationState, remaining: int) -> void:
	if remaining <= 0 or loc.count(Sym.CIVILIAN) == 0:
		return
	var options := [{"label":"Zivilisten ablegen · Leiste +1", "value":null}]
	for h in Rules.present(g, loc.index):
		options.append({"label":h.name + " schützt den Zivilisten · 1 Schaden", "value":h})
	var choose := func(hero):
		if hero == null:
			g.advance_plot(discard_civilians(g, loc, 1))
		else:
			g.damage_hero(hero, 1)
		# Rebuild choices after damage, KO and possible BAM.
		g._add_steps([protect.bind(g, loc, remaining-1)])
	g.ask("%s · Zivilisten schützen? Noch %d" % [loc.name, remaining], options, choose)
