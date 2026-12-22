extends VillainBehaviour
## A destroyed location really leaves the ring. Pending placements keep the
## original LocationState as their destination even if its index changes.

func changes_ring() -> bool:
	return true


func on_location_crisis(g: GameController, loc: LocationState) -> void:
	if int(g.crisis_tokens.get(loc, 0)) >= 3:
		g._add_steps([_evacuate.bind(g, loc, 0)])


func _evacuate(g: GameController, loc: LocationState, first: int) -> void:
	if loc not in g.locations:
		return
	for i in range(first, g.heroes.size()):
		var h: HeroState = g.heroes[i]
		if h.location != loc.index:
			continue
		var choose := func(index: int):
			g.move_hero(h, index)
			g._add_steps([_evacuate.bind(g, loc, i + 1)])
		g.VillainRules.choose_place(g, g.neighbors(loc.index), h.name + " · Flucht aus " + loc.name, choose)
		return
	var removed := loc.index
	g.crisis_tokens.erase(loc)
	if loc.threat:
		g.crisis_tokens.erase(loc.threat)
	g.challenges.press.erase(loc)
	g.challenges.links.erase(loc)
	g.locations.erase(loc)
	for i in g.locations.size():
		g.locations[i].index = i
	for actor in g.heroes + [g.villain] + g.board_companions():
		if actor.location > removed:
			actor.location -= 1
		elif actor.location == removed:
			actor.location = removed % g.locations.size()
	g.log_msg("  %s wird zerstört. Die Nachbarorte sind jetzt verbunden." % loc.name)
	g.cue({"kind":"notice","title":"Ort zerstört","message":loc.name + " fällt weg. Die Nachbarorte sind jetzt verbunden."})
	g._add_steps([g.advance_plot.bind(1)])


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var loc: LocationState = g.locations[ctx.location]
	match key:
		"crisis_damage":
			for h in g.heroes:
				if g.crisis_tokens.has(g.locations[h.location]):
					g._add_steps([g.damage_hero.bind(h, 1)])
		"pull":
			for h in g.heroes:
				if h.location != g.villain.location:
					g._add_steps([_pull.bind(g, h)])
		"hench_heal":
			var t: ThreatCard = ctx.threat
			t.requirements[Sym.ATTACK] += 1
			g.log_msg("  Sandman hat jetzt %d Leben." % t.remaining_health())
		"fly":
			var distance := g.VillainRules.next_location(g, loc.index, func(l): return not l.has_active_threat())
			if distance > 0:
				var target: LocationState = g.locations[(loc.index + distance) % g.locations.size()]
				target.threat = loc.threat
				loc.threat = null
				g.log_msg("  Vulture fliegt nach " + target.name + ".")


func _pull(g: GameController, h: HeroState) -> void:
	var n := g.locations.size()
	var clockwise := posmod(g.villain.location - h.location, n)
	var adjacent := g.neighbors(h.location)
	if clockwise * 2 == n:
		g.VillainRules.choose_place(g, adjacent, "Tentacles Grasp · " + h.name, func(i: int): g.move_hero(h, i))
	elif clockwise > 0:
		g.move_hero(h, adjacent[1 if clockwise * 2 < n else 0])
