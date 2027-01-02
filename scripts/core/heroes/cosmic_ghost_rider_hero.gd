extends RefCounted
## Cosmic Ghost Rider as a hero: special abilities (effect ops in
## data/heroes/cosmic_ghost_rider_hero.json). Cosmic Hellfire and Cosmic Penance Stare are shared ops.

const KIND := "remote_possession"


static func register_into(library: EffectLibrary) -> void:
	library.register("villain_punishment", _punish)
	library.register_blocker("villain_punishment", func(g: GameController, _p: Dictionary, h: HeroState) -> String:
		return "Hier und nebenan ist kein Handlanger." if _thugs(g, h).is_empty() else "")
	library.register("remote_possession", _possess, true)
	library.register_action(KIND, _offers, _leave, "Anderer Ortseffekt")


static func _thugs(g: GameController, h: HeroState) -> Array:
	return ([h.location] + g.neighbors(h.location)).filter(func(i: int) -> bool: return g.locations[i].count(Sym.THUG) > 0)


static func _punish(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	g._add_steps(_thugs(g, ctx.hero).map(func(i: int) -> Callable: return g.defeat_thug.bind(i)))


static func _possess(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	g.turn["borrows_effect"] = true
	g.log_msg("  Remote Possession · Am Zugende kann ein anderer Ortseffekt genutzt werden.")


static func _places(g: GameController) -> Array:
	var h := g.active_hero()
	return g.locations.filter(func(l: LocationState) -> bool: return l.index != h.location and HeroActions.usable_there(g, l, h)).map(
		func(l: LocationState) -> Dictionary: return {"label":"%s · %s" % [l.name, l.end_of_turn_text], "value":l.index, "location":l.index, "details":l.end_of_turn_text})


static func _offers(g: GameController) -> Array:
	if not g.turn.get("borrows_effect", false) or _places(g).is_empty():
		return []
	return [{"kind":KIND, "label":"Zugende · Ortseffekt eines anderen Orts nutzen"}]


## Ends the turn with the effect of the chosen location instead of the own one.
static func _leave(g: GameController, _action: Dictionary) -> void:
	if _offers(g).is_empty():
		return
	var options := _places(g) + [{"label":"Doch nicht", "value":-1}]
	var leave := func(i: int) -> void:
		if i >= 0:
			g.turn["borrowed"] = i
			HeroActions._do_action(g, {"kind":"end_turn", "use_location":true})
	g.ask("Remote Possession · Welchen Ortseffekt nutzt du? Dein Zug endet damit.", options, leave, g.active_hero(), "location", ChoiceSpots.help("Ortseffekt nutzen"))
