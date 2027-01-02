extends RefCounted
## Ironheart: special abilities (effect ops in data/heroes/ironheart.json). N.A.T.A.L.I.E. is a shared op.


static func register_into(library: EffectLibrary) -> void:
	library.register("tech_genius", _genius)
	library.register("maximum_firepower", _firepower)
	library.register_blocker("maximum_firepower", _no_firepower)


static func _genius(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var choose := func(treat: bool) -> void:
		if treat:
			HeroEffects.SharedOps._treat_as_wild(g, {"symbol":Sym.HEROIC, "title":"Tech Genius"}, ctx)
		else:
			h.tokens[Sym.HEROIC] += 1
			g.log_msg("  Tech Genius · %s erhält 1 Heldentatmarker." % h.name)
	g.ask("Tech Genius · Joker oder Marker?", [{"label":"Heldentaten gelten als Joker", "value":true, "picture":Sym.WILD},
		{"label":"1 Heldentatmarker erhalten", "value":false, "picture":Sym.HEROIC}], choose, h, "option")


static func _places(g: GameController, h: HeroState, amount: int) -> Array:
	return ([h.location] + g.neighbors(h.location)).filter(func(i: int) -> bool: return not HeroEffects._targets(g, i, amount).is_empty())


static func _no_firepower(g: GameController, p: Dictionary, h: HeroState) -> String:
	if h.total_tokens() == 0 or HeroActions.usable_tokens(g).is_empty():
		return "Kein Aktionsmarker zum Ablegen."
	return "Hier und nebenan gibt es kein angreifbares Ziel." if _places(g, h, int(p.amount)).is_empty() and not HeroEffects.can_redirect_attack(g, h) else ""


static func _firepower(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var places := _places(g, h, int(p.amount)).map(func(i: int) -> Dictionary: return {"label":g.locations[i].name, "value":i, "location":i})
	if places.is_empty():
		places = [{"label":g.locations[h.location].name, "value":h.location}]
	var options := []
	for symbol: String in Sym.ALL:
		if int(h.tokens.get(symbol, 0)) > 0:
			options.append({"label":"1 %s-Marker" % Sym.label(symbol), "value":symbol})
	var pay := func(symbol: String) -> void:
		h.tokens[symbol] -= 1
		g.log_msg("  Maximum Firepower · %s legt 1 %s-Marker ab." % [h.name, Sym.label(symbol)])
		g.ask("Maximum Firepower · Wo greifst du an?", places, func(i: int) -> void: HeroEffects._attack(g, h, i, int(p.amount), true), h, "location", ChoiceSpots.attacks(int(p.amount)))
	g.ask("Maximum Firepower · Welchen Marker legst du ab?", options, pay, h, "token")
