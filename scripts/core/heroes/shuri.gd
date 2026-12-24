extends RefCounted
## Shuri: special abilities (effect ops in data/heroes/shuri.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("young_genius", _young_genius)


static func _young_genius(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for other in game.heroes:
		if not other.ko:
			options.append({"label":other.name,"value":other})
	var give := func(other: HeroState):
		other.tokens[Sym.WILD] += 1
		game.log_msg("  %s erhält einen Joker-Marker." % other.name)
		var limit := mini(maxi(0, 3 - other.hand.size()), other.deck.size())
		if limit == 0:
			return
		var draw_options := []
		for n in range(limit + 1):
			draw_options.append({"label":"%d Karte(n) ziehen" % n,"value":n})
		var draw := func(n: int):
			var drawn := other.draw_cards(n)
			game.log_msg("  %s zieht %d Karte(n)." % [other.name, drawn])
		game.ask("Young Genius · Karten ziehen?", draw_options, draw, other, "option")
	game.ask("Young Genius · Empfänger wählen", options, give, hero, "hero", {"question":"Wer erhält einen Joker und Karten?"})
