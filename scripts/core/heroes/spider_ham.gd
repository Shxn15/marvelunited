extends RefCounted
## Spider-Ham: special abilities (effect ops in data/heroes/spider_ham.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("toony_web", _toony_web)
	library.register_hook("turn_end", _web_at_turn_end)
	library.register("toony_essence", _toony_essence)
	library.register_guard("toony_essence", "last_card", 10, func(_game: GameController, h: HeroState) -> bool: return h.has_guard("toony_essence"))


static func _toony_web(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.turn["toony_web"] = true
	game.log_msg("  Toony Web ist für das Zugende vorbereitet.")


static func _toony_essence(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.guards["toony_essence"] = true
	game.log_msg("  %s kann seine letzte Handkarte nicht durch Zwang verlieren." % hero.name)


## Toony Web: ending the turn at the villain's location stops its next move.
static func _web_at_turn_end(game: GameController, h: HeroState, played: bool) -> void:
	if not played or not game.turn.get("toony_web", false) or not game.villain_at(h.location):
		return
	if game.six:
		game.six.prevent_move(game, h)
	else:
		game.skip_villain_move = true
		game.effect_titles["skip_villain_move"] = "Toony Web"
	game.log_msg("  Toony Web verhindert die nächste Schurkenbewegung.")
