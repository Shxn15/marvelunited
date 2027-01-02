extends RefCounted
## Dagger: special abilities (effect ops in data/heroes/dagger.json). Bond is a shared op.


static func register_into(library: EffectLibrary) -> void:
	library.register("lightforce_daggers", _daggers)
	library.register("lightforce_generation", HeroEffects.SharedOps.ongoing, true)
	library.register("lightforce_purge", _purge)
	library.register_blocker("lightforce_daggers", func(g: GameController, _p: Dictionary, h: HeroState) -> String:
		return "" if HeroEffects.can_redirect_attack(g, h) or not HeroEffects._targets(g, h.location, 1).is_empty() else "Kein angreifbares Ziel an deinem Ort.")
	library.register_blocker("lightforce_purge", _purge_blocked)
	library.register_hook("before_draw", _generation)


static func _daggers(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	HeroEffects.SharedOps.throw_at(g, ctx.hero, int(p.targets), [], "Lightforce Daggers")


## Before the draw step of her turn, while the card lies face up.
static func _generation(g: GameController, h: HeroState) -> Array:
	var card := g.ongoing(h, "lightforce_generation")
	if h.ko or card.is_empty() or h.hand.size() < int(card.hand):
		return []
	return [_heroic.bind(g, h)]


static func _heroic(g: GameController, h: HeroState) -> void:
	if HeroEffects._heroic_targets(g, h, g.locations[h.location], 1).is_empty():
		return
	g.log_msg("  Lightforce Generation · 1 kostenlose Heldentat.")
	HeroEffects._heroic_at(g, h, h.location, 1, true)


static func _purge_blocked(g: GameController, _p: Dictionary, h: HeroState) -> String:
	var loc: LocationState = g.locations[h.location]
	if loc.count(Sym.THUG) == 0:
		return "An deinem Ort ist kein Handlanger."
	return "Zivilisten werden hier sofort wieder zu Handlangern." if loc.has_passive("corrupt") else ""


## The thugs become civilians first and are then rescued like any others.
static func _purge(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var loc: LocationState = g.locations[ctx.hero.location]
	var options := []
	for n in range(mini(int(p.amount), loc.count(Sym.THUG)), 0, -1):
		options.append({"label":"%d Handlanger" % n, "value":n, "picture":Sym.THUG})
	var turn := func(count: int) -> void:
		var steps := []
		for n in count:
			loc.tokens[loc.find_token(Sym.THUG)] = Sym.CIVILIAN
			steps.append(_rescue.bind(g, loc))
		g.log_msg("  Lightforce Purge · %d Handlanger in %s werden zu Zivilisten." % [count, loc.name])
		g.cue({"kind":"notice", "title":"Lightforce Purge", "location":loc.index, "message":"%d Handlanger werden zu Zivilisten." % count})
		g._add_steps(steps)
	g.ask("Lightforce Purge · Wie viele Handlanger?", options, turn, ctx.hero, "option", ChoiceSpots.help())


static func _rescue(g: GameController, loc: LocationState) -> void:
	g.rescue_civilian(loc.index)
