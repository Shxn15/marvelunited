extends RefCounted
## Ghost-Spider: special abilities (effect ops in data/heroes/ghost_spider.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("swap_threats", _swap_threats)


static func _swap_threats(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := []
	for loc in game.locations:
		if loc.has_active_threat():
			options.append({"label": loc.name + " · " + loc.threat.name, "value": loc.index, "location": loc.index, "target": ChoiceSpots.THREAT})
	var first := func(a: int):
		var rest := options.filter(func(o): return o.value != a)
		var second := func(b: int):
			var saved: ThreatCard = game.locations[a].threat
			game.locations[a].threat = game.locations[b].threat
			game.locations[b].threat = saved
			game.locations[a].convert_civilians()
			game.locations[b].convert_civilians()
			game.log_msg("  Bedrohungen in %s und %s getauscht." % [game.locations[a].name, game.locations[b].name])
		game.ask("Webweaver · Zweite Bedrohung", rest, second, hero, "location", ChoiceSpots.help("Plätze tauschen"))
	game.ask("Webweaver · Erste Bedrohung", options, first, hero, "location", ChoiceSpots.help("Plätze tauschen"))
