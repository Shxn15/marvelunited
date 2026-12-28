extends RefCounted
## Rogue: special abilities (effect ops in data/heroes/rogue.json). The absorbed card
## of another hero is turned face down at the end of her turn.

const ABSORBED := "absorbed"


static func register_into(library: EffectLibrary) -> void:
	library.register("ability_absorption", _ability_absorption)
	library.register("power_absorption", _power_absorption)
	library.register_hook("turn_end", _turn_end)


static func _cards(game: GameController, rogue: HeroState, special: bool) -> Array:
	var options := []
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		if entry.get("type") == "hero" and entry.get("hero") != rogue and not entry.get("facedown", false) \
				and (not special or entry.card.has_special()):
			var text: String = entry.card.special_text if special else Sym.list_text(GameController.story_symbols(entry))
			options.append({"label":"#%d · %s · %s" % [i + 1, entry.hero.name, entry.card.name], "value":i, "card":entry.card, "details":text})
	return options


static func _absorb(game: GameController, entry: Dictionary) -> void:
	var absorbed: Array = game.turn.get(ABSORBED, [])
	absorbed.append(entry)
	game.turn[ABSORBED] = absorbed


## Ability Absorption: the special effect of another hero's face-up card, as her own.
static func _ability_absorption(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var rogue: HeroState = ctx.hero
	var use := func(i: int) -> void:
		var entry: Dictionary = game.storyline[i]
		_absorb(game, entry)
		game.log_msg("  Ability Absorption · %s nutzt „%s“." % [rogue.name, entry.card.name])
		game.queue_effects(entry.card.special_effects, {"hero": rogue, "location": rogue.location})
	game.ask("Ability Absorption · Welchen Spezialeffekt nutzen?", _cards(game, rogue, true), use, rogue, "storyline")


## Power Absorption: the action symbols at the bottom of another hero's face-up card.
static func _power_absorption(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var rogue: HeroState = ctx.hero
	var use := func(i: int) -> void:
		var entry: Dictionary = game.storyline[i]
		_absorb(game, entry)
		var symbols: Array = GameController.story_symbols(entry)
		for s in symbols:
			game.turn.pool[s] = int(game.turn.pool.get(s, 0)) + 1
		game.log_msg("  Power Absorption · %s erhält %s." % [rogue.name, Sym.list_text(symbols)])
	game.ask("Power Absorption · Wessen Symbole nutzen?", _cards(game, rogue, false), use, rogue, "storyline")


static func _turn_end(game: GameController, _hero: HeroState, _played: bool) -> void:
	var absorbed: Array = game.turn.get(ABSORBED, [])
	if absorbed.is_empty():
		return
	for entry: Dictionary in absorbed:
		entry.facedown = true
		game.villain.behaviour.on_card_turned(game, entry.card)
		entry.erase("covered")
		game.log_msg("  Die Karte „%s“ von %s wird umgedreht." % [entry.card.name, entry.hero.name])
	game.villain.behaviour.on_storyline_flipped(game)
