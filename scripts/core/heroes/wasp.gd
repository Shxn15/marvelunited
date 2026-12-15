extends RefCounted
## Wasp: special abilities (effect ops in data/heroes/wasp.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("wings", _wings)


static func _wings(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var origin := h.location
	var options := HeroEffects._destinations(game,h)
	options.append({"label":"Nicht bewegen","value":origin})
	var move := func(i: int):
		if i == origin:
			return
		var others: Array = game.heroes.filter(func(other): return other != h and not other.ko and other.location == origin)
		game.move_hero(h,i)
		_wings_passengers(game,h,others,i)
	game.ask("Wings · Ziel wählen",options,move,h,"location")


static func _wings_passengers(game: GameController, hero: HeroState, others: Array, destination: int) -> void:
	if others.is_empty():
		return
	var passenger: HeroState = others.pop_front()
	var take := func(yes: bool):
		if yes:
			game.move_hero(passenger,destination)
		_wings_passengers(game,hero,others,destination)
	game.ask("Wings · %s mitnehmen?" % passenger.name,[{"label":"Mitnehmen","value":true},{"label":"Hier lassen","value":false}],take,hero,"option")
