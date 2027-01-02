extends RefCounted
## Spider-Man 2099 (Original): special abilities (effect ops in
## data/heroes/spider_man_2099_original.json). The other cards use shared ops.


static func register_into(library: EffectLibrary) -> void:
	library.register("accelerated_vision", func(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
		# The card stays face up on the deck for everybody.
		g.open_plan = HeroEffects._reveal_top_plan(g, "Accelerated Vision"))
