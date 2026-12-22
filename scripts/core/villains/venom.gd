extends VillainBehaviour
## Venom: a hero with too many crises is out (data: crisis_limit); a K.O. adds a master plan.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.request_plan()
	return true


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "LIMIT  %d" % g.villain.crisis_limit


func bam_targets(g: GameController) -> Array:
	return Rules.present(g, g.villain.location)


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("crisis_any", _op_crisis_any)
	library.register("venom_bam", _op_venom_bam)


static func _op_crisis_any(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	Kit.choose(g, g.heroes, 1, true)


static func _op_venom_bam(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_venom(g, Kit.here(g, ctx))


static func _venom(g: GameController, targets: Array) -> void:
	var steps := []
	for h in targets:
		steps.append(g.damage_hero.bind(h, 2 if g.crisis_tokens.has(h) else 1))
	for h in targets:
		steps.append(_give_if_present.bind(g, h))
	g._add_steps(steps)


static func _give_if_present(g: GameController, h: HeroState) -> void:
	if not h.ko:
		g.add_crisis(h)
