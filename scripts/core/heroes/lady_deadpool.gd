extends RefCounted


static func register_into(library: EffectLibrary) -> void:
	library.register("rescuing_charles", _rescue)


static func _rescue(g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var options := []
	for loc: LocationState in g.locations:
		if loc.index != h.location and loc.count(Sym.CIVILIAN) > 0 and loc.index != g.villain.behaviour.blocked_location(g):
			options.append({"label":loc.name, "value":loc, "location":loc.index})
	var go := func(loc: LocationState) -> void:
		g.move_hero(h, loc.index)
		g._add_steps([_clear.bind(g, h, loc)])
	g.ask("Rescuing Charles · Wohin?", options, go, h, "location", {"effect":"Hierher bewegen, 1 Zivilist retten"})


static func _clear(g: GameController, h: HeroState, loc: LocationState) -> void:
	if h.ko or h.location != loc.index:
		return
	g._add_steps([g.rescue_civilian.bind(loc.index)])
	for i in loc.count(Sym.THUG):
		g._add_steps([g.defeat_thug.bind(loc.index)])
