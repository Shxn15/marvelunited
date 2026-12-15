extends RefCounted
## Elektra: special abilities (effect ops in data/heroes/elektra.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("ninja_training", _ninja_training)
	library.register("sai", _sai)


static func _ninja_training(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var choose := func(protect: bool):
		if protect:
			hero.invulnerable = true
			game.log_msg("  Elektra ist bis zu ihrem nächsten Zug unverwundbar.")
		else:
			HeroEffects._bonus_actions(game, {"tokens":{Sym.ATTACK:2}}, ctx)
	game.ask("Ninja Training", [{"label":"Zwei zusätzliche Angriffe","value":false},{"label":"Unverwundbar werden","value":true}], choose, hero, "option")


static func _sai(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var steps := []
	for i in game.neighbors(hero.location):
		steps.append(HeroEffects._attack.bind(game, hero, i, 1))
	game._add_steps(steps)
