extends VillainBehaviour
## Dormammu: depending on the team size two, three or four Rituals stay in the
## master plan. He cannot be damaged (data: invulnerable); a K.O. feeds the ritual track.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")


func setup(g: GameController, _threats: Array, _start: int) -> void:
	# The shuffled order already samples Ritual cards without replacement.
	var cards := g.villain.deck.cards
	var rituals := cards.filter(func(c: MasterPlanCard) -> bool: return c.name == "Ritual")
	for i in 4 - g.heroes.size():
		cards.erase(rituals[i])


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.advance_plot(g.heroes.size())
	return true


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("ritual", _op_ritual)


static func _op_ritual(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	g.advance_plot(Kit.location(g, ctx).tokens.size())
