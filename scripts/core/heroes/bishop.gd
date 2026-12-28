extends RefCounted
## Bishop: special abilities (effect ops in data/heroes/bishop.json).
## Energy Absorption: an attack token and one ignored damage until his next turn.
## Energy Resistance: while face up in the storyline, no damage from adjacent locations
## (the location of the effect that deals it, GameState.effect_location).


static func register_into(library: EffectLibrary) -> void:
	library.register("energy_absorption", _energy_absorption, true)
	library.register("energy_resistance", _energy_resistance, true)
	library.register_guard("energy_resistance", "dodge", 5, _resist)
	library.register_guard("energy_absorption", "dodge", 10, _absorb)


static func _energy_absorption(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.tokens[Sym.ATTACK] = int(hero.tokens.get(Sym.ATTACK, 0)) + 1
	hero.guards["energy_absorption"] = true
	game.log_msg("  %s erhält 1 Angriffsmarker und ignoriert bis zu seinem nächsten Zug 1 Schaden." % hero.name)


static func _energy_resistance(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.log_msg("  Energy Resistance wirkt, solange die Karte offen in der Storyline liegt.")


static func _absorb(game: GameController, h: HeroState, amount: int) -> bool:
	if not h.has_guard("energy_absorption"):
		return false
	h.guards.erase("energy_absorption")
	game.log_msg("  Energy Absorption · %s ignoriert 1 Schaden." % h.name)
	HeroDamage._apply_hero_damage(game, h, amount - 1)
	return true


static func _resist(game: GameController, h: HeroState, _amount: int) -> bool:
	if game.effect_location < 0 or not game.is_adjacent(h.location, game.effect_location) or game.specials_blank(h):
		return false
	for entry: Dictionary in game.storyline:
		if game.in_force(entry, h) and not entry.get("facedown", false) and entry.card.special_effects.any(func(e: Dictionary) -> bool: return e.get("op") == "energy_resistance"):
			game.log_msg("  Energy Resistance · %s erleidet keinen Schaden von %s." % [h.name, game.locations[game.effect_location].name])
			return true
	return false
