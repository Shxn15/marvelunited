extends VillainBehaviour
## Corvus Glaive: effect ops of its cards that only this villain uses.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("glaive", _op_glaive)
	library.register("peril", _op_peril)


static func _op_glaive(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var here := Kit.here(g, ctx)
	if here.size() == 1:
		Kit.damage(g, here, 2)
	elif not g.locations.any(func(l): return Rules.present(g, l.index).size() == 1):
		Kit.damage(g, g.heroes, 1)


static func _op_peril(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var loc := Kit.location(g, ctx)
	if Kit.discard(g, loc, Sym.CIVILIAN, true) > 0:
		g.request_plan()
