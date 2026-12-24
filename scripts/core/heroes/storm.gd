extends RefCounted
## Storm: special abilities (effect ops in data/heroes/storm.json).


static func register_into(library: EffectLibrary) -> void:
	library.register("relocate_heroes", _relocate_heroes)


## Goddess of Weather: any heroes move, each to another location of the player's choice.
static func _relocate_heroes(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_next(game, ctx.hero, [])


static func _next(game: GameController, storm: HeroState, moved: Array) -> void:
	var options := []
	for h: HeroState in game.heroes:
		if not h.ko and not h.eliminated and h not in moved:
			options.append({"label":h.name, "value":h})
	if options.is_empty():
		return
	options.append({"label":"Fertig", "value":null})
	var pick := func(h: Variant) -> void:
		if h == null:
			return
		var places := []
		for loc: LocationState in game.locations:
			if loc.index != h.location and loc.index != game.villain.behaviour.blocked_location(game):
				places.append({"label":loc.name, "value":loc.index, "location":loc.index})
		var move := func(i: int) -> void:
			game.move_hero(h, i)
			moved.append(h)
			_next(game, storm, moved)
		game.ask("Goddess of Weather · Wohin mit %s?" % h.name, places, move, storm, "location")
	game.ask("Goddess of Weather · Welchen Helden versetzen?", options, pick, storm, "hero", ChoiceSpots.move())
