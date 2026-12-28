extends RefCounted
## Spider-Man Noir: special abilities (effect ops in data/heroes/spider_man_noir.json). The target
## tokens lie on villains (GameState.target_tokens). Black Suit is a shared op.

const SUPPLY := 3
const FIRST := "If There Is Too Much Power…"
const SECOND := "…It’s the Responsibility of the People"


static func register_into(library: EffectLibrary) -> void:
	library.register("attach_target", _attach)
	library.register_blocker("attach_target", _no_attach)
	library.register("strike_target", _strike)
	library.register_blocker("strike_target", func(g: GameController, _p: Dictionary, h: HeroState) -> String:
		return "Kein angreifbarer Schurke mit Zielmarker in der Nähe." if _marked(g, h).is_empty() else "")


## Every villain here and next door as an option; `open`: only those who can be hurt now.
static func _villains(g: GameController, h: HeroState, open: bool) -> Array:
	var options := []
	for i: int in [h.location] + g.neighbors(h.location):
		if g.six:
			for m: SixEncounter.Member in g.six.at(i, open):
				options.append({"label":m.name, "value":{"who":m, "kind":"six/" + m.id, "location":i}, "location":i, "target":"six/" + m.id})
			continue
		if g.villain.in_play and g.villain.location == i and (not open or g.can_damage_villain()):
			options.append({"label":g.villain.name, "value":{"who":g.villain, "kind":"villain", "location":i}, "location":i, "target":ChoiceSpots.VILLAIN})
		for c: VillainCompanion in g.companions_at(i):
			if not open or g.can_damage_companion(c):
				options.append({"label":c.name, "value":{"who":c, "kind":"companion/" + c.id, "location":i}, "location":i, "target":"companion/" + c.id})
	return options


static func _marked(g: GameController, h: HeroState) -> Array:
	return _villains(g, h, true).filter(func(o: Dictionary) -> bool: return g.target_tokens.has(o.value.who))


static func _no_attach(g: GameController, _p: Dictionary, h: HeroState) -> String:
	if g.has_threat_rule("no_villain_tokens"):
		return "%s: Der Schurke kann keine Marker erhalten." % Passives.card_name(g, "no_villain_tokens")
	if g.target_tokens.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0) >= SUPPLY:
		return "Alle 3 Zielmarker liegen schon aus."
	return "Kein Schurke in der Nähe." if _villains(g, h, false).is_empty() else ""


static func _attach(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var mark := func(target: Dictionary) -> void:
		g.target_tokens[target.who] = int(g.target_tokens.get(target.who, 0)) + 1
		g.log_msg("  %s · Zielmarker auf %s." % [FIRST, target.who.name])
	g.ask(FIRST + " · Wer wird zum Ziel?", _villains(g, ctx.hero, false), mark, ctx.hero, "option", ChoiceSpots.harm("Zielmarker"))


static func _strike(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var hit := func(target: Dictionary) -> void:
		g._add_steps([HeroEffects._hit.bind(g, target.location, target.kind, int(p.amount)), _unmark.bind(g, target.who)])
	g.ask(SECOND + " · Wen greifst du an?", _marked(g, ctx.hero), hit, ctx.hero, "option", ChoiceSpots.attacks(int(p.amount)))


static func _unmark(g: GameController, who: Object) -> void:
	g.target_tokens[who] = int(g.target_tokens.get(who, 0)) - 1
	if g.target_tokens[who] <= 0:
		g.target_tokens.erase(who)
