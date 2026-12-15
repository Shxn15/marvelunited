extends VillainBehaviour
## Dormammu: depending on the team size two, three or four Rituals stay in the
## master plan. He cannot be damaged (data: invulnerable); a K.O. feeds the ritual track.


func setup(g: GameController, _threats: Array, _start: int) -> void:
	# The shuffled order already samples Ritual cards without replacement.
	var cards := g.villain.deck.cards
	var rituals := cards.filter(func(c: MasterPlanCard) -> bool: return c.name == "Ritual")
	for i in 4 - g.heroes.size():
		cards.erase(rituals[i])


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.advance_plot(g.heroes.size())
	return true
