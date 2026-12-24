extends VillainBehaviour
## Thanos (Gauntlet finale): a knocked-out hero is eliminated and may be replaced.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const GauntletKit := preload("res://scripts/core/gauntlet_effects.gd")


func on_knock_out(g: GameController, hero: HeroState) -> bool:
	g.gauntlet.eliminate(g, hero)
	return true


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("thanos_overflow", _op_thanos_overflow)
	library.register("thanos_mercy", _op_thanos_mercy)
	library.register("mad_titan", _op_mad_titan)
	library.register("maw_plan", _op_maw_plan)
	library.register("proxima_minion", _op_proxima_minion)


static func _op_thanos_overflow(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var loc := Kit.location(g, ctx)
	var leftmost := loc.tokens.find(Sym.CIVILIAN)
	if leftmost >= 0:
		loc.tokens[leftmost] = Sym.THUG
		g.log_msg("  Der erste Zivilist in %s wird zum Handlanger." % loc.name)
	else:
		g.request_plan()


static func _op_thanos_mercy(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var here := Kit.index(g, ctx)
	for i in [here] + g.neighbors(here):
		GauntletKit.discard_civilians(g, g.locations[i], 1)


static func _op_mad_titan(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	var v: VillainState = g.villain
	if v.health < v.max_health:
		v.health = mini(v.max_health, v.health + 5)


static func _op_maw_plan(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	g.request_plan()


static func _op_proxima_minion(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	if GauntletKit.discard_civilians(g, Kit.location(g, ctx)) == 0:
		var options := []
		for h in g.heroes:
			if not h.ko and not h.eliminated:
				options.append({"label":h.name, "value":h})
		g.ask("Proxima Midnight · Wer nimmt 1 Schaden?", options, g.damage_hero.bind(1), null, "hero", ChoiceSpots.harm())
