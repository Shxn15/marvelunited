extends VillainBehaviour


func setup(g: GameController, _threats: Array, _start: int) -> void:
	g.villain.plot_max = int(g.db.villains[g.villain.id].loot_limit[str(g.heroes.size())])
	for loc in g.locations:
		g.crisis_tokens[loc] = 3


func _steal(g: GameController, loc: LocationState) -> void:
	if g.crisis_tokens.has(loc):
		g.remove_crisis(loc)
		g.log_msg("  Vulture stiehlt 1 Beute in " + loc.name + ".")
		g.advance_plot(1)


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var loc: LocationState = g.locations[ctx.location]
	match key:
		"steal":
			_steal(g, loc)
		"swoop":
			var options := [{"label":"Beute und Bewegung zulassen","value":null}]
			for h in g.VillainRules.present(g, loc.index):
				options.append({"label":h.name + " nimmt 2 Schaden","value":h})
			var choose := func(h: Variant):
				if h != null:
					g.damage_hero(h, 2)
					return
				g._add_steps([_steal.bind(g, loc)])
				var opposite := (loc.index + g.locations.size()/2) % g.locations.size()
				for hero in g.heroes:
					if hero.location != opposite:
						g._add_steps([g.move_hero.bind(hero, opposite)])
			g.ask("Vulture · BAM! verhindern?", options, choose)
		"heist":
			var plans := 0
			for e in g.storyline:
				if e.type == "villain" and not e.get("facedown", false) and e.card.special_effects.any(func(op): return op.get("rule") == "heist"):
					plans += 1
			if plans > 1:
				for tile in g.locations:
					if g.heroes_at(tile.index).is_empty():
						g._add_steps([_steal.bind(g, tile)])
