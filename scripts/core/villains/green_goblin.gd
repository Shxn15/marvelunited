extends VillainBehaviour
## Green Goblin: threats start in a separate deck and come back when cleared
## (data: cleared_threats, all_threatened_loss). Hostages are freed with heroics.


func setup(g: GameController, threats: Array, _start: int) -> void:
	g.villain.threat_deck = threats.duplicate()
	for loc in g.locations:
		loc.threat = null


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "GEFAHR  %d/6" % g.locations.filter(func(l: LocationState) -> bool: return l.has_active_threat()).size()


func dashboard_counter(g: GameController) -> Dictionary:
	return {"token": Sym.CIVILIAN, "count": g.villain.hostages}


func plan_returned(g: GameController, entry: Dictionary) -> void:
	if entry.get("facedown", false):
		return
	if entry.card.special_effects.any(func(e): return e.op == "goblin_formula"):
		g.villain.max_health -= 1
		g.villain.health = maxi(0, g.villain.health - 1)
		g.log_msg("  Goblin Formula verlässt die Storyline. Green Goblin verliert das zusätzliche Leben.")
		if g.villain.health == 0:
			g._win("%s wurde besiegt!" % g.villain.name)
