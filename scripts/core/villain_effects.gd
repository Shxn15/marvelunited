class_name VillainEffects
extends RefCounted
## Die Karten verweisen per "op" auf diese Effekte. Ein Schritt pro Ort oder
## Ziel hält Marker, Schadenswahl und mögliche K.O.-Folgen in Spielreihenfolge.

static func register_into(library: EffectLibrary) -> void:
	library.register("hail_hydra", _hail_hydra)
	library.register("hydra_insurgency", _insurgency)
	library.register("brainwashing", _brainwashing)
	library.register("subversion", _subversion)
	library.register("hydra_henchman", _henchman)
	library.register("copycat", _copycat)
	library.register("dark_schemes", _dark_schemes)


static func _present(game: GameController, index: int) -> Array:
	return game.heroes_at(index).filter(func(h): return not h.ko)


static func _discard(game: GameController, loc: LocationState, civilians_only: bool) -> void:
	var count := loc.count(Sym.CIVILIAN) if civilians_only else loc.tokens.size()
	if count == 0:
		return
	if civilians_only:
		loc.tokens = loc.tokens.filter(func(t): return t != Sym.CIVILIAN)
	else:
		loc.tokens.clear()
	# Ablegen zählt weder als Rettung noch als besiegter Handlanger.
	var message := "%d %s entfernt" % [count, "Zivilisten" if civilians_only else "Personenmarker"]
	game.log_msg("  %s · %s." % [loc.name, message])
	game.cue({"kind":"discard_tokens", "location":loc.index, "message":message})


static func _hail_hydra(game: GameController, _params: Dictionary, _ctx: Dictionary) -> void:
	var steps := []
	var fear := 0
	var targets := []
	for loc in game.locations:
		var here := _present(game, loc.index)
		if not here.is_empty():
			fear += loc.count(Sym.CIVILIAN)
			steps.append(_discard.bind(game, loc, true))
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
		for h in _present(game, index):
			steps.append(game.add_crisis.bind(h))
	game._add_steps(steps)


static func _subversion(game: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var loc: LocationState = game.locations[ctx.location]
	var count := loc.tokens.size()
	_discard(game, loc, false)
	game._add_steps([game.advance_plot.bind(count)])


static func _henchman(game: GameController, params: Dictionary, ctx: Dictionary) -> void:
	var targets := _present(game, ctx.location)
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


static func _copycat(game: GameController, params: Dictionary, ctx: Dictionary) -> void:
	# Nur die gedruckten Symbole der letzten zwei Heldenkarten zählen.
	var count := 0
	var remaining := 2
	for i in range(game.storyline.size()-1, -1, -1):
		var entry: Dictionary = game.storyline[i]
		if entry.type == "hero":
			count += entry.card.symbols.count(params.symbol)
			remaining -= 1
			if remaining == 0:
				break
	game.log_msg("  Copycat · %d × %s." % [count, Sym.label(params.symbol)])
	var steps := []
	for i in count:
		steps.append(game.place_token.bind(ctx.location, params.token))
	game._add_steps(steps)


static func _dark_schemes(game: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	if _present(game, ctx.location).is_empty():
		game.add_crisis(game.locations[ctx.location])
