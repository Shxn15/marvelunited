extends RefCounted
## Korg: special abilities (effect ops in data/heroes/korg.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("kronan_fighter", _kronan_fighter)


static func _kronan_fighter(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	if not HeroEffects._targets(game, hero.location, 2).is_empty() or game.gauntlet.can_spend_special(game, hero, Sym.ATTACK):
		options.append({"label":"Zwei Angriffe hier","value":false})
	for i in game.neighbors(hero.location):
		if not HeroEffects._targets(game, i, 1).is_empty():
			options.append({"label":"Je ein Angriff an beiden Nachbarorten","value":true})
			break
	var choose := func(adjacent: bool):
		if adjacent:
			var steps := []
			for i in game.neighbors(hero.location):
				steps.append(HeroEffects._attack.bind(game, hero, i, 1))
			game._add_steps(steps)
		else:
			HeroEffects._attack(game, hero, hero.location, 2)
	game.ask("Kronan Fighter", options, choose, hero, "option")
