extends RefCounted
## Mister Sinister as a hero: special abilities (effect ops in
## data/heroes/mister_sinister_hero.json). DNA tokens lie on storyline entries
## (entry["dna"]); Master Geneticist (starting hand) places them, Secret Agenda spends them.

const DNA := "dna"


static func register_into(library: EffectLibrary) -> void:
	library.register("master_geneticist", _master_geneticist, true)
	library.register("secret_agenda", _secret_agenda)
	library.register("master_manipulator", _master_manipulator)
	library.register_hook("turn_end", _place_dna)


static func _master_geneticist(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.log_msg("  Master Geneticist wirkt, solange die Karte offen in der Storyline liegt.")


static func _geneticist(game: GameController, h: HeroState) -> bool:
	if game.specials_blank(h):
		return false
	return game.storyline.any(func(e: Dictionary) -> bool:
		return game.in_force(e, h) and not e.get("facedown", false) and e.card.special_effects.any(func(x: Dictionary) -> bool: return x.get("op") == "master_geneticist"))


## End of his turn at a location with other heroes: 1 DNA on one of their face-up cards.
static func _place_dna(game: GameController, hero: HeroState, _played: bool) -> void:
	if hero.ko or not _geneticist(game, hero):
		return
	var options := []
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		var owner: Variant = entry.get("hero")
		if entry.get("type") == "hero" and owner != hero and not entry.get("facedown", false) and not entry.get(DNA, false) \
				and owner.location == hero.location and not owner.ko:
			options.append({"label":"#%d · %s · %s" % [i + 1, owner.name, entry.card.name], "value":i, "card":entry.card})
	if options.is_empty():
		return
	options.append({"label":"Keinen DNA-Marker legen", "value":-1})
	var place := func(i: int) -> void:
		if i >= 0:
			game.storyline[i][DNA] = true
			game.log_msg("  Master Geneticist · DNA-Marker auf „%s“." % game.storyline[i].card.name)
	game.ask("Master Geneticist · DNA-Marker legen?", options, place, hero, "storyline")


## Secret Agenda: spend a DNA token to use that card's special effect, then turn it down.
static func _secret_agenda(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		if entry.get(DNA, false) and not entry.get("facedown", false) and entry.card.has_special():
			options.append({"label":"#%d · %s · %s" % [i + 1, entry.hero.name, entry.card.name], "value":i, "card":entry.card, "details":entry.card.special_text})
	if options.is_empty():
		game.log_msg("  Secret Agenda · keine offene Karte mit DNA-Marker.")
		return
	var use := func(i: int) -> void:
		var entry: Dictionary = game.storyline[i]
		entry.erase(DNA)
		game.log_msg("  Secret Agenda · %s nutzt „%s“." % [hero.name, entry.card.name])
		game.queue_effects(entry.card.special_effects, {"hero": hero, "location": hero.location})
		game._add_steps([_turn_down.bind(game, entry)])
	game.ask("Secret Agenda · Welche Karte nutzen?", options, use, hero, "storyline")


static func _turn_down(game: GameController, entry: Dictionary) -> void:
	entry.facedown = true
	game.villain.behaviour.on_card_turned(game, entry.card)
	entry.erase("covered")
	game.villain.behaviour.on_storyline_flipped(game)


## Master Manipulator: he chooses the card another hero plays next (GameState.forced_pick).
static func _master_manipulator(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var pick := func(other: HeroState) -> void:
		game.forced_pick[other] = hero
		game.log_msg("  Master Manipulator · %s bestimmt die nächste Karte von %s." % [hero.name, other.name])
	game.ask("Master Manipulator · Welcher Held?", HeroEffects._other_options(game, hero), pick, hero, "hero",
		{"question":"Wessen nächste Karte bestimmst du?"})
