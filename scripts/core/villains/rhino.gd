extends VillainBehaviour
## Rhino: a knocked-out hero takes a crisis; heroes with a crisis play face down
## (data: hero_crisis_play).
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func on_knock_out(g: GameController, hero: HeroState) -> bool:
	g.add_crisis(hero)
	return true


func bam_targets(g: GameController) -> Array:
	return Rules.present(g, g.villain.location) if g.villain.steps_moved > 0 else []


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("rhino_bam", _op_rhino_bam)


static func _op_rhino_bam(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_rhino(g, Kit.here(g, ctx))


static func _rhino(g: GameController, targets: Array) -> void:
	var distance: int = g.villain.steps_moved
	if distance == 0:
		return
	var steps := []
	for h in targets:
		steps.append(g.damage_hero.bind(h, distance))
	for h in targets:
		steps.append(_push_if_damaged.bind(g, h, h.hand.size()))
	g._add_steps(steps)


static func _push_if_damaged(g: GameController, h: HeroState, before: int) -> void:
	if h.hand.size() < before:
		g.move_hero(h, (h.location + 1) % g.locations.size())
