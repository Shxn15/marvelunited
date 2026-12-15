extends RefCounted
## Star-Lord: special abilities (effect ops in data/heroes/star_lord.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("give_other_token", _give_other_token)


static func _give_other_token(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for sym in Sym.ACTIONS:
		options.append({"label":Sym.label(sym),"value":sym})
	var choose_symbol := func(sym: String):
		var give := func(other: HeroState):
			other.tokens[sym] += 1
			game.log_msg("  %s erhält einen %s-Marker." % [other.name, Sym.label(sym)])
		game.ask("Problem Solver · Wer erhält den Marker?", HeroEffects._other_options(game, hero), give, hero, "hero")
	game.ask("Problem Solver · Markertyp wählen", options, choose_symbol, hero, "option")
