extends RefCounted
## Anti-Venom: special abilities (effect ops in data/heroes/anti_venom_hero.json). Webbing
## Generation is a shared op.


static func register_into(library: EffectLibrary) -> void:
	library.register("serum", _serum)
	library.register_blocker("serum", func(g: GameController, p: Dictionary, h: HeroState) -> String:
		return "Hier ist weder ein Zivilist noch ein Handlanger." if _doses(g, h, int(p.amount)).is_empty() else "")
	library.register("body_cleansing", _cleanse)


static func _doses(g: GameController, h: HeroState, most: int) -> Array:
	var options := []
	var loc: LocationState = g.locations[h.location]
	for token: String in [Sym.CIVILIAN, Sym.THUG]:
		for n in range(mini(most, loc.count(token)), 0, -1):
			options.append({"label":"%d %s" % [n, "Zivilisten retten" if token == Sym.CIVILIAN else "Handlanger besiegen"], "value":[token, n], "picture":token})
	return options


static func _serum(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var index: int = ctx.hero.location
	var inject := func(dose: Array) -> void:
		for n in int(dose[1]):
			g._add_steps([g.rescue_civilian.bind(index) if dose[0] == Sym.CIVILIAN else g.defeat_thug.bind(index)])
	g.ask("Anti-Venom Serum · Was tust du?", _doses(g, ctx.hero, int(p.amount)), inject, ctx.hero, "option")


static func _cleanse(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	g.log_msg("  %s zieht %d Karte(n)." % [h.name, h.draw_cards(1)])
	var options := []
	for other: HeroState in g.heroes_at(h.location):
		if not other.ko and not other.eliminated and g.crisis_tokens.has(other):
			options.append({"label":"%s · %d Krisen" % [other.name, g.crisis_tokens[other]], "value":other, "picture":other})
	if options.is_empty():
		return
	options.append({"label":"Niemand", "value":null})
	var free := func(other: Variant) -> void:
		if other != null:
			g.crisis_tokens.erase(other)
			g.log_msg("  Body Cleansing · %s legt alle Krisenmarker ab." % other.name)
	g.ask("Body Cleansing · Wer legt alle Krisenmarker ab?", options, free, h, "option")
