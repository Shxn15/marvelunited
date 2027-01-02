extends RefCounted
## Rules shared between setup, the master plan queue and the players' turns.
## Keep the last board index as an anchor while the villain is off the board.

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
	v.behaviour.setup(g, threats, start)
	if not v.setup_text.is_empty():
		g.log_msg("  " + v.setup_text)


## True when `h` ignores the direct effects of the BAM! now resolving (and spends the shield).
static func bam_shielded(g: GameController, h: HeroState) -> bool:
	if not g.bam_shield_active or h not in g.bam_shields:
		return false
	if h not in g.bam_shield_used:
		g.bam_shield_used.append(h)
	g.log_msg("  %s ignoriert die Auswirkungen des BAM!." % h.name)
	return true


static func add_crisis(g: GameController, target: Variant, amount := 1) -> void:
	if target is HeroState and (bam_shielded(g, target) or g.protected_from_plan(target)):
		return
	if target is VillainState and g.has_threat_rule("no_villain_tokens"):
		g.log_msg("  %s · %s kann keine Marker erhalten." % [Passives.card_name(g, "no_villain_tokens"), target.name])
		return
	if target is LocationState and g.prelude and amount > 1:
		for i in amount:
			add_crisis(g,target)
		return
	if target is LocationState:
		target = g.villain.behaviour.crisis_target(g, target)
		amount = g.villain.behaviour.location_crisis_amount(g, target, amount)
	if target != null and amount > 0:
		g.crisis_tokens[target] = int(g.crisis_tokens.get(target, 0)) + amount
		g.log_msg("  %s erhält %d Krisenmarker." % [target.name, amount])
		if target is LocationState or target is HeroState:
			g.cue({"kind":"crisis", "title":target.name, "amount":amount, "target":target, "total":g.crisis_tokens[target],
				"location":target.index if target is LocationState else target.location})
		if target is HeroState:
			check_elimination(g, target)
		elif target is LocationState:
			g.villain.behaviour.on_location_crisis(g, target)


static func remove_crisis(g: GameController, target: Variant) -> void:
	if target is LocationState:
		target.blocked_slots = maxi(0, target.blocked_slots - 1)
		if int(g.crisis_tokens.get(target, 0)) <= 1:
			target.end_blocked = false
	if int(g.crisis_tokens.get(target, 0)) > 1:
		g.crisis_tokens[target] -= 1
	else:
		g.crisis_tokens.erase(target)
	if target is LocationState:
		g.villain.behaviour.on_crisis_removed(g, target)


static func present(g: GameController, index: int) -> Array:
	return g.heroes_at(index).filter(func(h): return not h.ko and not h.eliminated and not g.protected_from_plan(h))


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


static func choose_place(g: GameController, indices: Array, prompt: String, callback: Callable, context := {}) -> void:
	var options := []
	for i in indices:
		if not options.any(func(o): return o.value == i):
			options.append({"value": i, "location": i, "label": g.locations[i].name})
	g.ask(prompt, options, callback, null, "location", context)


## What the player is told about a place the villain picks.
static func _comes_here(g: GameController) -> Dictionary:
	return ChoiceSpots.harm("%s kommt hierher" % g.villain.name)


static func most_cards(g: GameController, callback: Callable) -> void:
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
		choose_place(g, targets, "%s · Wer hat die meisten Handkarten?" % g.villain.name, callback, _comes_here(g))


static func _time_master(g: GameController, card: MasterPlanCard) -> void:
	var v: VillainState = g.villain
	if v.in_play:
		v.in_play = false
		g.log_msg("  %s verlässt das Spiel." % v.name)
		g.cue({"kind":"notice", "title":card.name, "message":"%s verlässt das Spiel." % v.name})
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
			g.log_msg("  %s · %s kehrt mit vollem Leben zurück." % [Passives.card_name(g, "time_paradox"), v.name])
		g._arrive(index, 0, 1, card.movement_text)
		g._add_steps([g.trigger_bam.bind(true)])
	choose_place(g, targets, "%s · Ort mit den meisten Helden wählen" % v.name, enter, _comes_here(g))


static func _misled(g: GameController) -> void:
	var v: VillainState = g.villain
	var hero := g.misleader
	g.misleader = null
	var go := func(index: int) -> void:
		g._arrive(index, posmod(index - v.location, g.locations.size()), 1, "%s führt %s in die Irre." % [hero.name, v.name])
	var options := g.locations.map(func(l: LocationState) -> Dictionary: return {"label":l.name, "value":l.index, "location":l.index})
	g.ask("%s · Wohin geht %s?" % [hero.name, v.name], options, go, hero, "location", _comes_here(g))


