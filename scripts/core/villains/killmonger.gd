extends VillainBehaviour
## Killmonger: crisis tokens on a location block its slots. He wins once four
## locations hold at least three crises each.


func location_crisis_amount(_g: GameController, loc: LocationState, amount: int) -> int:
	amount = mini(amount, loc.free_slots())
	loc.blocked_slots += amount
	return amount


func on_location_crisis(g: GameController, _loc: LocationState) -> void:
	if g.locations.filter(func(l: LocationState) -> bool: return l.blocked_slots >= 3).size() >= 4:
		g._lose("Killmonger kontrolliert vier Orte mit je mindestens drei Krisen.")


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "ORTE  %d/4" % g.locations.filter(func(l: LocationState) -> bool: return l.blocked_slots >= 3).size()
