extends VillainBehaviour
## Kingpin: six face-up plan markers. A "plan" movement discards the lowest number;
## the heroes lose when the sixth plan is gone (see VillainRules.move).
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func setup(g: GameController, _threats: Array, _start: int) -> void:
	var v := g.villain
	v.plans = [1, 2, 3, 4, 5, 6]
	g._shuffle(v.plans)
	for loc in g.locations:
		loc.plan_number = v.plans[loc.index]
		loc.convert_civilians()


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.request_plan()
	return true


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "PLÄNE  %d/6" % g.villain.plans.count(0)


func dashboard_counter(g: GameController) -> Dictionary:
	return {"token": g.db.villains[g.villain.id].plan_tokens[0], "count": g.villain.plans.count(0)}


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("bullseye_henchman", _op_bullseye_henchman)


static func _op_bullseye_henchman(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var i := Kit.index(g, ctx)
	for index in [i] + g.neighbors(i):
		var targets := Rules.present(g, index)
		if targets.is_empty():
			Kit.discard(g, g.locations[index], Sym.CIVILIAN)
		else:
			Kit.damage(g, targets, 1)
