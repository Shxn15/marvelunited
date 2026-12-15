extends VillainBehaviour
## Venom: a hero with too many crises is out (data: crisis_limit); a K.O. adds a master plan.


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.request_plan()
	return true


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "LIMIT  %d" % g.villain.crisis_limit
