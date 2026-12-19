extends RefCounted
## Iceman: special abilities (effect ops in data/heroes/iceman.json).
## Cryokinesis stuns the villain or a henchman at his location: the next villain turn
## skips its BAM! (GameState.stunned, cleared after that turn by VillainTurn).


static func register_into(library: EffectLibrary) -> void:
	library.register("cryokinesis", _cryokinesis)


static func _cryokinesis(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	if game.villain.in_play and game.villain.location == hero.location and game.villain not in game.stunned:
		options.append({"label":game.villain.name, "value":game.villain})
	var loc: LocationState = game.locations[hero.location]
	if loc.has_active_threat() and loc.threat.henchman and loc.threat not in game.stunned:
		options.append({"label":loc.threat.name, "value":loc.threat})
	var stun := func(target: Object) -> void:
		game.stunned.append(target)
		game.log_msg("  Cryokinesis · %s ist betäubt." % target.name)
	game.ask("Cryokinesis · Wen betäubst du?", options, stun, hero, "option")
