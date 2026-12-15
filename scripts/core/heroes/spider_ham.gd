extends RefCounted
## Spider-Ham: special abilities (effect ops in data/heroes/spider_ham.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("toony_web", _toony_web)
	library.register("toony_essence", _toony_essence)


static func _toony_web(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.turn["toony_web"] = true
	game.log_msg("  Toony Web ist für das Zugende vorbereitet.")


static func _toony_essence(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.protect_last_card = true
	game.log_msg("  %s kann seine letzte Handkarte nicht durch Zwang verlieren." % hero.name)
