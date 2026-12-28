extends RefCounted
## Blink: special abilities (effect ops in data/heroes/blink.json).


static func register_into(library: EffectLibrary) -> void:
	library.register("warp_portals", _open)


## Warp Portals: Blink moves to any location, then any heroes may follow her there.
static func _open(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var places := HeroEffects._destinations(g, h)
	places.append({"label":"Hier bleiben", "value":h.location})
	var step := func(i: int) -> void:
		if i != h.location:
			g.move_hero(h, i)
		g._add_steps([_follow.bind(g, h, [])])
	g.ask("Warp Portals · Wohin mit %s?" % h.name, places, step, h, "location", ChoiceSpots.move())


static func _follow(g: GameController, h: HeroState, asked: Array) -> void:
	var options := []
	for other: HeroState in g.heroes:
		if other != h and not other.ko and not other.eliminated and other not in asked and other.location != h.location:
			options.append({"label":other.name, "value":other})
	if options.is_empty() or h.ko:
		return
	options.append({"label":"Fertig", "value":null})
	var pull := func(other: Variant) -> void:
		if other != null:
			g.move_hero(other, h.location)
			_follow(g, h, asked + [other])
	g.ask("Warp Portals · Wer kommt nach %s?" % g.locations[h.location].name, options, pull, h, "hero", ChoiceSpots.move())
