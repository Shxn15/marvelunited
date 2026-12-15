extends VillainBehaviour
## Carnage: every K.O. adds one Brood before the BAM!.


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.advance_plot(1)
	return g.game_over
