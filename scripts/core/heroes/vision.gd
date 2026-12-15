extends RefCounted
## Vision: special abilities (effect ops in data/heroes/vision.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("evolving_intellect", _evolving_intellect)
	library.register("solar_gem_blast", _solar_gem_blast)


static func _evolving_intellect(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var amount := 0
	for loc in game.locations:
		if loc.free_slots() <= 0:
			amount += 1
	hero.tokens[Sym.WILD] += amount
	game.log_msg("  Vision erhält %d Joker-Marker." % amount)


static func _solar_amount(game: GameController) -> int:
	var amount := 0
	var seen := 0
	for i in range(game.storyline.size() - 1, -1, -1):
		var entry: Dictionary = game.storyline[i]
		if entry.get("type") != "hero":
			continue
		var symbols: Array = game.story_symbols(entry)
		amount += symbols.count(Sym.ATTACK)
		seen += 1
		if seen == 4:
			break
	return amount


static func _solar_gem_blast(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var amount := _solar_amount(game)
	if amount <= 0:
		return
	var targets := HeroEffects._targets(game, hero.location, amount)
	game.ask("Solar Gem Blast · Einzelziel", targets, func(kind: String): HeroEffects._hit(game, hero.location, kind, amount), hero, "option")
