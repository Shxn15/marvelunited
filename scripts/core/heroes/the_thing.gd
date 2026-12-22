extends RefCounted

const USED := "rock_absorbed"


static func register_into(library: EffectLibrary) -> void:
	library.register("rock_like_skin", HeroEffects.SharedOps.ongoing, true)
	library.register("clobbering_time", _clobber)
	library.register_guard("rock_like_skin", "dodge", 12, _skin)
	library.register_hook("villain_turn_end", _reset)


static func _skin(g: GameController, h: HeroState, amount: int) -> bool:
	if not g.villain.resolving or h.has_guard(USED) or g.ongoing(h, "rock_like_skin").is_empty():
		return false
	var choose := func(ignore: bool) -> void:
		if ignore:
			h.guards[USED] = true
			g.log_msg("  Rock-Like Skin · %s ignoriert 1 Schaden." % h.name)
		HeroDamage._deal_hero_damage(g, h, amount - int(ignore))
	g.ask("Rock-Like Skin · 1 Schaden ignorieren?", [{"label":"Ja", "value":true}, {"label":"Nein", "value":false}], choose, h)
	return true


static func _reset(g: GameController) -> void:
	for h: HeroState in g.heroes:
		h.guards.erase(USED)


static func _clobber(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	_swing(g, ctx.hero, "")


static func _swing(g: GameController, h: HeroState, previous: String) -> void:
	var options := HeroEffects._targets(g, h.location, 2).filter(func(o: Dictionary) -> bool:
		return o.value == "thug" or o.value != previous)
	var hit := func(kind: String) -> void:
		HeroEffects._hit(g, h.location, kind, 2)
		if previous.is_empty():
			g._add_steps([_swing.bind(g, h, kind)])
	g.ask("It's Clobberin’ Time! · Ziel für 2 Angriffe", options, hit, h)
