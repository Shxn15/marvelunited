extends VillainBehaviour
## Proxima Midnight: effect ops of its cards that only this villain uses.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const GauntletKit := preload("res://scripts/core/gauntlet_effects.gd")


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("slaughter", _op_slaughter)
	library.register("cleansing", _op_cleansing)
	library.register("hunting_spear", _op_hunting_spear)
	library.register("proxima_overflow", _op_proxima_overflow)


static func _op_slaughter(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	g.advance_plot(1 + GauntletKit.discard_civilians(g, Kit.location(g, ctx)))


static func _op_cleansing(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_protect_civilians(g, g.neighbors(Kit.index(g, ctx)))


static func _op_hunting_spear(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_protect_civilians(g, [Kit.index(g, ctx)])


static func _op_proxima_overflow(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	if ctx.token == Sym.CIVILIAN:
		g.advance_plot(1)
	else:
		g.queue_effects([{"op":"damage_heroes", "where":"villain"}], ctx)


static func _protect_civilians(g: GameController, targets: Array) -> void:
	for i in targets:
		g._add_steps([GauntletKit.protect.bind(g, g.locations[i], g.locations[i].count(Sym.CIVILIAN))])
