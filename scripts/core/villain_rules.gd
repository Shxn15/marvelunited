extends RefCounted
## Rules shared between setup, the master plan queue and the players' turns.
## Keep the last board index as an anchor while Hela or Kang is off the board.

static func setup(g: GameController, threats: Array, start: int) -> void:
	var v: VillainState = g.villain
	v.hero_start = start
	var cards := v.deck.cards
	if not v.first_card.is_empty():
		for card in cards:
			if card.id == v.first_card:
				cards.erase(card)
				cards.push_front(card)
				break
	match v.id:
		"kingpin":
			v.plans = [1, 2, 3, 4, 5, 6]
			g._shuffle(v.plans)
			for loc in g.locations:
				loc.plan_number = v.plans[loc.index]
				loc.convert_civilians()
		"green_goblin":
			v.threat_deck = threats.duplicate()
			for loc in g.locations:
				loc.threat = null
		"dormammu":
			# The shuffled order already samples Ritual cards without replacement.
			var rituals := cards.filter(func(c): return c.name == "Ritual")
			for i in 4 - g.heroes.size():
				cards.erase(rituals[i])
		"hela":
			v.in_play = false
		"modok":
			var here: LocationState = g.locations[start]
			if here.has_passive("face_down"):
				var dest: LocationState = g.locations[(start + 1) % g.locations.size()]
				var swap := here.threat
				here.threat = dest.threat
				dest.threat = swap
	if not v.setup_text.is_empty():
		g.log_msg("  " + v.setup_text)


static func present(g: GameController, index: int) -> Array:
	return g.heroes_at(index).filter(func(h): return not h.ko and not h.eliminated)


static func next_location(g: GameController, start: int, predicate: Callable, direction := 1) -> int:
	# Return distance, so a charge ending at its origin is a full lap.
	for distance in range(1, g.locations.size() + 1):
		var index := posmod(start + direction * distance, g.locations.size())
		if predicate.call(g.locations[index]):
			return distance
	return 0


static func most_civilians(g: GameController) -> int:
	var count := 0
	for loc in g.locations:
		count = maxi(count, loc.count(Sym.CIVILIAN))
	return count


static func choose_place(g: GameController, indices: Array, prompt: String, callback: Callable) -> void:
	var options := []
	for i in indices:
		if not options.any(func(o): return o.value == i):
			options.append({"value": i, "location": i, "label": g.locations[i].name})
	g.ask(prompt, options, callback, null, "location")


static func _most_cards(g: GameController, callback: Callable) -> void:
	var n := -1
	var targets := []
	for h in g.heroes:
		if h.ko or h.eliminated:
			continue
		if h.hand.size() > n:
			n = h.hand.size()
			targets.clear()
		if h.hand.size() == n:
			targets.append(h.location)
	if not targets.is_empty():
		choose_place(g, targets, "Hela · Wer hat die meisten Handkarten?", callback)


static func enter_hela(g: GameController) -> void:
	_most_cards(g, func(index: int):
		g.villain.in_play = true
		g.villain.location = index
		g.log_msg("  Hela betritt " + g.locations[index].name + ".")
		g._add_steps([g.trigger_bam.bind(false)]))


static func _time_master(g: GameController, card: MasterPlanCard) -> void:
	var v: VillainState = g.villain
	if v.in_play:
		v.in_play = false
		g.log_msg("  Kang verlässt das Spiel.")
		g.cue({"kind":"notice", "title":card.name, "message":"Kang verlässt das Spiel."})
		return
	var targets := []
	var n := -1
	for loc in g.locations:
		var count := present(g, loc.index).size()
		if count > n:
			n = count
			targets.clear()
		if count == n:
			targets.append(loc.index)
	var enter := func(index: int):
		v.in_play = true
		if g.has_threat_rule("time_paradox"):
			v.health = v.max_health
			g.log_msg("  Time Paradox · Kang kehrt mit vollem Leben zurück.")
		g._arrive(index, 0, 1, card.movement_text)
		g._add_steps([g.trigger_bam.bind(true)])
	choose_place(g, targets, "Kang · Ort mit den meisten Helden wählen", enter)


