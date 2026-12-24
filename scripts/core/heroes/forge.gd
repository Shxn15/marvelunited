extends RefCounted
## Forge: special abilities (effect ops in data/heroes/forge.json). Both work for the
## turn through flags HeroActions reads: double_threat_heroic and reach_location.


static func register_into(library: EffectLibrary) -> void:
	library.register("intuitive_genius", _intuitive_genius, true)
	library.register("spirit_sight", _spirit_sight, true)


## Intuitive Genius: each heroic action on a threat places two.
static func _intuitive_genius(game: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	game.turn["double_threat_heroic"] = true


## Spirit Sight: heroic and attack actions also work at one other chosen location.
static func _spirit_sight(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for loc: LocationState in game.locations:
		if loc.index != hero.location:
			options.append({"label":loc.name, "value":loc.index, "location":loc.index})
	var pick := func(i: int) -> void:
		game.turn["reach_location"] = i
		game.log_msg("  Spirit Sight · %s wirkt in diesem Zug auch in %s." % [hero.name, game.locations[i].name])
	game.ask("Spirit Sight · Welchen Ort wählst du?", options, pick, hero, "location", ChoiceSpots.help("Deine Aktionen wirken auch hier"))
