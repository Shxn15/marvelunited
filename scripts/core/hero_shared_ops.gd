extends RefCounted
## Effect ops several heroes share (energy projection, area and split attacks, drawing
## to a hand size, defeating all thugs). Registered by HeroEffects.register_into; the
## helpers they use (_attack, _hit, ...) stay in HeroEffects.


static func register_into(library: EffectLibrary) -> void:
	library.register("energy_projection", _energy)
	library.register("local_attack", _local_attack)
	library.register("defeat_all_thugs", _defeat_all_thugs)
	library.register("anywhere_attack", _anywhere_attack)
	library.register("draw_to_hand_size", _draw_to_hand_size)
	library.register("split_nearby_attack", _split_nearby_attack)
	library.register("treat_as_wild", _treat_as_wild, true)


## Genius Intelligence: this turn the symbols of one kind ("all" = every kind) count as wild.
static func _treat_as_wild(game: GameController, p: Dictionary, _ctx: Dictionary) -> void:
	var kind := str(p.get("symbol", "all"))
	var turned := 0
	for symbol in Sym.ACTIONS:
		if kind == "all" or kind == symbol:
			turned += int(game.turn.pool.get(symbol, 0))
			game.turn.pool[Sym.WILD] = int(game.turn.pool.get(Sym.WILD, 0)) + int(game.turn.pool.get(symbol, 0))
			game.turn.pool[symbol] = 0
	game.turn["treat_as_wild"] = kind
	game.log_msg("  %s · %d Symbol(e) gelten als Joker." % [str(p.get("title", "Genius Intelligence")), turned])


static func _energy(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var options := HeroEffects._destinations(game,h)
	options.append({"label":"Hier bleiben","value":h.location})
	var move := func(i: int):
		game.move_hero(h,i)
		HeroEffects._attack(game,h,i,1)
	game.ask(str(p.get("title", "Energy Projection")) + " · Ziel wählen",options,move,h,"location")


static func _local_attack(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	HeroEffects._attack(game, hero, hero.location, int(p.get("amount", 1)), bool(p.get("single", false)))


static func _defeat_all_thugs(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var steps := []
	for i in game.locations[hero.location].count(Sym.THUG):
		steps.append(game.defeat_thug.bind(hero.location))
	game._add_steps(steps)


static func _anywhere_attack(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var amount := int(p.get("amount", 1))
	var options := []
	for loc in game.locations:
		if not HeroEffects._targets(game, loc.index, amount).is_empty():
			options.append({"label":loc.name,"value":loc.index})
	var hit := func(i: int):
		HeroEffects._attack(game, hero, i, amount)
	if options.is_empty() and HeroEffects.can_redirect_attack(game, hero):
		hit.call(hero.location)
	else:
		game.ask(str(p.get("title","Toony Weapon")) + " · Zielort wählen", options, hit, hero, "location")


static func _draw_to_hand_size(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var limit := mini(maxi(0, int(p.get("limit", 3)) - hero.hand.size()), hero.deck.size())
	if limit == 0:
		return
	var options := []
	for n in range(limit + 1):
		options.append({"label":"%d Karte(n) ziehen" % n,"value":n})
	var draw := func(n: int):
		var drawn := hero.draw_cards(n)
		game.log_msg("  %s zieht %d Karte(n)." % [hero.name, drawn])
	game.ask("%s · Karten ziehen?" % p.get("title","Regeneration"), options, draw, hero, "option")


## Iron Fist: each attack can choose a fresh target in the allowed area.
static func _split_nearby_attack(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var indices: Array = [hero.location] + game.neighbors(hero.location)
	_split_attack_step(game, hero, indices, int(p.get("amount", 2)))


static func _split_attack_step(game: GameController, hero: HeroState, indices: Array, amount: int) -> void:
	if amount <= 0 or game.game_over:
		return
	var options := []
	for i in indices:
		for target in HeroEffects._targets(game, i, amount):
			options.append({"label":game.locations[i].name + " · " + str(target.label),"value":{"location":i,"kind":target.value}})
	if game.gauntlet.can_spend_special(game, hero, Sym.ATTACK):
		options.append({"label":"Power-up laden · Spezialangriff","value":{"location":hero.location,"kind":"power_up"}})
	if game.six:
		for opt in game.six.special_options(game, hero, Sym.ATTACK):
			options.append({"label":opt.label,"value":{"location":hero.location,"kind":opt.value}})
	if options.is_empty():
		return
	var hit := func(choice: Dictionary):
		var i := int(choice.location)
		var kind := str(choice.kind)
		var spent := 1
		if kind.begins_with("weak/"):
			game.six.contribute(game, kind.get_slice("/", 1), Sym.ATTACK)
		elif kind == "power_up":
			game.gauntlet.contribute(game, Sym.ATTACK)
		else:
			if kind == "thug":
				spent = game._person_cost(game.locations[i], Sym.THUG)
			HeroEffects._hit(game, i, kind, spent)
		if amount > spent:
			game._add_steps([_split_attack_step.bind(game, hero, indices, amount - spent)])
	game.ask("Spezialangriff · Angriffsziel", options, hit, hero, "option")
