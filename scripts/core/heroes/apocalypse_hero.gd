extends RefCounted
## Immortality remains in force only while the matching entry is face up.


static func register_into(library: EffectLibrary) -> void:
	library.register("eternal_mutant", _immortality)
	library.register("ancient_power", _power)
	library.register_hook("ko_response", _survives)
	library.register_hook("turn_end", _turn_over)


static func _immortality(g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	g.log_msg("  Immortality · %s zieht %d Karte." % [h.name, h.draw_cards(1)])


static func _survives(g: GameController, h: HeroState) -> bool:
	if g.specials_blank(h):
		return false
	for entry: Dictionary in g.storyline:
		if entry.get("hero") == h and not entry.get("facedown", false) and entry.card.special_effects.any(func(e): return e.op == "eternal_mutant"):
			g.log_msg("  Immortality · Kein Schurkeneffekt durch dieses K. o.")
			return true
	return false


static func _power(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	if g.turn.has("entry"):
		g.turn["flip_ancient"] = g.turn.entry
	match p.power:
		"survival":
			HeroEffects.damage_everything_else(g, h)
		"celestial":
			h.tokens[Sym.WILD] += 2
			g.log_msg("  %s erhält 2 Joker." % h.name)
		"molecular":
			g.log_msg("  %s zieht %d Karten." % [h.name, h.draw_cards(2)])


static func _turn_over(g: GameController, _h: HeroState, _played: bool) -> void:
	var entry: Dictionary = g.turn.get("flip_ancient", {})
	if not entry.is_empty() and not entry.get("facedown", false) and entry in g.storyline:
		entry.facedown = true
		g.villain.behaviour.on_card_turned(g, entry.card)
		g.villain.behaviour.on_storyline_flipped(g)
		g.log_msg("  %s wird umgedreht." % entry.card.name)
