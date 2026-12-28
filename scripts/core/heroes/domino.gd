extends RefCounted
## Domino (X-Force): special abilities (effect ops in data/heroes/domino.json).
## Probability Manipulation works while it is the hero's newest card in the storyline:
## after each hero turn the villain's next move is held, or released again.

const TITLE := "Probability Manipulation"


static func register_into(library: EffectLibrary) -> void:
	library.register("probability_manipulation", _probability_manipulation, true)
	library.register_hook("turn_end", _check)


static func _probability_manipulation(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.log_msg("  %s · solange dies die neueste Karte des Helden ist, bewegt sich kein Schurke." % TITLE)


static func active(game: GameController) -> bool:
	for h: HeroState in game.heroes:
		if h.eliminated or game.specials_blank(h):
			continue
		for i in range(game.storyline.size() - 1, -1, -1):
			var entry: Dictionary = game.storyline[i]
			if entry.type == "hero" and game.in_force(entry, h):
				if not entry.get("facedown", false) and entry.card.special_effects.any(func(e: Dictionary) -> bool: return e.get("op") == "probability_manipulation"):
					return true
				break
	return false


static func _check(game: GameController, _hero: HeroState, _played: bool) -> void:
	if active(game):
		game.skip_villain_move = true
		game.effect_titles["skip_villain_move"] = TITLE
	elif game.skip_villain_move and game.effect_titles.get("skip_villain_move") == TITLE:
		game.skip_villain_move = false
