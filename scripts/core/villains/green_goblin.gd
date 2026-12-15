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
