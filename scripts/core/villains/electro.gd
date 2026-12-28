extends VillainBehaviour


func on_knock_out(g: GameController, h: HeroState) -> bool:
	g._add_steps([g.add_crisis.bind(g.locations[h.location])])
	return true


func crisis_target(g: GameController, loc: LocationState) -> LocationState:
	for offset in g.locations.size():
		var tile: LocationState = g.locations[(loc.index + offset) % g.locations.size()]
		if not g.crisis_tokens.has(tile):
			return tile
	return loc


func on_location_crisis(g: GameController, loc: LocationState) -> void:
	loc.end_blocked = true
	g.villain.plot_value = g.locations.filter(func(l): return g.crisis_tokens.has(l)).size()
	if g.villain.plot_value == g.locations.size():
		g._lose("Electro hat an allen Orten Krisen ausgelöst.")


func on_crisis_removed(g: GameController, _loc: LocationState) -> void:
	g.villain.plot_value = g.locations.filter(func(l): return g.crisis_tokens.has(l)).size()


func blocks_damage(g: GameController) -> bool:
	var played := {}
	for i in range(g.storyline.size()-1, -1, -1):
		var e: Dictionary = g.storyline[i]
		if e.type == "hero":
			played[e.hero if g.commander == null else i] = true
		elif not e.get("facedown", false) and e.card.special_effects.any(func(op): return op.get("rule") == "dematerialize"):
			return played.size() < g.team_count()
	return false


func bam_targets(g: GameController) -> Array:
	var center: int = (g.villain.location + g.locations.size() / 2) % g.locations.size()
	var targets: Array = []
	for i: int in [center] + g.neighbors(center):
		targets.append_array(g.VillainRules.present(g, i))
	return targets


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	match key:
		"arc":
			var center: int = (ctx.location + g.locations.size()/2) % g.locations.size()
			g.queue_effects([{"op":"damage_heroes","where":"here_and_adjacent"}], {"location":center})
		"extra_plan":
			g.request_plan()
		"recharge":
			g.villain.health += 3
			g.log_msg("  Electro hat jetzt %d Leben." % g.villain.health)
		"dematerialize":
			g.log_msg("  Electro ist geschützt, bis jeder Held eine Karte gespielt hat.")
