extends RefCounted
## Wolverine: special abilities (effect ops in data/heroes/wolverine.json).
## Healing Factor works while its card lies face up in the storyline: at the end of a
## villain turn Wolverine may draw a card when he holds fewer than three.


static func register_into(library: EffectLibrary) -> void:
	library.register("healing_factor", _healing_factor, true)
	library.register_hook("villain_turn_end", _after_villain_turn)


static func _healing_factor(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	game.log_msg("  Healing Factor wirkt, solange die Karte offen in der Storyline liegt.")


## Heroes with a face-up Healing Factor in the storyline.
static func healers(game: GameController) -> Array:
	var result := []
	for entry: Dictionary in game.storyline:
		if entry.get("type") != "hero" or entry.get("facedown", false):
			continue
		var h: HeroState = entry.hero
		if h not in result and entry.card.special_effects.any(func(e: Dictionary) -> bool: return e.get("op") == "healing_factor"):
			result.append(h)
	return result


static func _after_villain_turn(game: GameController) -> void:
	if game.game_over or game.specials_blank():
		return
	for h: HeroState in healers(game):
		if not h.ko and not h.eliminated and h.hand.size() < 3 and not h.deck.is_empty():
			game._add_steps([_offer.bind(game, h)])


static func _offer(game: GameController, h: HeroState) -> void:
	if h.ko or h.hand.size() >= 3 or h.deck.is_empty():
		return
	var draw := func(yes: bool) -> void:
		if yes and h.draw_cards(1) > 0:
			game.log_msg("  Healing Factor · %s zieht 1 Karte." % h.name)
	game.ask("Healing Factor · %s: 1 Karte ziehen?" % h.name,
		[{"label":"1 Karte ziehen","value":true},{"label":"Nicht ziehen","value":false}], draw, h, "option")
