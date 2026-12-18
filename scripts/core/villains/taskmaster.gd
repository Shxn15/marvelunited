extends VillainBehaviour
## Taskmaster: effect ops of his cards that only he uses.


## Effect ops only this villain uses (listed in VillainEffects.VILLAIN_RULES).
static func register_into(library: EffectLibrary) -> void:
	library.register("copycat", _copycat)
	library.register("dark_schemes", _dark_schemes)


static func _copycat(game: GameController, params: Dictionary, ctx: Dictionary) -> void:
	# Nur die gedruckten Symbole der letzten zwei Heldenkarten zählen.
	var count := 0
	var remaining := 2
	for i in range(game.storyline.size()-1, -1, -1):
		var entry: Dictionary = game.storyline[i]
		if entry.type == "hero":
			count += entry.card.symbols.count(params.symbol)
			remaining -= 1
			if remaining == 0:
				break
	game.log_msg("  Copycat · %d × %s." % [count, Sym.label(params.symbol)])
	var steps := []
	for i in count:
		steps.append(game.place_token.bind(ctx.location, params.token))
	game._add_steps(steps)


static func _dark_schemes(game: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	if VillainEffects.present(game, ctx.location).is_empty():
		game.add_crisis(game.locations[ctx.location])
