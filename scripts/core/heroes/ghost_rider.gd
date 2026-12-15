extends RefCounted
## Ghost Rider: special abilities (effect ops in data/heroes/ghost_rider.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("attack_each_thug", _attack_each_thug)
	library.register("supernatural_awareness", _supernatural_awareness)


static func _attack_each_thug(game: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var loc: LocationState = game.locations[hero.location]
	var amount := int(p.get("amount", 2))
	if game._person_cost(loc, Sym.THUG) > amount:
		return
	var steps := []
	for i in loc.count(Sym.THUG):
		steps.append(game.defeat_thug.bind(loc.index))
	game._add_steps(steps)


static func _supernatural_awareness(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	game._add_steps([
		HeroEffects._attack.bind(game, hero, hero.location, 1),
		HeroEffects._heroic_at.bind(game, hero, hero.location, 1),
		_draw_one.bind(game, hero)
	])


static func _draw_one(game: GameController, hero: HeroState) -> void:
	var drawn := hero.draw_cards(1)
	game.log_msg("  %s zieht %d Karte(n)." % [hero.name, drawn])
