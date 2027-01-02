extends RefCounted
## Loki as a hero: special abilities (effect ops in data/heroes/loki_hero.json). His card Scepter is a
## shared op, the equipment lives in Equipment. VillainRules.move asks GameState.misleader.


static func register_into(library: EffectLibrary) -> void:
	library.register("misleading", _mislead, true)
	library.register("shapeshifting", _shapeshift, true)
	library.register_guard("shapeshifting", "dodge", 22, _dodge)
	library.register_hook("villain_turn_end", func(g: GameController) -> void: g.misleader = null)


static func _mislead(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	g.misleader = ctx.hero
	g.log_msg("  Misleading · %s bestimmt die nächste Bewegung des Schurken." % ctx.hero.name)


static func _shapeshift(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	ctx.hero.guards["shapeshifting"] = true
	g.log_msg("  Shapeshifting · %s darf Schaden bis zum nächsten Zug umleiten." % ctx.hero.name)


## All of the damage goes to one other hero or to one henchman, wherever they are.
static func _dodge(g: GameController, h: HeroState, amount: int) -> bool:
	if not h.has_guard("shapeshifting"):
		return false
	var options := []
	for other: HeroState in g.heroes:
		if other != h and not other.ko and not other.eliminated and not g.protected_from_plan(other):
			options.append({"label":other.name, "value":other, "hero_id":other.id, "location":other.location, "target":ChoiceSpots.hero(other)})
	for loc: LocationState in g.locations:
		for o: Dictionary in HeroEffects._targets(g, loc.index, 1):
			if o.value == "henchman" or str(o.value).begins_with("rider/"):
				options.append({"label":"%s · %s" % [loc.name, o.label], "value":{"location":loc.index, "kind":o.value}})
	if options.is_empty():
		return false
	options.append({"label":"Selbst erleiden", "value":null})
	var choose := func(target: Variant) -> void:
		if target == null:
			HeroDamage.reduced(g, h, amount, "shapeshifting")
		elif target is HeroState:
			g.log_msg("  Shapeshifting · Der Schaden trifft %s." % target.name)
			HeroDamage._apply_hero_damage(g, target, amount)
		else:
			g.log_msg("  Shapeshifting · Der Schaden trifft einen Schergen.")
			HeroEffects._hit(g, target.location, target.kind, amount)
	g.ask("Shapeshifting · Wer erleidet %d Schaden?" % amount, options, choose, h, "option", ChoiceSpots.harm("%d Schaden" % amount))
	return true
