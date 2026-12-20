extends RefCounted
## Howard the Duck: special abilities (effect ops in data/heroes/howard_the_duck.json).
## Shared helpers live in HeroEffects; registered by HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("neutron_disintegrator", _neutron_disintegrator)
	library.register("nice_duck", _nice_duck)


static func _neutron_disintegrator(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var loc: LocationState = game.locations[hero.location]
	var choose := func(kind: String):
		game.turn["no_attack_actions"] = true
		if kind.begins_with("six/"):
			var id := kind.get_slice("/", 1)
			game.six.hit(game, id, game.six.members[id].health - 1)
		elif kind.begins_with("rider/"):
			var id := kind.get_slice("/",1)
			game.riders.hit(game,id,hero.location,game.riders.cards[id].remaining_health()-1)
		elif kind == "villain":
			var damage: int = game.villain.health - 1
			game.damage_villain(damage)
			# Armor may prevent a point; the printed effect continues to one health.
			if game.villain.health > 1 and game.can_damage_villain():
				game.damage_villain(game.villain.health - 1)
		else:
			HeroEffects._hit(game,hero.location,kind,loc.threat.remaining_health()-1)
	game.ask("Neutron Disintegrator · Gegner wählen", HeroEffects._neutron_targets(game,hero), choose, hero, "option")


static func _nice_duck(game: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	var loc: LocationState = game.locations[hero.location]
	var steps := []
	if game._person_cost(loc,Sym.THUG) <= 2:
		for i in loc.count(Sym.THUG):
			steps.append(HeroEffects._hit.bind(game,hero.location,"thug",2))
	if game.can_hit_henchman(loc):
		steps.append(HeroEffects._hit.bind(game,hero.location,"henchman",2))
	if game.riders:
		for rider: ThreatCard in game.riders.at(hero.location):
			steps.append(game.riders.hit.bind(game,rider.id,hero.location,2))
	if game.six:
		for m in game.six.at(hero.location, true):
			steps.append(game.six.hit.bind(game, m.id, 2))
	if game.villain.location == hero.location and game.can_damage_villain():
		steps.append(HeroEffects._hit.bind(game,hero.location,"villain",2))
	game._add_steps(steps)
