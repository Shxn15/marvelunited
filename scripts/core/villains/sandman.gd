extends VillainBehaviour


func setup(g: GameController, _threats: Array, _start: int) -> void:
	g.villain.plot_value = g.villain.health


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.request_plan()
	return true


func blocks_damage(g: GameController) -> bool:
	if not g.has_threat_rule("sandstorm"):
		return false
	for entry in g.storyline:
		if entry.type == "villain" and not entry.get("facedown", false):
			if entry.card.special_effects.any(func(op): return op.get("rule") == "harder"):
				return true
	return false


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var loc: LocationState = g.locations[ctx.location]
	match key:
		"regenerate":
			g.villain.health += 2
			g.villain.plot_value = g.villain.health
			g.log_msg("  Sandman hat jetzt %d Leben." % g.villain.health)
			if g.villain.health >= g.villain.plot_max:
				g._lose("Sandman hat 20 Leben erreicht.")
		"faster":
			var heroes := g.VillainRules.present(g, loc.index)
			var options := []
			for h in heroes:
				options.append({"label":h.name,"value":h})
			g.ask("Faster · %d Schaden" % heroes.size(), options, func(h: HeroState): g.damage_hero(h, heroes.size()), null, "hero",
				ChoiceSpots.harm().merged({"question":"Wer erleidet %d Schaden?" % heroes.size()}))
		"stronger":
			if not loc.has_active_threat() or loc.threat.henchman:
				return
			var amount := 0
			for s in loc.threat.progress:
				amount += int(loc.threat.progress[s])
				loc.threat.progress[s] = 0
			for h in g.VillainRules.present(g, loc.index):
				g._add_steps([g.damage_hero.bind(h, amount)])
		"harder":
			if blocks_damage(g):
				g.log_msg("  Sandstorm schützt Sandman.")
