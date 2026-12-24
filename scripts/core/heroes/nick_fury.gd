extends RefCounted
## Nick Fury: special abilities (effect ops in data/heroes/nick_fury.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("director_of_shield", _director_of_shield)


static func _director_of_shield(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var symbol := str(p.get("symbol", Sym.MOVE))
	var options := []
	for hero in game.heroes:
		if not hero.ko and not hero.eliminated:
			options.append({"label":hero.name,"value":hero})
	var choose := func(hero: HeroState):
		match symbol:
			Sym.MOVE:
				var targets := [{"label":"Nicht bewegen","value":hero.location}]
				var reachable := {}
				for direction in [-1,1]:
					var index := hero.location
					var cost := 0
					for step in range(2):
						cost += 2 if game.locations[index].has_passive("entangling_trap") else 1
						if cost > 2:
							break
						index = posmod(index+direction, game.locations.size())
						reachable[index] = true
				for index in reachable:
					targets.append({"label":game.locations[index].name,"value":index})
				var move := func(index: int):
					if index != hero.location:
						game.move_hero(hero,index)
				game.ask("Director of S.H.I.E.L.D. · Zielort", targets, move, hero, "location")
			Sym.HEROIC:
				HeroEffects._heroic_at(game,hero,hero.location,2)
			Sym.ATTACK:
				HeroEffects._attack(game,hero,hero.location,2)
	game.ask("Director of S.H.I.E.L.D. · Held wählen", options, choose, ctx.hero, "hero", {"question":"Wer erhält 2 × %s?" % Sym.label(symbol)})
