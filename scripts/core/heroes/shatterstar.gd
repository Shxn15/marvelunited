extends RefCounted
## Shatterstar (X-Force): special abilities (effect ops in data/heroes/shatterstar.json).


static func register_into(library: EffectLibrary) -> void:
	library.register("vibratory_shockwaves", _vibratory_shockwaves)


## Vibratory Shockwaves: a hand card under the deck buys attacks split over the hero's
## location and both neighbours.
static func _vibratory_shockwaves(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	if hero.hand.is_empty():
		game.log_msg("  Vibratory Shockwaves · keine Handkarte zum Ablegen.")
		return
	var indices: Array = [hero.location] + game.neighbors(hero.location)
	LocationEffects.Expansion._pay_cards(game, hero, 1, func() -> void:
		HeroEffects.SharedOps._split_attack_step(game, hero, indices, int(p.get("amount", 3))))
