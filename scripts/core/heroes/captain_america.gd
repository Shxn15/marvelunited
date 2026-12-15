extends RefCounted
## Captain America: special abilities (effect ops in data/heroes/captain_america.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("give_other_wild", _give_other_wild)


static func _give_other_wild(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var options := []
	for h in game.heroes:
		if h != ctx.hero and not h.ko:
			options.append({"label":h.name,"value":h})
	var give := func(h):
		h.tokens[Sym.WILD] += 1
		game.log_msg("%s erhält einen Joker-Marker." % h.name)
	game.ask("Leadership · Wer erhält einen Joker?", options, give, ctx.hero, "hero")
