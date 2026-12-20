extends RefCounted
## Angel (X-Men First Class): special abilities (effect ops in data/heroes/angel.json).


static func register_into(library: EffectLibrary) -> void:
	library.register("attack_from_above", _attack_from_above)


## Attack from Above: fly to any location, then defeat thugs there.
static func _attack_from_above(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var amount := int(p.get("amount", 2))
	var options := []
	for loc: LocationState in game.locations:
		if loc.index != hero.location and loc.index != game.villain.behaviour.blocked_location(game):
			options.append({"label":"%s · %d Handlanger" % [loc.name, loc.count(Sym.THUG)], "value":loc.index, "location":loc.index})
	var land := func(i: int) -> void:
		game.move_hero(hero, i)
		if hero.location != i:
			return
		var defeated := 0
		while defeated < amount and game.locations[i].count(Sym.THUG) > 0:
			game.defeat_thug(i)
			defeated += 1
		game.log_msg("  Attack from Above · %d Handlanger besiegt." % defeated)
	game.ask("Attack from Above · Wohin fliegst du?", options, land, hero, "location")
