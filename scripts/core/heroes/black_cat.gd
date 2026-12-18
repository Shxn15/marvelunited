extends RefCounted
## Black Cat: special abilities (effect ops in data/heroes/black_cat.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("cat_instincts", _cat_instincts)
	library.register("cat_luck", _cat_luck, true)


static func _cat_instincts(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	game._add_steps([_cat_token.bind(game, hero), _cat_token.bind(game, hero)])


static func _cat_token(game: GameController, hero: HeroState) -> void:
	var options := []
	for symbol in [Sym.MOVE, Sym.ATTACK, Sym.HEROIC]:
		options.append({"label":Sym.label(symbol), "value":symbol})
	var gain := func(symbol: String):
		hero.tokens[symbol] += 1
	game.ask("Cat Instincts · Marker auswählen", options, gain, hero, "option")


static func _cat_luck(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	game.plan_luck_hero = ctx.hero
