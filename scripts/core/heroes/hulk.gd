extends RefCounted
## Hulk: special abilities (effect ops in data/heroes/hulk.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("hulk_smash", _hulk_smash)


static func _hulk_smash(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var i := hero.location
	var loc: LocationState = game.locations[i]
	for n in loc.count(Sym.CIVILIAN):
		loc.remove_token(Sym.CIVILIAN)
	var steps := []
	for n in loc.count(Sym.THUG):
		steps.append(HeroEffects._hit.bind(game,i,"thug",1))
	if game.can_hit_henchman(loc):
		steps.append(HeroEffects._hit.bind(game,i,"henchman",1))
	for other in game.heroes:
		if other != hero and not other.ko and other.location == i:
			steps.append(game.damage_hero.bind(other,1))
	if game.six:
		for m in game.six.at(i, true):
			steps.append(game.six.hit.bind(game, m.id, 1))
	if game.villain.location == i and game.can_damage_villain():
		steps.append(HeroEffects._hit.bind(game,i,"villain",1))
	game._add_steps(steps)
