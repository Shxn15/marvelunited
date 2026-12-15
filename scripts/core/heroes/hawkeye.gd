extends RefCounted
## Hawkeye: special abilities (effect ops in data/heroes/hawkeye.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("master_marksman", _master_marksman)
	library.register("longshot", _longshot)
	library.register("martial_artist", _martial_artist)


static func _master_marksman(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	var sources := {}
	var symbols: Array = HeroEffects._shared_symbols(game)
	for symbol in Sym.ALL:
		sources[symbol] = mini(symbols.count(symbol), int(game.turn.pool.get(symbol, 0)))
	game.turn["marksman_sources"] = sources


static func _longshot(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var opposite := posmod(hero.location + int(game.locations.size() / 2.0), game.locations.size())
	HeroEffects._attack(game, hero, opposite, 2)


static func _martial_artist(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.martial_artist = true
