extends RefCounted
## Moon Knight: special abilities (effect ops in data/heroes/moon_knight.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("khonshu_power", _khonshu_power)
	library.register("moon_knight_suit", _moon_knight_suit, true)
	library.register_guard("moon_knight_suit", "dodge", 10, _dodge, _evade)
	library.register("reshuffle_hand", _reshuffle_hand)


static func _khonshu_power(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var count := 0
	for entry in game.storyline:
		if entry.get("hero") == hero and not entry.get("facedown", false) and entry.card.has_special():
			count += 1
	HeroEffects._bonus_actions(game,{"tokens":{Sym.WILD:count}},ctx)


static func _moon_knight_suit(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.guards["moon_knight_suit"] = true


static func _reshuffle_hand(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.deck.cards.append_array(hero.hand)
	hero.hand.clear()
	hero.deck.shuffle(game.rng)
	hero.draw_cards(3)


## Moon Knight's Suit: ignore the damage and move to any location instead.
static func _dodge(game: GameController, h: HeroState, amount: int) -> bool:
	if not h.has_guard("moon_knight_suit"):
		return false
	game._add_steps([game._guard_step.bind(h, amount, "moon_knight_suit")])
	return true


static func _evade(game: GameController, h: HeroState, _amount: int) -> void:
	if h.ko or h.eliminated or game.game_over:
		return
	var options := []
	for loc in game.locations:
		if loc.index != h.location:
			options.append({"label":loc.name,"value":loc.index})
	var choose := func(index: int):
		game.move_hero(h,index)
		game.log_msg("  Moon Knight’s Suit verhindert den Schaden.")
	game.ask("Moon Knight’s Suit · Ausweichort wählen", options, choose, h, "location")
