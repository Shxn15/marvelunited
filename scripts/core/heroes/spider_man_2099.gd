extends RefCounted
## Spider-Man 2099: special abilities (effect ops in data/heroes/spider_man_2099.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("lyla_assistance", _lyla_assistance)
	library.register("enhanced_senses", _enhanced_senses, true)
	library.register("claws_2099", _claws_2099)


static func _lyla_assistance(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for loc in game.locations:
		if not HeroEffects._heroic_targets(game,hero,loc,1).is_empty():
			options.append({"label":loc.name,"value":loc.index})
	var choose := func(index: int):
		HeroEffects._heroic_at(game,hero,index,1)
	game.ask("LYLA Assistance · Zielort wählen",options,choose,hero,"location",ChoiceSpots.heroics(1))


static func _enhanced_senses(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.invulnerable = true


static func _claws_2099(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	game.turn["precision_shot"] = true
	var hero: HeroState = ctx.hero
	HeroEffects._attack(game,hero,hero.location,2,true)
