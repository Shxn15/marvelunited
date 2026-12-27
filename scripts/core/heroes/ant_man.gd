extends RefCounted
## Ant-Man: special abilities (effect ops in data/heroes/ant_man.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("grow_attack", _grow)
	library.register("quantum_leap", _quantum)


static func _grow(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var options := []
	for i in game.neighbors(h.location):
		if i == game.villain.behaviour.blocked_location(game):
			continue
		options.append({"label":game.locations[i].name,"value":i})
	if game.gauntlet.can_spend_special(game, h, Sym.MOVE):
		options.append({"label":"Bewegung fürs Power-up ausgeben", "value":-1})
	var move := func(i: int):
		if i == -1:
			game.gauntlet.contribute(game, Sym.MOVE)
		else:
			game.move_hero(h,i)
		game._add_steps([HeroEffects._attack.bind(game,h,h.location,3,true)])
	game.ask("Grow · Bewege dich und greife an",options,move,h,"location",{"effect":"Hierher bewegen, 3 Angriffe"})


static func _quantum(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var last: int = game.storyline.size()-1
	var options := []
	for i in last:
		var entry: Dictionary = game.storyline[i]
		if entry.get("hero") == h and not entry.get("facedown", false):
			options.append({"label":"#%d · %s" % [i+1,entry.card.name],"value":i,"card":entry.card})
	var swap := func(i: int):
		var replacement: HeroCard = game.storyline[i].card
		var previous: Dictionary = game.storyline[i]
		game.storyline[i] = game.storyline[last]
		game.storyline[last] = previous
		game.turn.entry = previous
		game.turn.card = replacement
		var pool := {Sym.MOVE:0,Sym.ATTACK:0,Sym.HEROIC:0,Sym.WILD:0}
		for sym in game.story_symbols(previous):
			pool[sym] += 1
		var prev: Dictionary = game.previous_hero_entry(last)
		if not game.turn.get("no_sharing", false) and not prev.is_empty():
			for sym in game.story_symbols(prev):
				pool[sym] += 1
		for sym in game.turn.pool_spent:
			pool[sym] = maxi(0,pool[sym]-int(game.turn.pool_spent[sym]))
		if game.gauntlet.finale:
			for power in game.gauntlet.powers:
				if game.gauntlet.triggered.has(int(power.id)):
					pool[power.gain] += 1
			if game.gauntlet.ignore_move and pool[Sym.MOVE] > 0:
				pool[Sym.MOVE] -= 1
				game.turn["space_applied"] = true
		game.turn.pool = pool
		game.turn.special_used = not replacement.has_special()
	game.ask("Quantum Leap · Eigene Storyline-Karte wählen",options,swap,h,"storyline")
