extends VillainBehaviour
## Ebony Maw: effect ops of its cards that only this villain uses.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const GauntletKit := preload("res://scripts/core/gauntlet_effects.gd")


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("maw_crisis", _op_maw_crisis)
	library.register("persuasion", _op_persuasion)
	library.register("genius_intellect", _op_genius_intellect)


static func _op_maw_crisis(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_crisis_here(g, ctx, false)


static func _op_persuasion(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_crisis_here(g, ctx, true)


static func _op_genius_intellect(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	var count := 0
	for h in g.heroes:
		count += int(g.crisis_tokens.get(h, 0))
	for i in count:
		g.request_plan()


static func _crisis_here(g: GameController, ctx: Dictionary, plan_if_alone: bool) -> void:
	var targets := Kit.here(g, ctx)
	if targets.is_empty() and plan_if_alone:
		g.request_plan()
	for h in targets:
		g.add_crisis(h)
