extends VillainBehaviour
## Kingpin: six face-up plan markers. A "plan" movement discards the lowest number;
## the heroes lose when the sixth plan is gone (see VillainRules.move).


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
