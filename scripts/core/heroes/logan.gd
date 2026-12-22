extends RefCounted
## The protection belongs to the owner of the face-up card. Sentinel activations,
## K.O. reprisals on a hero turn and end-of-location effects are not villain turns.

const GUARD := "withstand_pain"


static func register_into(library: EffectLibrary) -> void:
	library.register(GUARD, _play, true)
	library.register_guard(GUARD, "dodge", 90, _guard, _offer)
	library.register_hook("villain_turn_end", _reset)


static func _play(g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	g.log_msg("  Withstanding the Pain schützt %s in jedem Schurkenzug." % ctx.hero.name)


static func _guard(g: GameController, h: HeroState, amount: int) -> bool:
	if not g.villain.resolving or h.has_guard(GUARD) or g.specials_blank(h):
		return false
	for entry: Dictionary in g.storyline:
		if entry.get("hero") == h and not entry.get("facedown", false) and entry.card.special_effects.any(
				func(e: Dictionary) -> bool: return e.op == GUARD):
			g._add_steps([g._guard_step.bind(h, amount, GUARD)])
			return true
	return false


static func _offer(g: GameController, h: HeroState, amount: int) -> void:
	var decide := func(use: bool) -> void:
		if use:
			h.guards[GUARD] = true
			g.log_msg("  Withstanding the Pain · %s ignoriert 1 Schaden." % h.name)
		HeroDamage._deal_hero_damage(g, h, amount - int(use))
	g.ask("Withstanding the Pain · %d Schaden für %s" % [amount, h.name],
		[{"label":"1 Schaden ignorieren","value":true},{"label":"Schutz aufheben","value":false}], decide, h)


static func _reset(g: GameController) -> void:
	for h: HeroState in g.heroes:
		h.guards.erase(GUARD)
