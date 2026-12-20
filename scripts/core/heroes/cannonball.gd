extends RefCounted
## Cannonball (X-Force): special abilities (effect ops in data/heroes/cannonball.json).


static func register_into(library: EffectLibrary) -> void:
	library.register("energy_field_propulsion", _propulsion, true)
	library.register_hook("hero_moved", _moved)


## Energy Field Propulsion: for the whole turn, each move earns an attack token.
static func _propulsion(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.turn["energy_field_propulsion"] = true
	game.log_msg("  Energy Field Propulsion · jede Bewegung in diesem Zug bringt 1 Angriffsmarker.")


static func _moved(game: GameController, hero: HeroState, origin: int, destination: int) -> void:
	if not game.turn.get("energy_field_propulsion", false) or game.phase != GameController.Phase.HERO_ACTIONS \
			or hero != game.active_hero() or origin == destination:
		return
	hero.tokens[Sym.ATTACK] = int(hero.tokens.get(Sym.ATTACK, 0)) + 1
	game.log_msg("  Energy Field Propulsion · %s erhält 1 Angriffsmarker." % hero.name)
