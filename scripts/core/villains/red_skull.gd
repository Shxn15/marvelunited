extends VillainBehaviour
## Red Skull: effect ops of his cards (Hydra, fear track) that only he uses.


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("hail_hydra", _hail_hydra)
	library.register("hydra_insurgency", _insurgency)
	library.register("brainwashing", _brainwashing)
	library.register("subversion", _subversion)
	library.register("hydra_henchman", _henchman)


static func _hail_hydra(game: GameController, _params: Dictionary, _ctx: Dictionary) -> void:
	var steps := []
	var fear := 0
	var targets := []
	for loc in game.locations:
		var here := VillainEffects.present(game, loc.index)
		if not here.is_empty():
			fear += loc.count(Sym.CIVILIAN)
			steps.append(VillainEffects.discard_people.bind(game, loc, true))
			targets.append_array(here)
	for hero in targets:
		steps.append(game.damage_hero.bind(hero, 1))
	steps.append(game.advance_plot.bind(fear))
	game._add_steps(steps)


static func _insurgency(game: GameController, _params: Dictionary, _ctx: Dictionary) -> void:
	var count := 0
	for hero in game.heroes:
		count += int(game.crisis_tokens.get(hero, 0))
	game.advance_plot(count)


static func _brainwashing(game: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var steps := []
	for index in [ctx.location] + game.neighbors(ctx.location):
		for h in VillainEffects.present(game, index):
			steps.append(game.add_crisis.bind(h))
	game._add_steps(steps)


static func _subversion(game: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var loc: LocationState = game.locations[ctx.location]
	var count := loc.tokens.size()
	VillainEffects.discard_people(game, loc, false)
	game._add_steps([game.advance_plot.bind(count)])


static func _henchman(game: GameController, params: Dictionary, ctx: Dictionary) -> void:
	var targets := VillainEffects.present(game, ctx.location)
	if targets.is_empty():
		return
	var amount := int(params.amount)
	var options := [{"label":"%d Schaden pro Held vor Ort" % amount, "value":null}]
	# Auch ein Held an einem anderen Ort darf den gesamten Effekt verhindern.
	for hero in game.heroes:
		if not hero.ko:
			options.append({"label":"%s nimmt %d %s" % [hero.name, amount, "Krise" if amount == 1 else "Krisen"], "value":hero})
	var resolve := func(blocker):
		if blocker != null:
			game.add_crisis(blocker, amount)
		else:
			var steps := []
			for hero in targets:
				steps.append(game.damage_hero.bind(hero, amount))
			game._add_steps(steps)
	game.ask("%s in %s · Schaden verhindern?" % [ctx.threat.name, game.locations[ctx.location].name], options, resolve)
