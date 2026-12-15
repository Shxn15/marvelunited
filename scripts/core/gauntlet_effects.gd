extends RefCounted
## Dashboard, threat and master plan effects, including standalone fights.
const Rules := preload("res://scripts/core/villain_rules.gd")
const OPS := ["chain_hammer", "healing_factor", "maw_crisis", "genius_intellect",
	"persuasion", "slaughter", "cleansing", "hunting_spear", "proxima_overflow",
	"thanos_overflow", "thanos_mercy", "mad_titan", "maw_plan", "proxima_minion",
	"infinity_stone"]


static func register_into(library: EffectLibrary) -> void:
	for op in OPS:
		library.register(op, execute)


static func execute(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var v: VillainState = g.villain
	var here := int(ctx.get("location", v.location))
	var loc: LocationState = g.locations[here]
	match str(p.op):
		"chain_hammer":
			if g.has_threat_rule("chain_hammer"):
				g.queue_effects([{"op":"damage_heroes", "where":"adjacent"}], ctx)
		"healing_factor":
			if v.health >= v.max_health:
				g.queue_effects([{"op":"damage_heroes", "where":"here"}], ctx)
			else:
				v.health = mini(v.max_health, v.health + 3)
		"maw_crisis", "persuasion":
			var targets := Rules.present(g, here)
			if targets.is_empty() and p.op == "persuasion":
				g.request_plan()
			for h in targets:
				g.add_crisis(h)
		"genius_intellect":
			var count := 0
			for h in g.heroes:
				count += int(g.crisis_tokens.get(h, 0))
			for i in count:
				g.request_plan()
		"slaughter":
			g.advance_plot(1 + _discard(g, loc))
		"cleansing", "hunting_spear":
			var targets: Array = g.neighbors(here) if p.op == "cleansing" else [here]
			for i in targets:
				g._add_steps([_protect.bind(g, g.locations[i], g.locations[i].count(Sym.CIVILIAN))])
		"proxima_overflow":
			if ctx.token == Sym.CIVILIAN:
				g.advance_plot(1)
			else:
				g.queue_effects([{"op":"damage_heroes", "where":"villain"}], ctx)
		"thanos_overflow":
			var leftmost := loc.tokens.find(Sym.CIVILIAN)
			if leftmost >= 0:
				loc.tokens[leftmost] = Sym.THUG
				g.log_msg("  Der erste Zivilist in %s wird zum Handlanger." % loc.name)
			else:
				g.request_plan()
		"thanos_mercy":
			for i in [here] + g.neighbors(here):
				_discard(g, g.locations[i], 1)
		"mad_titan":
			if v.health < v.max_health:
				v.health = mini(v.max_health, v.health + 5)
		"maw_plan":
			g.request_plan()
		"proxima_minion":
			if _discard(g, loc) == 0:
				var options := []
				for h in g.heroes:
					if not h.ko and not h.eliminated:
						options.append({"label":h.name, "value":h})
				g.ask("Proxima Midnight · Wer nimmt 1 Schaden?", options, g.damage_hero.bind(1), null, "hero")
		"infinity_stone":
			g.gauntlet.play_stone(g, p.stone)


static func _discard(g: GameController, loc: LocationState, limit := 99) -> int:
	var count := 0
	while count < limit and loc.remove_token(Sym.CIVILIAN):
		count += 1
	if count > 0:
		g.log_msg("  %s · %d Zivilisten abgelegt." % [loc.name, count])
		g.cue({"kind":"discard_tokens", "location":loc.index, "message":"%d Zivilisten abgelegt" % count})
	return count


static func _protect(g: GameController, loc: LocationState, remaining: int) -> void:
	if remaining <= 0 or loc.count(Sym.CIVILIAN) == 0:
		return
	var options := [{"label":"Zivilisten ablegen · Leiste +1", "value":null}]
	for h in Rules.present(g, loc.index):
		options.append({"label":h.name + " schützt den Zivilisten · 1 Schaden", "value":h})
	var choose := func(hero):
		if hero == null:
			g.advance_plot(_discard(g, loc, 1))
		else:
			g.damage_hero(hero, 1)
		# Rebuild choices after damage, KO and possible BAM.
		g._add_steps([_protect.bind(g, loc, remaining-1)])
	g.ask("%s · Zivilisten schützen? Noch %d" % [loc.name, remaining], options, choose)
