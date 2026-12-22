extends RefCounted
## Yondu: special abilities (effect ops in data/heroes/yondu.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("turncoat", _turncoat)
	library.register("yaka_whirlwind", _yaka_whirlwind)


static func _turncoat(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var loc: LocationState = game.locations[hero.location]
	var swap := func(yes: bool):
		if not yes:
			return
		for i in loc.tokens.size():
			match loc.tokens[i]:
				Sym.THUG, Sym.DOOMBOT:
					loc.tokens[i] = Sym.CIVILIAN
				Sym.CIVILIAN:
					loc.tokens[i] = Sym.THUG
		loc.convert_civilians()
		game.log_msg("  Yondu tauscht Zivilisten und Handlanger an seinem Ort.")
	game.ask("Turncoat", [{"label":"Alle austauschen","value":true},{"label":"Nicht austauschen","value":false}], swap, hero, "option")


static func _yaka_whirlwind(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	_whirlwind_step(game, hero.location)


static func _whirlwind_step(game: GameController, i: int) -> void:
	if game.game_over or game.locations.is_empty():
		return
	var loc: LocationState = game.locations[i]
	var before := loc.count(Sym.THUG)
	if before <= 0:
		return
	game.defeat_thug(i)
	if loc.count(Sym.THUG) < before:
		var next: int = (i + 1) % game.locations.size()
		game._add_steps([_whirlwind_step.bind(game, next)])
