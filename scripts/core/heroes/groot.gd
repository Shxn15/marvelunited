extends RefCounted
## Groot: special abilities (effect ops in data/heroes/groot.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("move_other_adjacent", _move_other_adjacent)
	library.register("joint_attack", _joint_attack)


static func _move_other_adjacent(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var choose := func(other: HeroState):
		var options := []
		for i in game.neighbors(other.location):
			if i == game.villain.behaviour.blocked_location(game):
				continue
			options.append({"label": game.locations[i].name, "value": i})
		game.ask("I Am Groot? · Zielort", options, func(i: int): game.move_hero(other, i), hero, "location")
	game.ask("I Am Groot? · Anderen Helden wählen", HeroEffects._other_options(game, hero), choose, hero, "hero", ChoiceSpots.move("Welchen Helden bewegst du?"))


static func _joint_attack(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var options := HeroEffects._other_options(game, hero)
	if options.is_empty():
		HeroEffects._attack(game, hero, hero.location, 1)
		return
	var choose := func(other: HeroState):
		game._add_steps([HeroEffects._attack.bind(game, hero, hero.location, 1), HeroEffects._attack.bind(game, other, other.location, 1)])
	game.ask("I Am Groot! · Mitstreiter wählen", options, choose, hero, "hero", {"question":"Wer greift mit an?"})
