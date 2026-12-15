extends VillainBehaviour
## Loki: a K.O. adds a face-down master plan to the storyline.


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.blind_plan()
	return true
