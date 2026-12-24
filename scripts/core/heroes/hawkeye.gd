extends RefCounted
## Hawkeye: special abilities (effect ops in data/heroes/hawkeye.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("master_marksman", _master_marksman, true)
	library.register_action("marksman_convert", _marksman_offers, _marksman_convert, "2 Angriffe erhalten")
	library.register("longshot", _longshot)
	library.register("martial_artist", _martial_artist, true)
	library.register_guard("martial_artist", "dodge", 20, _dodge, _redirect)


static func _master_marksman(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	var sources := {}
	var symbols: Array = HeroEffects._shared_symbols(game)
	for symbol in Sym.ALL:
		sources[symbol] = mini(symbols.count(symbol), int(game.turn.pool.get(symbol, 0)))
	game.turn["marksman_sources"] = sources


## After Master Marksman: each shared symbol may become two attacks.
static func _marksman_offers(game: GameController) -> Array:
	var offers: Array = []
	for symbol in Sym.ALL:
		if _can_convert(game, symbol):
			offers.append({"kind":"marksman_convert","symbol":symbol,"label":"Master Marksman · Symbol in zwei Angriffe umwandeln"})
	return offers


static func _marksman_convert(game: GameController, action: Dictionary) -> void:
	var symbol := str(action.get("symbol", ""))
	if _can_convert(game, symbol):
		game.turn.marksman_sources[symbol] -= 1
		game.turn.pool[symbol] -= 1
		game.turn.pool[Sym.ATTACK] += 2
		game.turn.pool_spent[symbol] = int(game.turn.pool_spent.get(symbol, 0)) + 1
		game.turn.spent[symbol] = int(game.turn.spent.get(symbol, 0)) + 1
		game.log_msg("  Master Marksman · zwei Angriffe erhalten.")


static func _can_convert(game: GameController, symbol: String) -> bool:
	return symbol in Sym.ALL and int(game.turn.get("marksman_sources", {}).get(symbol, 0)) > 0 and int(game.turn.get("pool", {}).get(symbol, 0)) > 0


static func _longshot(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var opposite := posmod(hero.location + int(game.locations.size() / 2.0), game.locations.size())
	HeroEffects._attack(game, hero, opposite, 2)


static func _martial_artist(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.guards["martial_artist"] = true


## Martial Artist: damage may go to enemies at Hawkeye's location instead.
static func _dodge(game: GameController, h: HeroState, amount: int) -> bool:
	if not h.has_guard("martial_artist") or HeroEffects._targets(game, h.location, 1).is_empty():
		return false
	game._add_steps([game._guard_step.bind(h, amount, "martial_artist")])
	return true


static func _redirect(game: GameController, h: HeroState, amount: int) -> void:
	if amount <= 0 or h.ko or h.invulnerable or game.game_over:
		return
	var options := HeroEffects._targets(game, h.location, 1)
	if options.is_empty():
		HeroDamage._deal_hero_damage(game, h, amount)
		return
	options.append({"label":"Schaden selbst erleiden","value":"self"})
	var choose := func(kind: String):
		if kind == "self":
			HeroDamage._deal_hero_damage(game, h, 1)
		else:
			HeroEffects._hit(game, h.location, kind, 1)
		if amount > 1:
			game._add_steps([game._guard_step.bind(h, amount - 1, "martial_artist")])
	game.ask("Martial Artist · Schaden umleiten", options, choose, h, "option", ChoiceSpots.harm("1 Schaden"))
