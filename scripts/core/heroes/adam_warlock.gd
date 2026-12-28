extends RefCounted
## Adam Warlock: special abilities (effect ops in data/heroes/adam_warlock.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("quantum_magic", _quantum_magic)
	library.register("immortality", _immortality, true)
	library.register_guard("immortality", "last_card", 20, _keeps_last_card)
	library.register("avatar_of_life", _avatar_of_life, true)


static func _avatar_of_life(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.skip_next_plan = true
	game.effect_titles["skip_next_plan"] = "Avatar of Life"


static func _immortality(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.log_msg("  Immortality schützt die letzte Handkarte, solange die Karte offen ausliegt.")


static func _quantum_magic(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var slots: Array = []
	var cards: Array = []
	for i in game.villain.deck.size():
		var card: MasterPlanCard = game.villain.deck.cards[i]
		if game.gauntlet.marker(card):
			continue
		slots.append(i)
		cards.append(card)
		if slots.size() == 3:
			break
	_quantum_order(game, ctx.hero, slots, cards)


static func _quantum_order(game: GameController, hero: HeroState, slots: Array, cards: Array) -> void:
	if slots.is_empty():
		return
	var options := []
	for i in cards.size():
		var card: MasterPlanCard = cards[i]
		options.append({"label":card.describe(), "value":i, "art":card.art})
	var choose := func(i: int):
		var slot: int = slots.pop_front()
		var card: MasterPlanCard = cards.pop_at(i)
		game.villain.deck.cards[slot] = card
		_quantum_order(game, hero, slots, cards)
	game.ask("Quantum Magic · Nächste Karte festlegen", options, choose, hero, "option")


## Immortality: protects the last hand card while the card lies face up.
static func _keeps_last_card(game: GameController, h: HeroState) -> bool:
	for entry in game.storyline:
		if entry.get("type") == "hero" and game.in_force(entry, h) and not entry.get("facedown", false):
			var card: HeroCard = entry.card
			if card.special_effects.any(func(effect): return effect.get("op") == "immortality"):
				return true
	return false
