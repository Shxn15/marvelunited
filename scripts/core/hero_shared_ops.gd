extends RefCounted
## Effect ops several heroes share (energy projection, area and split attacks, drawing
## to a hand size, defeating all thugs). Registered by HeroEffects.register_into; the
## helpers they use (_attack, _hit, ...) stay in HeroEffects.


static func register_into(library: EffectLibrary) -> void:
	library.register("extended_reach", ongoing, true)
	library.register("teamwork", _teamwork)
	library.register("bond", _bond)
	library.register_blocker("bond", _bond_blocked)
	library.register("plan_resistance", _resist, true)
	library.register("unpredictable", _random_next)
	library.register("energy_projection", _energy)
	library.register("local_attack", _local_attack)
	library.register("defeat_all_thugs", _defeat_all_thugs)
	library.register("anywhere_attack", _anywhere_attack)
	library.register("draw_to_hand_size", _draw_to_hand_size)
	library.register("split_nearby_attack", _split_nearby_attack)
	library.register("treat_as_wild", _treat_as_wild, true)
	library.register("cryokinesis", _cryokinesis)
	library.register("swap_previous_story", _swap_previous_story)


static func ongoing(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	g.log_msg("  %s · Der Effekt gilt, solange die Karte offen ausliegt." % ctx.hero.name)


## Bond: the partner the card names draws up to `limit` cards, if they stand together.
static func _bond(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var partner := _partner(g, p, ctx.hero)
	if partner != null:
		_draw_to_hand_size(g, {"limit":p.limit, "title":"Bond"}, {"hero":partner})


static func _partner(g: GameController, p: Dictionary, hero: HeroState) -> HeroState:
	for other: HeroState in g.heroes_at(hero.location):
		if other.id == p.partner and not other.ko and not other.eliminated:
			return other
	return null


static func _bond_blocked(g: GameController, p: Dictionary, hero: HeroState) -> String:
	var partner := _partner(g, p, hero)
	if partner == null:
		return "%s ist nicht an deinem Ort." % g.db.heroes[p.partner].name
	if partner.deck.is_empty() or partner.hand.size() >= int(p.limit):
		return "%s kann keine Karte ziehen." % partner.name
	return ""


static func _teamwork(g: GameController, p: Dictionary, _ctx: Dictionary) -> void:
	var key := str(p.get("card", "fantastic_four"))
	if not g.team_cards.has(key):
		return
	var supply: Array = g.team_cards[key]
	var bonus := {}
	for s: String in supply:
		bonus[s] = int(bonus.get(s, 0)) + 1
	if not bonus.is_empty():
		HeroEffects._bonus_actions(g, {"tokens":bonus}, {})
	supply.append(p.token)
	g.log_msg("  Teamwork · %s auf die Fantastic-Four-Karte gelegt." % Sym.label(p.token))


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
	game.ask(str(p.get("title", "Energy Projection")) + " · Ziel wählen",options,move,h,"location",{"effect":"Hierher bewegen, 1 Angriff"})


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
		game.ask(str(p.get("title","Toony Weapon")) + " · Zielort wählen", options, hit, hero, "location", ChoiceSpots.attacks(amount))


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
	game.ask("Spezialangriff · Angriffsziel", options, hit, hero, "option", ChoiceSpots.special_attack(amount))


## Cryokinesis, Stunning Waves, Psionic Blast: the villain or a henchman at the hero's
## location skips its BAM! in the next villain turn (GameState.stunned).
static func _cryokinesis(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var title := str(p.get("title", "Cryokinesis"))
	var options := []
	if game.villain.in_play and not game.has_threat_rule("no_villain_tokens") and game.villain.location == hero.location and game.villain not in game.stunned:
		options.append({"label":game.villain.name, "value":game.villain})
	var loc: LocationState = game.locations[hero.location]
	for t: ThreatCard in game.henchmen_at(loc):
		if t not in game.stunned:
			options.append({"label":t.name, "value":t})
	var stun := func(target: Object) -> void:
		game.stunned.append(target)
		game.log_msg("  %s · %s ist betäubt." % [title, target.name])
	game.ask(title + " · Wen betäubst du?", options, stun, hero, "option", ChoiceSpots.harm("Kein BAM! im nächsten Schurkenzug"))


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
			options.append({"label":"#%d · %s · %s" % [i + 1, entry.hero.name, entry.card.name], "value":i, "card":entry.card, "details":entry.card.describe()})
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


static func _resist(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	if ctx.hero not in g.next_resistance:
		g.next_resistance.append(ctx.hero)


static func _random_next(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	ctx.hero.tokens[Sym.WILD] += 1
	ctx.hero.random_next = true
	g.log_msg("  %s erhält 1 Joker. Nächste Karte zufällig." % ctx.hero.name)
