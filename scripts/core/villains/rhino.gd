extends VillainBehaviour
## Rhino: a knocked-out hero takes a crisis; heroes with a crisis play face down
## (data: hero_crisis_play).


func on_knock_out(g: GameController, hero: HeroState) -> bool:
	g.add_crisis(hero)
	return true
