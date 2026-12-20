extends VillainBehaviour
## Bob never comes under pressure. His henchmen use the mission printed on their cards.
const Kit := preload("res://scripts/core/expansion_villain_effects.gd")


func reward_override(_g: GameController, number: int) -> String:
	return ["", "Bob steht nie unter Druck.", "Erst nach allen drei Missionen ist Bob verwundbar."][number] if number < 3 else ""


func blocks_damage(g: GameController) -> bool:
	return g.missions_completed < 3


func on_mission(g: GameController) -> void:
	if g.missions_completed == 3:
		g.villain_damageable = true
		g.log_msg("  Alle Missionen erfüllt. Jetzt ist Bob verwundbar!")


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var loc: LocationState = g.locations[ctx.location]
	var here: Array = g.VillainRules.present(g, loc.index)
	match key:
		"bam":
			if here.is_empty():
				g.advance_plot(1)
			else:
				var previous := g.villain.plot_value
				g.villain.plot_value = maxi(0, previous - here.size())
				g.log_msg("  Bobs Altersvorsorge sinkt auf %d." % g.villain.plot_value)
				if previous != g.villain.plot_value:
					g.cue({"kind":"plot","from":previous,"to":g.villain.plot_value})
		"cash_c", "cash_t":
			var token := Sym.CIVILIAN if key == "cash_c" else Sym.THUG
			var before := loc.count(token)
			if token == Sym.CIVILIAN:
				Kit.discard_civilians(g, loc, -1)
			else:
				Kit.discard(g, loc, token, true)
			g._add_steps([_deposit.bind(g, loc, token, before)])
		"hit":
			if loc.has_active_threat() and loc.threat.henchman:
				HeroEffects._hit(g, loc.index, "henchman", 1)
			else:
				Kit.damage(g, here, 1)
		"adjacent", "save_near":
			var nearby := []
			for i in g.neighbors(loc.index):
				nearby.append_array(g.VillainRules.present(g, i))
			if key == "adjacent":
				Kit.damage(g, nearby, 1)
			else:
				g.advance_plot(nearby.size())
		"save_here":
			g.advance_plot(here.size())
		"empty":
			if here.is_empty():
				g.advance_plot(1)
		"here":
			Kit.damage(g, here, 1)
		"neighbor_hit", "thug_hit":
			for tile: LocationState in g.locations:
				if (key == "neighbor_hit" and g.is_adjacent(loc.index, tile.index)) or (key == "thug_hit" and tile.count(Sym.THUG) > 0):
					g._add_steps([Kit.choose.bind(g, g.VillainRules.present(g, tile.index), 1)])
		"flip":
			for i in range(g.storyline.size()-1, -1, -1):
				var entry: Dictionary = g.storyline[i]
				if entry.type == "hero" and not entry.get("facedown", false):
					entry.facedown = true
					entry.erase("covered")
					g.log_msg("  M.O.D.O.K. dreht die letzte offene Heldenkarte um.")
					break
		"block":
			for i in range(1, g.locations.size()+1):
				var tile: LocationState = g.locations[(loc.index+i) % g.locations.size()]
				if not g.crisis_tokens.has(tile):
					tile.end_blocked = true
					g.add_crisis(tile)
					break
		"shark":
			Kit.choose(g, here, 2)


func _deposit(g: GameController, loc: LocationState, token: String, before: int) -> void:
	g.advance_plot(before - loc.count(token))
