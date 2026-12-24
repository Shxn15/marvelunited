extends RefCounted
## Rocket: special abilities (effect ops in data/heroes/rocket.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("rocket_tinker", _rocket_tinker)
	library.register("rocket_senses", _rocket_senses)


static func _rocket_tinker(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var choose := func(double_use: bool):
		if double_use:
			game.turn["double_tokens"] = true
			game.log_msg("  Aktionsmarker können in diesem Zug zweimal genutzt werden.")
		else:
			hero.tokens[Sym.WILD] += 1
			game.log_msg("  Rocket erhält einen Joker-Marker.")
	game.ask("Master Tinkerer", [{"label":"Joker-Marker erhalten","value":false},{"label":"Aktionsmarker zweimal nutzen","value":true}], choose, hero, "option")


static func _rocket_senses(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var choose := func(convert: bool):
		if convert:
			_convert_rocket_tokens(game, hero)
		else:
			hero.tokens[Sym.WILD] += 1
			game.log_msg("  Rocket erhält einen Joker-Marker.")
	game.ask("Raccoon Senses", [{"label":"Joker-Marker erhalten","value":false},{"label":"Aktionsmarker umwandeln","value":true}], choose, hero, "option")


static func _convert_rocket_tokens(game: GameController, hero: HeroState) -> void:
	var options := [{"label":"Fertig","value":""}]
	for sym in Sym.ACTIONS:
		if int(hero.tokens.get(sym, 0)) > 0:
			options.append({"label": Sym.label(sym) + " in Joker umwandeln","value":sym})
	var convert := func(sym: String):
		if sym.is_empty():
			return
		hero.tokens[sym] -= 1
		hero.tokens[Sym.WILD] += 1
		game.log_msg("  Rocket wandelt einen Aktionsmarker in einen Joker um.")
		_convert_rocket_tokens(game, hero)
	game.ask("Raccoon Senses · Marker wählen", options, convert, hero, "option", {"question":"Welcher Marker wird ein Joker?"})
