extends RefCounted


static func register_into(library: EffectLibrary) -> void:
	library.register("fourth_wall", _wall)
	library.register("fight_pain", _pain)
	library.register_guard("fight_pain", "dodge", 80, _can_prevent, _offer)


static func _wall(g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	g.chaos.choose_two(g, ctx.hero)


static func _pain(_g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	ctx.hero.tokens[Sym.ATTACK] += 1
	ctx.hero.guards["fight_pain"] = true


static func _can_prevent(g: GameController, h: HeroState, n: int) -> bool:
	if not h.has_guard("fight_pain"):
		return false
	g._add_steps([g._guard_step.bind(h, n, "fight_pain")])
	return true


static func _offer(g: GameController, h: HeroState, n: int) -> void:
	if h.ko:
		return
	if not h.has_guard("fight_pain"):
		HeroDamage._deal_hero_damage(g, h, n)
		return
	var use := func(prevent: bool) -> void:
		if prevent:
			h.guards.erase("fight_pain")
			g.log_msg("  %s ignoriert 1 Schaden." % h.name)
		HeroDamage._deal_hero_damage(g, h, n - int(prevent))
	g.ask("Fight Through the Pain · 1 Schaden ignorieren?", [
		{"value":true, "label":"Schaden abwehren"}, {"value":false, "label":"Für später aufheben"}], use, h)
