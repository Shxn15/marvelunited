extends RefCounted
## Gambit: special abilities (effect ops in data/heroes/gambit.json).


static func register_into(library: EffectLibrary) -> void:
	library.register("master_thief", _master_thief)
	library.register("molecular_acceleration", _molecular_acceleration)


static func _token_options(h: HeroState) -> Array:
	var options := []
	for s in Sym.ALL:
		if int(h.tokens.get(s, 0)) > 0:
			options.append({"label":"%s (%d)" % [Sym.label(s), h.tokens[s]], "value":s})
	return options


## Master Thief: a wild token, then one action token of his choice from each other hero.
static func _master_thief(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var gambit: HeroState = ctx.hero
	gambit.tokens[Sym.WILD] = int(gambit.tokens.get(Sym.WILD, 0)) + 1
	game.log_msg("  %s erhält 1 Joker-Marker." % gambit.name)
	var steps := []
	for other: HeroState in game.heroes:
		if other != gambit and not other.eliminated and other.total_tokens() > 0:
			steps.append(_steal.bind(game, gambit, other))
	game._add_steps(steps)


static func _steal(game: GameController, gambit: HeroState, other: HeroState) -> void:
	var take := func(s: String) -> void:
		other.tokens[s] -= 1
		gambit.tokens[s] = int(gambit.tokens.get(s, 0)) + 1
		game.log_msg("  Master Thief · %s nimmt %s einen %s-Marker ab." % [gambit.name, other.name, Sym.label(s)])
	game.ask("Master Thief · Welchen Marker von %s nehmen?" % other.name, _token_options(other), take, gambit, "token")


## Molecular Acceleration: discard any action token for three attacks next door.
static func _molecular_acceleration(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var gambit: HeroState = ctx.hero
	var options := _token_options(gambit)
	if options.is_empty():
		game.log_msg("  Molecular Acceleration · kein Aktionsmarker zum Ablegen.")
		return
	options.append({"label":"Nicht ablegen", "value":""})
	var pay := func(s: String) -> void:
		if s.is_empty():
			return
		gambit.tokens[s] -= 1
		game.log_msg("  %s legt einen %s-Marker ab." % [gambit.name, Sym.label(s)])
		HeroEffects._remote_attack(game, {"amount": 3, "title": "Molecular Acceleration"}, ctx)
	game.ask("Molecular Acceleration · Welchen Marker ablegen?", options, pay, gambit, "token")
