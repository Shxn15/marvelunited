extends RefCounted
## Jean Grey: special abilities (effect ops in data/heroes/jean_grey.json).


static func register_into(library: EffectLibrary) -> void:
	library.register("major_telekinesis", _major_telekinesis)
	library.register("swap_previous_story", _swap_previous_story)


## One heroic action and one attack, each in her own or an adjacent location.
static func _major_telekinesis(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var indices: Array = [hero.location] + game.neighbors(hero.location)
	var options := []
	for i in indices:
		if not HeroEffects._heroic_targets(game, hero, game.locations[i], 1).is_empty():
			options.append({"label":game.locations[i].name, "value":i, "location":i})
	var attack := func() -> void:
		HeroEffects.SharedOps._split_attack_step(game, hero, indices, 1)
	if options.is_empty():
		attack.call()
		return
	options.append({"label":"Keine Heldentat", "value":-1})
	var heroic := func(i: int) -> void:
		if i >= 0:
			HeroEffects._heroic_at(game, hero, i, 1)
		game._add_steps([attack])
	game.ask("Major Telekinesis · Ort für die Heldentat", options, heroic, hero, "location")


## Telepathy: the previous hero card trades places with any other hero card.
static func _swap_previous_story(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var current: int = game.storyline.find(game.turn.get("entry", {}))
	var previous := game.previous_hero_entry(current if current >= 0 else game.storyline.size())
	var from: int = game.storyline.find(previous)
	if from < 0:
		game.log_msg("  Telepathy · keine vorherige Heldenkarte.")
		return
	var options := []
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		if i != from and i != current and entry.type == "hero" and not entry.get("facedown", false):
			options.append({"label":"#%d · %s · %s" % [i + 1, entry.hero.name, entry.card.name], "value":i, "details":entry.card.describe()})
	if options.is_empty():
		game.log_msg("  Telepathy · keine andere Heldenkarte in der Storyline.")
		return
	var swap := func(i: int) -> void:
		var before: Array = HeroEffects._shared_symbols(game)
		var moved: Dictionary = game.storyline[from]
		game.storyline[from] = game.storyline[i]
		game.storyline[i] = moved
		var after: Array = HeroEffects._shared_symbols(game)
		if game.turn.has("pool"):
			for symbol in Sym.ALL:
				game.turn.pool[symbol] = maxi(0, int(game.turn.pool.get(symbol, 0)) + after.count(symbol) - before.count(symbol))
		game.log_msg("  Telepathy · %s tauscht die vorherige Heldenkarte mit #%d." % [hero.name, i + 1])
	game.ask("Telepathy · Mit welcher Heldenkarte tauschen?", options, swap, hero, "storyline")
