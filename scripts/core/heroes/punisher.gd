extends RefCounted
## Punisher: special abilities (effect ops in data/heroes/punisher.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("special_ops_training", _special_ops_training)
	library.register("heavy_firepower", _heavy_firepower)
	library.register("precision_shot", _precision_shot)


static func _special_ops_training(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := HeroEffects._destinations(game, hero)
	options.append({"label":"Hier bleiben","value":hero.location})
	var choose := func(index: int):
		if index != hero.location:
			game.move_hero(hero,index)
		game._add_steps([HeroEffects._attack.bind(game,hero,index,2)])
	game.ask("Special Ops Training · Zielort", options, choose, hero, "location", {"effect":"Hierher bewegen, 2 Angriffe"})


static func _heavy_firepower(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for loc in game.locations:
		options.append({"label":loc.name,"value":loc.index})
	var choose := func(index: int):
		var nearby: Array = game.neighbors(index)
		game._add_steps([HeroEffects._attack.bind(game,hero,index,2),HeroEffects._attack.bind(game,hero,nearby[0],1),HeroEffects._attack.bind(game,hero,nearby[1],1)])
	game.ask("Heavy Firepower · Zielort wählen", options, choose, hero, "location", ChoiceSpots.harm("2 Angriffe, links und rechts je 1"))


static func _precision_shot(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	game.turn["precision_shot"] = true
	var hero: HeroState = ctx.hero
	HeroEffects._attack(game, hero, hero.location, 4, true)
