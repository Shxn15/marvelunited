extends RefCounted


static func register_into(library: EffectLibrary) -> void:
	library.register("invisibility", HeroEffects.SharedOps.ongoing, true)
	library.register_hook("plan_revealed", _reveal)


static func _reveal(g: GameController) -> void:
	for h: HeroState in g.heroes:
		if not h.ko and not h.invulnerable and not g.ongoing(h, "invisibility").is_empty():
			g._add_steps([_offer.bind(g, h)])


static func _offer(g: GameController, h: HeroState) -> void:
	var choose := func(hide: bool) -> void:
		if hide:
			h.invulnerable = true
			g.challenges.concealed[h] = true
			g.log_msg("  Invisibility · %s nimmt keinen Schaden und spielt die nächste Karte verdeckt." % h.name)
	g.ask("Invisibility · %s vor Schaden schützen?" % h.name, [
		{"label":"Schützen und nächste Karte verdeckt spielen", "value":true},
		{"label":"Kein Schutz", "value":false}], choose, h)
