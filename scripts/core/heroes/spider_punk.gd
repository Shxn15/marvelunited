extends RefCounted
## Spider-Punk: special abilities (effect ops in data/heroes/spider_punk.json). 15,000 Watts of
## Punk Rock is the shared op cryokinesis.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")


static func register_into(library: EffectLibrary) -> void:
	library.register("angry_heart", _angry_heart)
	library.register_blocker("angry_heart", _no_anger)
	library.register("anarchy", _anarchy)
	library.register_blocker("anarchy", func(g: GameController, _p: Dictionary, _h: HeroState) -> String:
		return "Kein Ort mit Zivilisten und angreifbarem Ziel." if _places(g, []).is_empty() else "")
	library.register("search_and_destroy", _search)
	library.register_blocker("search_and_destroy", func(g: GameController, _p: Dictionary, h: HeroState) -> String:
		return "Kein Ort mit Scherge oder Schurke erreichbar." if _foes(g, h).is_empty() else "")


static func _angry_heart(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	HeroEffects._attack(g, ctx.hero, ctx.hero.location, g.locations[ctx.hero.location].count(Sym.CIVILIAN))


static func _no_anger(g: GameController, _p: Dictionary, h: HeroState) -> String:
	var count: int = g.locations[h.location].count(Sym.CIVILIAN)
	if count == 0:
		return "An deinem Ort ist kein Zivilist."
	return "" if HeroEffects.can_redirect_attack(g, h) or not HeroEffects._targets(g, h.location, count).is_empty() else "Kein angreifbares Ziel an deinem Ort."


static func _places(g: GameController, done: Array) -> Array:
	var options := []
	for loc: LocationState in g.locations:
		if loc not in done and loc.count(Sym.CIVILIAN) > 0 and not HeroEffects._targets(g, loc.index, 1).is_empty():
			options.append({"label":loc.name, "value":loc.index})
	return options


static func _anarchy(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	_riot(g, ctx.hero, int(p.places), [])


static func _riot(g: GameController, h: HeroState, most: int, done: Array) -> void:
	var options := _places(g, done) if done.size() < most else []
	var clean := func() -> void:
		for loc: LocationState in done:
			g._add_steps([Kit.discard_civilians.bind(g, loc, 1)])
	if options.is_empty():
		clean.call()
		return
	if not done.is_empty():
		options.append({"label":"Fertig", "value":-1})
	var strike := func(i: int) -> void:
		if i < 0:
			clean.call()
			return
		g._add_steps([HeroEffects._attack.bind(g, h, i, 1), _riot.bind(g, h, most, done + [g.locations[i]])])
	g.ask("Anarchy in Earth-138 · Ort %d von %d" % [done.size() + 1, most], options, strike, h, "location", ChoiceSpots.attacks(1))


static func _foes(g: GameController, h: HeroState) -> Array:
	var options := []
	for loc: LocationState in g.locations:
		if (g.villain_at(loc.index) or not g.henchmen_at(loc).is_empty()) and (loc.index == h.location or loc.index != g.villain.behaviour.blocked_location(g)):
			options.append({"label":loc.name, "value":loc.index})
	return options


static func _search(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var go := func(i: int) -> void:
		if i != h.location:
			g.move_hero(h, i)
		g._add_steps([HeroEffects._attack.bind(g, h, i, 1)])
	g.ask("Search & Destroy · Wohin?", _foes(g, h), go, h, "location", {"effect":"Hierher bewegen, 1 Angriff"})
