extends VillainBehaviour
## Thanos (Gauntlet finale): a knocked-out hero is eliminated and may be replaced.


func on_knock_out(g: GameController, hero: HeroState) -> bool:
	g.gauntlet.eliminate(g, hero)
	return true
