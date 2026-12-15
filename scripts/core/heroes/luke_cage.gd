extends RefCounted
## Luke Cage: special abilities (effect ops in data/heroes/luke_cage.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("hand_strength", _hand_strength)


static func _hand_strength(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	HeroEffects._bonus_actions(game, {"tokens":{Sym.ATTACK:hero.hand.size()}}, ctx)
