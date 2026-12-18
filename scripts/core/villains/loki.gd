extends VillainBehaviour
## Loki: a K.O. adds a face-down master plan to the storyline.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.blind_plan()
	return true


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("discord", _op_discord)
	library.register("loki_heal", _op_loki_heal)
	library.register("sorcery", _op_sorcery)


static func _op_discord(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	_strike_or_blind(g, false)


static func _op_loki_heal(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	g.villain.health += 1
	g.log_msg("  Loki erhält 1 Leben.")


static func _op_sorcery(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	_strike_or_blind(g, true)


static func _strike_or_blind(g: GameController, alone: bool) -> void:
	var targets: Array = g.heroes.filter(func(h):
		return not h.ko and (Rules.present(g, h.location).size() == 1) == alone)
	if targets.is_empty():
		g.blind_plan()
	else:
		Kit.damage(g, targets, 1)
