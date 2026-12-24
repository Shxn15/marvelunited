extends RefCounted
## Nova: special abilities (effect ops in data/heroes/nova.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("adjacent_heroic", _adjacent_heroic)


static func _adjacent_heroic(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var amount := int(p.get("amount", 2))
	var options := []
	for i in game.neighbors(hero.location):
		if not HeroEffects._heroic_targets(game, hero, game.locations[i], amount).is_empty():
			options.append({"label":game.locations[i].name,"value":i})
	var choose := func(i: int):
		HeroEffects._heroic_at(game, hero, i, amount)
	game.ask("I Am the Help · Nachbarort", options, choose, hero, "location", ChoiceSpots.heroics(amount))
