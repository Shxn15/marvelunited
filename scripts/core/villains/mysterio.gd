extends VillainBehaviour


func setup(g: GameController, _threats: Array, _start: int) -> void:
	for loc in g.locations:
		loc.hidden_threat = loc.threat
		loc.threat = null


func blocks_damage(g: GameController) -> bool:
	return not g.has_threat_rule("broken_illusion")


func effect(g: GameController, key: String, _ctx: Dictionary) -> void:
	if key == "swap":
		for loc in g.locations:
			for i in loc.tokens.size():
				loc.tokens[i] = Sym.THUG if loc.tokens[i] == Sym.CIVILIAN else Sym.CIVILIAN
	elif key == "shuffle":
		var pile := []
		for loc in g.locations:
			var t: ThreatCard = loc.hidden_threat if loc.hidden_threat else loc.threat
			if t and t.is_active():
				g.crisis_tokens.erase(t)
				for s in t.progress:
					t.progress[s] = 0
				pile.append(t)
			loc.threat = null
			loc.hidden_threat = null
		g._shuffle(pile)
		for i in pile.size():
			g.locations[(g.villain.location+i) % g.locations.size()].hidden_threat = pile[i]
		g.log_msg("  %d Bedrohungen liegen wieder verdeckt aus." % pile.size())
