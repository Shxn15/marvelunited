extends VillainBehaviour
## Black Dwarf: a K.O. adds a master plan instead of a BAM!.


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.request_plan()
	return true
