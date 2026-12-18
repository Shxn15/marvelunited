extends RefCounted
## Drax: special abilities (effect ops in data/heroes/drax.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("revenge", _revenge)


## Drax: select the next location with an enemy, not the next attackable enemy.
static func _revenge(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	for offset in range(1, game.locations.size() + 1):
		var i: int = (hero.location + offset) % game.locations.size()
		var loc: LocationState = game.locations[i]
		if loc.count(Sym.THUG) > 0 or (loc.has_active_threat() and loc.threat.henchman) or game.villain_at(i):
			if i != hero.location:
				if i == game.villain.behaviour.blocked_location(game):
					return
				game.move_hero(hero, i)
			HeroEffects._attack(game, hero, i, 1)
			return
