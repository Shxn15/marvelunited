extends RefCounted
## Squirrel Girl: special abilities (effect ops in data/heroes/squirrel_girl.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("squirrel_army", _squirrel_army)
	library.register("night_vision", _night_vision)
	library.register("common_sense", _common_sense)


static func _squirrel_army(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var steps := []
	for loc in game.locations:
		steps.append(_single_damage_at.bind(game, hero, loc.index))
	game._add_steps(steps)


static func _single_damage_at(game: GameController, hero: HeroState, index: int) -> void:
	var targets := HeroEffects._targets(game, index, 1)
	game.ask("Squirrel Army · " + game.locations[index].name, targets, func(kind: String): HeroEffects._hit(game, index, kind, 1), hero, "option")


static func _night_vision(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var card := HeroEffects._reveal_top_plan(game, "Night Vision")
	if card == null or card.movement == "stone":
		return
	var choose := func(bottom: bool):
		if bottom and not game.villain.deck.is_empty() and game.villain.deck.cards[0] == card:
			game.villain.deck.put_bottom(game.villain.deck.draw())
	game.ask("Night Vision · " + card.describe(), [{"label":"Oben lassen","value":false},{"label":"Unter das Deck legen","value":true}], choose, ctx.hero, "option")


static func _common_sense(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var count := 0
	for entry in game.storyline:
		if entry.get("type") == "hero" and entry.get("hero") == hero and not entry.get("facedown", false):
			var card: HeroCard = entry.card
			if card.has_special():
				count += 1
	if game.villain.in_play and count > game.villain.health:
		game._win("Squirrel Girl gewinnt durch Common Sense.")
	else:
		game.log_msg("  Common Sense: %d Spezialkarten, %d Schurken-LP." % [count, game.villain.health])
