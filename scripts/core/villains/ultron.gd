extends VillainBehaviour
## Ultron: effect ops of his cards that only he uses.


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("encephalo_ray", _ray)
	library.register("mesmerize", _mesmerize)
	library.register("clone_spawn", _clone)


static func _ray(game: GameController, _params: Dictionary, _ctx: Dictionary) -> void:
	for hero in game.heroes:
		var damage := int(game.crisis_tokens.get(hero,0))
		if damage > 0:
			game.damage_hero(hero,damage)
	game._add_steps([_choose_crisis.bind(game)])


static func _choose_crisis(game: GameController) -> void:
	var options := []
	for hero in game.heroes:
		if not hero.ko:
			options.append({"label":hero.name,"value":hero})
	game.ask("Encephalo-Ray · Wer erhält einen Krisenmarker?", options, game.add_crisis, null, "hero", ChoiceSpots.harm().merged({"crisis":1}))


static func _mesmerize(game: GameController, _params: Dictionary, _ctx: Dictionary) -> void:
	for hero in game.heroes:
		if not hero.ko and hero.location in game.effects.resolve_locations(game,"villain_and_adjacent",_ctx):
			game.add_crisis(hero)
	for loc in game.locations:
		if not game.heroes_at(loc.index).any(func(h): return not h.ko):
			game.place_token(loc.index,Sym.THUG)


static func _clone(game: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var heroes: Array = game.heroes_at(ctx.location).filter(func(h): return not h.ko)
	if heroes.is_empty():
		game.place_token(ctx.location,Sym.THUG)
		return
	var choose := func(block: bool):
		if block:
			for hero in heroes:
				game.damage_hero(hero,1)
		else:
			game.place_token(ctx.location,Sym.THUG)
	game.ask("Ultron Clone · " + game.locations[ctx.location].name,[
		{"label":"Handlanger platzieren","value":false},
		{"label":"Jeder Held hier erleidet 1 Schaden","value":true}
	], choose, null, "option", {"prevent_spawn": {"location": ctx.location, "token": Sym.THUG, "heroes": heroes}})
