extends RefCounted
## Spider-Man: special abilities (effect ops in data/heroes/spider_man.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("great_power", _great_power)
	library.register("great_responsibility", _great_responsibility)


static func _great_power(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	HeroEffects._attack(game, hero, hero.location, 3, false, Sym.HEROIC)


static func _great_responsibility(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	var limit := mini(3, game.locations[hero.location].count(Sym.CIVILIAN))
	for n in range(1, limit + 1):
		options.append({"label":"%d Zivilist(en) retten" % n,"value":n})
	var rescue := func(n: int):
		var steps := []
		for i in n:
			steps.append(_rescue_reward.bind(game, hero, hero.location))
		game._add_steps(steps)
	game.ask("Great Responsibility", options, rescue, hero, "option")


static func _rescue_reward(game: GameController, hero: HeroState, location: int) -> void:
	if game.locations[location].count(Sym.CIVILIAN) > 0:
		game.rescue_civilian(location)
		hero.tokens[Sym.ATTACK] += 1
		game.log_msg("  %s erhält einen Angriffsmarker." % hero.name)
