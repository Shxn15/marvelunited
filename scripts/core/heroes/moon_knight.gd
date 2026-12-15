extends RefCounted
## Moon Knight: special abilities (effect ops in data/heroes/moon_knight.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("khonshu_power", _khonshu_power)
	library.register("moon_knight_suit", _moon_knight_suit)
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
	hero.moon_knight_suit = true


static func _reshuffle_hand(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	hero.deck.cards.append_array(hero.hand)
	hero.hand.clear()
	hero.deck.shuffle(game.rng)
	hero.draw_cards(3)
