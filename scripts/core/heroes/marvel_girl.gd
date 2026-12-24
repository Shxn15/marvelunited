extends RefCounted
## Marvel Girl (X-Men First Class): special abilities (effect ops in
## data/heroes/marvel_girl.json).


static func register_into(library: EffectLibrary) -> void:
	library.register("telekinesis", _telekinesis)


## Telekinesis: one heroic action or one attack, in her own or an adjacent location.
static func _telekinesis(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var indices: Array = [hero.location] + game.neighbors(hero.location)
	var heroic := []
	for i: int in indices:
		if not HeroEffects._heroic_targets(game, hero, game.locations[i], 1).is_empty():
			heroic.append({"label":game.locations[i].name, "value":i, "location":i})
	var attack := indices.any(func(i: int) -> bool: return not HeroEffects._targets(game, i, 1).is_empty())
	var choose := func(kind: String) -> void:
		if kind == Sym.HEROIC:
			game.ask("Telekinesis · Ort für die Heldentat", heroic, func(i: int) -> void: HeroEffects._heroic_at(game, hero, i, 1), hero, "location", ChoiceSpots.heroics(1))
		elif kind == Sym.ATTACK:
			HeroEffects.SharedOps._split_attack_step(game, hero, indices, 1)
	var options := []
	if not heroic.is_empty():
		options.append({"label":"Heldentat", "value":Sym.HEROIC})
	if attack:
		options.append({"label":"Angriff", "value":Sym.ATTACK})
	if options.size() == 1:
		choose.call(options[0].value)
	elif options.is_empty():
		game.log_msg("  Telekinesis · kein Ziel an deinem Ort oder den Nachbarorten.")
	else:
		game.ask("Telekinesis · Heldentat oder Angriff?", options, choose, hero, "option")
