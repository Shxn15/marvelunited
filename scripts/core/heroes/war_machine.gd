extends RefCounted
## War Machine: special abilities (effect ops in data/heroes/war_machine.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("strafing_run", _strafing_run)


static func _strafing_run(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	game._add_steps([HeroEffects._attack.bind(game, hero, hero.location, 2), HeroEffects._one_move.bind(game, hero)])
