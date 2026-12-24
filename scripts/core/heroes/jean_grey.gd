extends RefCounted
## Jean Grey: special abilities (effect ops in data/heroes/jean_grey.json).


static func register_into(library: EffectLibrary) -> void:
	library.register("major_telekinesis", _major_telekinesis)


## One heroic action and one attack, each in her own or an adjacent location.
static func _major_telekinesis(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var indices: Array = [hero.location] + game.neighbors(hero.location)
	var options := []
	for i in indices:
		if not HeroEffects._heroic_targets(game, hero, game.locations[i], 1).is_empty():
			options.append({"label":game.locations[i].name, "value":i, "location":i})
	var attack := func() -> void:
		HeroEffects.SharedOps._split_attack_step(game, hero, indices, 1)
	if options.is_empty():
		attack.call()
		return
	options.append({"label":"Keine Heldentat", "value":-1})
	var heroic := func(i: int) -> void:
		if i >= 0:
			HeroEffects._heroic_at(game, hero, i, 1)
		game._add_steps([attack])
	game.ask("Major Telekinesis · Ort für die Heldentat", options, heroic, hero, "location", ChoiceSpots.heroics(1))
