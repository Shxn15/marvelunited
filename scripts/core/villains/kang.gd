extends VillainBehaviour
## Kang leaves and re-enters the board ("time" movement). A crisis on a location
## cancels its end-of-turn effect; a K.O. adds a master plan.


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.request_plan()
	return true


func on_location_crisis(_g: GameController, loc: LocationState) -> void:
	loc.end_blocked = true


func has_hud_counter() -> bool:
	return true
