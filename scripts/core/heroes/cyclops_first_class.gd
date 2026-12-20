extends RefCounted
## Cyclops (X-Men First Class): special abilities (effect ops in
## data/heroes/cyclops_first_class.json).

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")


static func register_into(library: EffectLibrary) -> void:
	library.register("optic_blasts_all", _optic_blasts_all)


## Optic Blasts: 1 damage to everything else here (villains, henchmen, thugs and the
## other heroes), then all civilians here are discarded.
static func _optic_blasts_all(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var i := hero.location
	var loc: LocationState = game.locations[i]
	var steps := []
	for target: Dictionary in HeroEffects._targets(game, i, 1):
		if target.value == "thug":
			for n in loc.count(Sym.THUG):
				steps.append(HeroEffects._hit.bind(game, i, "thug", 1))
		else:
			steps.append(HeroEffects._hit.bind(game, i, str(target.value), 1))
	for other: HeroState in game.heroes_at(i):
		if other != hero and not other.ko:
			steps.append(game.damage_hero.bind(other, 1))
	steps.append(func() -> void: Kit.discard_civilians(game, game.locations[i], -1))
	game.log_msg("  Optic Blasts · 1 Schaden für alles andere in %s." % loc.name)
	game._add_steps(steps)
