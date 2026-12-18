extends VillainBehaviour
## Black Dwarf: a K.O. adds a master plan instead of a BAM!.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.request_plan()
	return true


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("chain_hammer", _op_chain_hammer)
	library.register("healing_factor", _op_healing_factor)


static func _op_chain_hammer(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	if g.has_threat_rule("chain_hammer"):
		g.queue_effects([{"op":"damage_heroes", "where":"adjacent"}], ctx)


static func _op_healing_factor(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var v: VillainState = g.villain
	if v.health >= v.max_health:
		g.queue_effects([{"op":"damage_heroes", "where":"here"}], ctx)
	else:
		v.health = mini(v.max_health, v.health + 3)
