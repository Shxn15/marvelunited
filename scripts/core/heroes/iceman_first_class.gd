extends RefCounted
## Iceman (X-Men First Class): special abilities (effect ops in
## data/heroes/iceman_first_class.json). The Ice Slide marker is a guard entry of
## Iceman ("ice_slide": locations), so it is discarded at the start of his next turn.


static func register_into(library: EffectLibrary) -> void:
	library.register("ice_slide", _ice_slide)
	library.register_action("ice_slide_exit", _exit_offers, _exit, "Ice Slide · Ort verlassen")
	library.register("freeze_villain", _freeze)


static func _ice_slide(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var places: Array = hero.guards.get("ice_slide", [])
	if hero.location not in places:
		places.append(hero.location)
	hero.guards["ice_slide"] = places
	game.log_msg("  Ice Slide · %s ist vereist: Helden verlassen den Ort ohne Bewegung." % game.locations[hero.location].name)


static func frozen(game: GameController, index: int) -> bool:
	return game.heroes.any(func(h: HeroState) -> bool: return index in h.guards.get("ice_slide", []))


static func _exits(game: GameController) -> Array:
	var hero := game.active_hero()
	var options := []
	if hero == null or game.phase != GameController.Phase.HERO_ACTIONS or game.is_busy() or not frozen(game, hero.location):
		return options
	for i: int in game.neighbors(hero.location):
		if i != game.villain.behaviour.blocked_location(game):
			options.append({"label":game.locations[i].name, "value":i, "location":i})
	return options


static func _exit_offers(game: GameController) -> Array:
	if _exits(game).is_empty():
		return []
	return [{"kind":"ice_slide_exit", "symbol":Sym.MOVE, "label":"Ice Slide · Ort ohne Bewegung verlassen"}]


static func _exit(game: GameController, _action: Dictionary) -> void:
	var options := _exits(game)
	if options.is_empty():
		return
	var hero := game.active_hero()
	game.ask("Ice Slide · Wohin rutschst du?", options, func(i: int) -> void: game.move_hero(hero, i, " (Ice Slide)"), hero, "location")


## Freeze!: the villain (or one of its figures) here skips its next move.
static func _freeze(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	if game.villain.in_play and game.villain.location == hero.location and not game.skip_villain_move:
		options.append({"label":game.villain.name, "value":"", "location":hero.location, "target":ChoiceSpots.VILLAIN})
	for c: VillainCompanion in game.companions_at(hero.location):
		if not c.held:
			options.append({"label":c.name, "value":c.id, "location":hero.location, "target":"companion/" + c.id})
	if options.is_empty():
		game.log_msg("  Freeze! · kein Schurke an deinem Ort.")
		return
	var attach := func(id: String) -> void:
		if id.is_empty():
			game.skip_villain_move = true
			game.effect_titles["skip_villain_move"] = "Freeze!"
			game.log_msg("  Freeze! · %s kann sich im nächsten Schurkenzug nicht bewegen." % game.villain.name)
			return
		for c: VillainCompanion in game.companions_at(hero.location):
			if c.id == id:
				c.held = true
				game.log_msg("  Freeze! · %s kann sich im nächsten Schurkenzug nicht bewegen." % c.name)
	game.ask("Freeze! · Wen vereist du?", options, attach, hero, "option", ChoiceSpots.harm("Bewegt sich im nächsten Schurkenzug nicht"))
