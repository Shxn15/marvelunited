extends RefCounted
## Cyclops: special abilities (effect ops in data/heroes/cyclops.json).
## Leadership uses the shared give_other_wild op (captain_america.gd).


static func register_into(library: EffectLibrary) -> void:
	library.register("adjacent_attacks", _adjacent_attacks)


## Optic Blasts: one attack in each adjacent location.
static func _adjacent_attacks(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var steps := []
	for i in game.neighbors(hero.location):
		if not HeroEffects._targets(game, i, 1).is_empty() or HeroEffects.can_redirect_attack(game, hero):
			steps.append(HeroEffects._attack.bind(game, hero, i, 1))
	game._add_steps(steps)
