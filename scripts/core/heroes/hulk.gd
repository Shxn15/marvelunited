extends RefCounted
## Hulk: special abilities (effect ops in data/heroes/hulk.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("hulk_smash", _hulk_smash)


static func _hulk_smash(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	HeroEffects.damage_everything_else(game, hero)