static func move(g: GameController, card: MasterPlanCard) -> void:
	var v: VillainState = g.villain
	var start := v.location
	var distance := card.move
	var direction := card.direction
	var n: int = g.locations.size()
	v.steps_moved = 0
	if card.movement == "time":
		_time_master(g, card)
		return
	if card.movement == "none":
		g.cue({"kind":"notice","title":card.name,"message":card.movement_text})
		return
	if card.movement == "most_cards":
		if g.skip_villain_move and v.in_play:
			g.skip_villain_move = false
			g._arrive(start, 0, direction, "Toony Web hält Hela auf.")
			return
		_most_cards(g, func(index: int):
			v.in_play = true
			g._arrive(index, 0, direction, card.movement_text))
		return
	if not v.in_play:
		return
	if g.skip_villain_move:
		g.skip_villain_move = false
		g.log_msg("  Toony Web verhindert die Schurkenbewegung.")
		g._arrive(start, 0, direction, "Toony Web verhindert die Bewegung.")
		return
	match card.movement:
		"most_heroes":
			var largest := 0
			for loc in g.locations:
				largest = maxi(largest, present(g, loc.index).size())
			distance = next_location(g, start, func(loc): return present(g, loc.index).size() == largest)
		"hunt":
			var maximum := most_civilians(g)
			var options := []
			for loc in g.locations:
				if loc.count(Sym.CIVILIAN) == maximum:
					options.append(loc.index)
			choose_place(g, options, "Hunting Spear · Ort mit den meisten Zivilisten", func(index: int):
				g._arrive(index, 0, 1, card.movement_text))
			return
		"plan":
			var number: int = v.plans.filter(func(x): return x > 0).min()
			var dest := v.plans.find(number)
			v.plans[dest] = 0
			g.locations[dest].plan_number = 0
			g._arrive(dest, 0, direction, "Plan %d wird abgelegt." % number)
			g.log_msg("  Kingpin legt Plan %d ab." % number)
			if v.plans.count(0) == 6:
				g._lose("Kingpin hat alle sechs Pläne abgelegt.")
			return
		"start":
			distance = posmod(v.hero_start - start, n)
		"charge", "empty", "alone":
			var predicate := func(loc):
				var count := present(g, loc.index).size()
				if card.movement == "charge":
					return count > 0
				return count == (1 if card.movement == "alone" else 0)
			distance = next_location(g, start, predicate, direction)
		"most_civilians", "closest_civilians":
			var maximum := most_civilians(g)
			var predicate := func(loc): return loc.count(Sym.CIVILIAN) == maximum
			distance = next_location(g, start, predicate)
			if card.movement == "closest_civilians" and maximum > 0:
				if predicate.call(g.locations[start]):
					distance = 0
				else:
					var backwards := next_location(g, start, predicate, -1)
					if backwards < distance:
						distance = backwards
						direction = -1
					elif backwards == distance and distance * 2 < n:
						var choices := [posmod(start+distance,n), posmod(start-distance,n)]
						choose_place(g, choices, "Overthrow · Gleich weit entfernte Orte", func(index: int):
							g._arrive(index, distance, 1 if index == choices[0] else -1, card.movement_text))
						return
		"illusion":
			distance = next_location(g, start, func(loc): return loc.has_passive("illusion"))
	g._arrive(posmod(start + distance * direction, n), distance, direction, card.movement_text)


static func on_ko(g: GameController, h: HeroState) -> void:
	var v: VillainState = g.villain
	if v.ko_limit > 0:
		h.ko_tokens += 1
		v.ko_count += 1
		g.log_msg("  %s erhält einen K.O.-Marker (%d/%d)." % [h.name, v.ko_count, v.ko_limit])
		if v.ko_count >= v.ko_limit:
			g._lose("Die Gruppe hat %d K.O.-Marker." % v.ko_limit)
			return
	match v.id:
		"bullseye": return
		"thanos":
			g.gauntlet.eliminate(g, h)
			return
		"kingpin", "kang", "venom", "black_dwarf":
			g.request_plan()
			return
		"loki":
			g.blind_plan()
			return
		"rhino":
			g.add_crisis(h)
			return
		"dormammu":
			g.advance_plot(g.heroes.size())
			return
		"carnage":
			g.advance_plot(1)
			if g.game_over:
				return
		"hela":
			if g.heroes.all(func(hero): return hero.ko):
				g._lose("Alle Helden sind gleichzeitig K.O.")
				return
			if not v.in_play:
				g._add_steps([enter_hela.bind(g)])
				return
	g.trigger_bam(false)


static func check_elimination(g: GameController, h: HeroState) -> void:
	var limit: int = g.villain.crisis_limit
	if h.eliminated or limit == 0 or int(g.crisis_tokens.get(h, 0)) < limit:
		return
	h.eliminated = true
	h.ko = true
	g.log_msg("  %s scheidet mit %d Krisen aus." % [h.name, limit])
	if g.heroes.all(func(hero): return hero.eliminated):
		g._lose("Venom hat alle Helden ausgeschaltet.")


static func finish_effects(g: GameController, h: HeroState) -> void:
	if h.ko:
		return
	# Cover the card that was played, before a location can exchange it or
	# remove a Crisis token. Its replacement never inherits these markers.
	if g.villain.id == "baron_zemo":
		cover_symbols(g, h, g.turn.get("entry", {}))
		return
	var loc: LocationState = g.locations[h.location]
	if loc.has_passive("end_crisis"):
		g.add_crisis(h)
	if loc.has_passive("end_damage") or (loc.count(Sym.THUG) > 0 and g.has_threat_rule("time_army")):
		g.damage_hero(h, 1)


static func cover_symbols(g: GameController, h: HeroState, entry: Dictionary) -> void:
	if not g.crisis_tokens.has(h) or entry.is_empty():
		return
	var symbols: Array = g.story_symbols(entry)
	var options := []
	for s in symbols:
		if not options.any(func(opt): return opt.value == s):
			options.append({"label": Sym.label(s), "value": s})
	var cover := func(sym: String):
		g.remove_crisis(h)
		if not entry.has("covered"):
			entry.covered = []
		entry.covered.append(sym)
		g.log_msg("  Krise verdeckt " + Sym.label(sym) + ".")
		cover_symbols(g, h, entry)
	g.ask("Zemo · Welches Symbol wird verdeckt?", options, cover, h)


static func flip_heroes(g: GameController, count: int) -> void:
	for entry in g.storyline:
		if count <= 0:
			break
		if entry.type == "hero" and not entry.get("facedown", false):
			entry.facedown = true
			entry.erase("covered")
			count -= 1
			g.log_msg("  M.O.D.O.K. dreht eine Karte von %s um." % entry.hero.name)
	check_storyline(g)


static func check_storyline(g: GameController) -> void:
	if g.villain.id != "modok":
		return
	var any := false
	for entry in g.storyline:
		if entry.type == "hero":
			if not entry.get("facedown", false):
				return
			any = true
	if any:
		g._lose("Alle Heldenkarten in der Storyline sind verdeckt.")