static func move(g: GameController, card: MasterPlanCard) -> void:
	var v: VillainState = g.villain
	var start := v.location
	var distance := card.move
	var direction := card.direction
	var n: int = g.locations.size()
	v.steps_moved = 0
	if g.misleader != null and v.in_play and not g.skip_villain_move:
		_misled(g)
		return
	if card.movement == "time":
		_time_master(g, card)
		return
	if card.movement == "none":
		g.cue({"kind":"notice","title":card.name,"message":card.movement_text})
		return
	if card.movement == "most_cards":
		if g.skip_villain_move and v.in_play:
			g.skip_villain_move = false
			g._arrive(start, 0, direction, "%s hält %s auf." % [g.effect_titles.get("skip_villain_move", ""), v.name])
			return
		most_cards(g, func(index: int):
			v.in_play = true
			g._arrive(index, 0, direction, card.movement_text))
		return
	if not v.in_play:
		return
	if g.skip_villain_move:
		g.skip_villain_move = false
		var title := str(g.effect_titles.get("skip_villain_move", ""))
		g.log_msg("  %s verhindert die Schurkenbewegung." % title)
		g._arrive(start, 0, direction, "%s verhindert die Bewegung." % title)
		return
	if v.behaviour.choose_move(g, card):
		return
	match card.movement:
		"most_heroes":
			var largest := 0
			for loc in g.locations:
				largest = maxi(largest, present(g, loc.index).size())
			distance = next_location(g, start, func(loc): return present(g, loc.index).size() == largest, direction)
		"marked":
			var target := v.behaviour.movement_target(g, card)
			distance = 0 if target < 0 else posmod((target - start) * direction, n)
		"hunt":
			var maximum := most_civilians(g)
			var options := []
			for loc in g.locations:
				if loc.count(Sym.CIVILIAN) == maximum:
					options.append(loc.index)
			choose_place(g, options, "Hunting Spear · Ort mit den meisten Zivilisten", func(index: int):
				g._arrive(index, 0, 1, card.movement_text), _comes_here(g))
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
							g._arrive(index, distance, 1 if index == choices[0] else -1, card.movement_text), _comes_here(g))
						return
		"most_thugs":
			var crowd := 0
			for loc: LocationState in g.locations:
				crowd = maxi(crowd, loc.count(Sym.THUG))
			distance = next_location(g, start, func(loc: LocationState) -> bool: return loc.count(Sym.THUG) == crowd, direction)
		"fewest_cards":
			var standing := g.heroes.filter(func(h: HeroState) -> bool: return not h.ko and not h.eliminated and not g.protected_from_plan(h))
			var least: int = standing.map(func(h: HeroState) -> int: return h.hand.size()).min() if not standing.is_empty() else -1
			distance = next_location(g, start, func(loc: LocationState) -> bool:
				return present(g, loc.index).any(func(h: HeroState) -> bool: return h.hand.size() == least), direction)
		"threat":
			distance = next_location(g, start, func(loc): return loc.has_active_threat())
		"illusion":
			distance = next_location(g, start, func(loc): return loc.has_passive("illusion"))
	g._arrive(posmod(start + distance * direction, n), distance, direction, card.movement_text)


static func on_ko(g: GameController, h: HeroState) -> void:
	for hook: Callable in g.effects.hooks("ko_response"):
		if hook.call(g, h):
			return
	var v: VillainState = g.villain
	if v.ko_limit > 0:
		h.ko_tokens += 1
		v.ko_count += 1
		g.log_msg("  %s erhält einen K.O.-Marker (%d/%d)." % [h.name, v.ko_count, v.ko_limit])
		if v.ko_count >= v.ko_limit:
			g._lose("Die Gruppe hat %d K.O.-Marker." % v.ko_limit)
			return
	if v.behaviour.on_knock_out(g, h):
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
	g.effect_location = h.location
	if h.ko:
		return
	if g.villain.behaviour.replaces_end_of_turn(g, h):
		return
	var loc: LocationState = g.locations[h.location]
	if loc.has_passive("end_crisis"):
		g.add_crisis(h)
	if loc.has_passive("end_damage") or (loc.count(Sym.THUG) > 0 and g.has_threat_rule("time_army")):
		g.damage_hero(h, 1)


static func flip_heroes(g: GameController, count: int) -> void:
	for entry in g.storyline:
		if count <= 0:
			break
		if entry.type == "hero" and not entry.get("facedown", false):
			entry.facedown = true
			entry.erase("covered")
			count -= 1
			g.log_msg("  M.O.D.O.K. dreht eine Karte von %s um." % entry.hero.name)
	g.villain.behaviour.on_storyline_flipped(g)
