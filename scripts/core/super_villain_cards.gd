class_name SuperVillainCards
extends RefCounted
## The twelve Super Villain cards (data/super_cards.json, "villain"): when each may be played and what
## it does. Most of them belong to a Master Plan and are resolved with it (begin(), and the points in
## VillainTurn that ask for SuperVillain.now); three answer the end of a hero turn.

const VillainRules := preload("res://scripts/core/villain_rules.gd")
const VillainPlan := preload("res://scripts/core/villain_plan.gd")
const PERSONS := [Sym.CIVILIAN, Sym.THUG]


## Where this plan leads him, -1 when that is not known or he does not move.
static func destination(g: GameController, plan: MasterPlanCard) -> int:
	var v := g.villain
	if not v.in_play or g.skip_villain_move:
		return -1
	if plan.movement == "marked":
		var target := v.behaviour.movement_target(g, plan)
		return target if target != v.location else -1
	if not plan.movement.is_empty() or plan.move % g.locations.size() == 0:
		return -1
	return posmod(v.location + plan.move * plan.direction, g.locations.size())


static func fits_plan(g: GameController, s: SuperVillain, id: String, plan: MasterPlanCard) -> bool:
	match id:
		"more_crises", "flexible_plans":
			return id == "more_crises" or g.villain.in_play
		"saw_that_coming", "sabotage":
			return g.heroes.any(func(h: HeroState) -> bool: return h.total_tokens() > 0)
		"covert_operation":
			return s.hand.size() > 1 and not g.villain.deck.is_empty()
		"now_you_see_me":
			return plan.bam and g.villain.in_play
		"misdirection":
			return _persons(g, plan).size() > 0
		"personal_nemesis", "caught_alone":
			var to := destination(g, plan)
			var there := VillainRules.present(g, to).size() if to >= 0 else 0
			return there > 1 if id == "personal_nemesis" else there == 1
	return false


static func _persons(g: GameController, plan: MasterPlanCard) -> Array:
	return VillainPlan.placements(plan, g.villain.location, g.locations.size()).filter(func(p: Dictionary) -> bool: return p.token in PERSONS) if g.villain.in_play else []


## Right after the plan is seen, before he moves.
static func begin(g: GameController, s: SuperVillain) -> void:
	match s.now:
		"more_crises":
			_crisis(g)
		"sabotage":
			_sabotage(g)
		"flexible_plans":
			var options := range(7).map(func(n: int) -> Dictionary: return {"label":"%d %s" % [n, "Ort" if n == 1 else "Orte"], "value":n})
			SuperVillain.decide(g, "Flexible Plans · Wie weit ziehst du?", options, func(n: int) -> void: s.steps = n)
		"covert_operation":
			_covert(g, s, 0)
		"saw_that_coming":
			s.tokens_frozen = true
			g.log_msg("  Bis zum nächsten Schurkenzug kann kein Held Aktionsmarker einsetzen.")


static func _crisis(g: GameController) -> void:
	var options := []
	for h: HeroState in g.heroes:
		if not h.eliminated:
			options.append({"label":h.name, "value":h})
	for loc: LocationState in g.locations:
		options.append({"label":loc.name, "value":loc, "location":loc.index})
	SuperVillain.decide(g, "More Crises! · Wohin kommt die Krise?", options, func(target: Variant) -> void: g.add_crisis(target))


static func _sabotage(g: GameController) -> void:
	var pool := {}
	for h: HeroState in g.heroes:
		for symbol: String in Sym.ALL:
			pool[symbol] = int(pool.get(symbol, 0)) + int(h.tokens.get(symbol, 0))
			h.tokens[symbol] = 0
	var options := []
	for symbol: String in Sym.ALL:
		if int(pool[symbol]) > 0:
			options.append({"label":"1 %s-Marker" % Sym.label(symbol), "value":symbol})
	var drop := func(symbol: String) -> void:
		pool[symbol] -= 1
		g.log_msg("  1 %s-Marker wird abgelegt." % Sym.label(symbol))
		_hand_out(g, pool)
	SuperVillain.decide(g, "Sabotage · Welchen Marker nimmst du aus dem Spiel?", options, drop, "token")


static func _hand_out(g: GameController, pool: Dictionary) -> void:
	for symbol: String in Sym.ALL:
		if int(pool.get(symbol, 0)) <= 0:
			continue
		var options := []
		for h: HeroState in g.heroes:
			if not h.eliminated:
				options.append({"label":h.name, "value":h})
		var give := func(h: HeroState) -> void:
			pool[symbol] -= 1
			h.tokens[symbol] += 1
			g.log_msg("  %s bekommt 1 %s-Marker." % [h.name, Sym.label(symbol)])
			_hand_out(g, pool)
		SuperVillain.decide(g, "Sabotage · Wer bekommt 1 %s-Marker?" % Sym.label(symbol), options, give, "hero")
		return


static func _covert(g: GameController, s: SuperVillain, laid: int) -> void:
	var options := []
	for i in s.hand.size():
		options.append({"label":s.hand[i].name, "value":i, "art":s.hand[i].art, "details":s.hand[i].describe()})
	options.append({"label":"Fertig", "value":-1})
	var lay := func(i: int) -> void:
		if i >= 0:
			g.villain.deck.put_bottom(s.hand.pop_at(i))
		if i >= 0 and laid + 1 < 2 and not s.hand.is_empty():
			_covert(g, s, laid + 1)
			return
		var n := laid + int(i >= 0)
		for k in n:
			s._draw(g)
		g.log_msg("  %s tauscht %d Masterpläne." % [g.villain.name, n])
	SuperVillain.decide(g, "Covert Operation · Welchen Masterplan legst du unter das Deck?", options, lay, "super_villain_blind")


# ---------------------------------------------------------------- while the plan is resolved

## The plan with the movement he has chosen (Flexible Plans).
static func moved(s: SuperVillain, plan: MasterPlanCard) -> MasterPlanCard:
	if s.now != "flexible_plans" or s.steps < 0:
		return plan
	var other := MasterPlanCard.new()
	for field: String in ["id", "name", "direction", "art"]:
		other.set(field, plan.get(field))
	other.move = s.steps
	return other


## He has stopped here: Personal Nemesis, Caught Alone.
static func arrived(g: GameController, s: SuperVillain, index: int) -> void:
	var there := VillainRules.present(g, index)
	if s.now == "caught_alone" and there.size() == 1:
		g._add_steps([g.damage_hero.bind(there[0], 2)])
	elif s.now == "personal_nemesis" and there.size() > 1:
		var options := there.map(func(h: HeroState) -> Dictionary: return {"label":h.name, "value":h})
		SuperVillain.decide(g, "Personal Nemesis · Wer erleidet 1 Schaden?", options, func(h: HeroState) -> void: g.damage_hero(h, 1), "hero", ChoiceSpots.harm("1 Schaden"))


## Now You See Me: the BAM! as if he stood next door.
static func bam_next_door(g: GameController, bam: Callable) -> void:
	var home := g.villain.location
	var options := g.neighbors(home).map(func(i: int) -> Dictionary: return {"label":g.locations[i].name, "value":i, "location":i})
	var strike := func(i: int) -> void:
		g.villain.location = i
		g._add_steps([bam, func() -> void: g.villain.location = home if home < g.locations.size() else 0])
	SuperVillain.decide(g, "Now You See Me · Wo wirkt dein BAM!?", options, strike, "location", ChoiceSpots.harm("BAM! wirkt hier"))


## Misdirection: one person after the other, here or next door.
static func split(g: GameController, placements: Array, overflowed: Dictionary) -> void:
	if placements.is_empty():
		return
	var next: Dictionary = placements[0]
	var rest := placements.slice(1)
	if next.token not in PERSONS:
		g._add_steps([g.place_token.bind(next.location, next.token, next.key, overflowed), split.bind(g, rest, overflowed)])
		return
	var options := []
	for i: int in [g.villain.location] + g.neighbors(g.villain.location):
		options.append({"label":g.locations[i].name, "value":i, "location":i})
	var place := func(i: int) -> void:
		g._add_steps([g.place_token.bind(i, next.token, next.key, overflowed), split.bind(g, rest, overflowed)])
	SuperVillain.decide(g, "Misdirection · Wohin kommt der %s? (noch %d)" % [Sym.label(next.token), placements.size()], options, place, "location", ChoiceSpots.harm("1 " + Sym.label(next.token)))


# ---------------------------------------------------------------- at the end of a hero turn

static func fits_turn(g: GameController, s: SuperVillain, id: String) -> bool:
	match id:
		"getting_stronger":
			return g.villain.in_play and not g.villain.invulnerable and g.heroes.any(func(h: HeroState) -> bool: return not h.ko and h.hand.size() >= 4)
		"nasty_surprise":
			var standing := g.heroes.filter(func(h: HeroState) -> bool: return not h.eliminated and not h.away)
			return not s.cleared.is_empty() and not standing.is_empty() and standing.all(func(h: HeroState) -> bool: return _bare(g.locations[h.location]))
		"terror_in_the_streets":
			return g.locations.any(_deserted)
	return false


static func _bare(loc: LocationState) -> bool:
	return not loc.has_active_threat() and loc.hidden_threat == null


static func _deserted(loc: LocationState) -> bool:
	return loc.count(Sym.CIVILIAN) == 0 and loc.count(Sym.THUG) == 0


static func after_turn(g: GameController, s: SuperVillain, id: String) -> void:
	match id:
		"getting_stronger":
			g.villain.health += 2
			g.villain.max_health = maxi(g.villain.max_health, g.villain.health)
			g.log_msg("  %s hat jetzt %d Leben." % [g.villain.name, g.villain.health])
		"nasty_surprise":
			_threat_back(g, s)
		"terror_in_the_streets":
			for loc: LocationState in g.locations:
				if _deserted(loc):
					g._add_steps([_terror.bind(g, loc)])


static func _threat_back(g: GameController, s: SuperVillain) -> void:
	var options := []
	for entry: Dictionary in g.db.villains[g.villain.id].threats:
		if entry.id in s.cleared:
			options.append({"label":str(entry.name), "value":entry, "art":str(entry.art), "details":str(entry.text)})
	var place := func(entry: Dictionary) -> void:
		var free := []
		for loc: LocationState in g.locations:
			if _bare(loc):
				free.append({"label":loc.name, "value":loc, "location":loc.index})
		var lay := func(loc: LocationState) -> void:
			s.cleared.erase(entry.id)
			for card: ThreatCard in g.villain.threat_deck:
				if card.id == entry.id:
					g.villain.threat_deck.erase(card)
					break
			loc.threat = ThreatCard.from_dict(entry, g.team_count())
			g.log_msg("  „%s“ kommt in %s zurück." % [entry.name, loc.name])
		SuperVillain.decide(g, "Nasty Surprise · Wohin damit?", free, lay, "location", ChoiceSpots.harm("Bedrohung hierher"))
	SuperVillain.decide(g, "Nasty Surprise · Welche Bedrohung kommt zurück?", options, place, "super_villain_blind")


static func _terror(g: GameController, loc: LocationState) -> void:
	var place := func(tokens: Array) -> void:
		var overflowed := {}
		for token: String in tokens:
			g._add_steps([g.place_token.bind(loc.index, token, "", overflowed)])
	SuperVillain.decide(g, "Terror in the Streets · Wer kommt nach %s?" % loc.name, [
		{"label":"2 Zivilisten", "value":[Sym.CIVILIAN, Sym.CIVILIAN]}, {"label":"2 Handlanger", "value":[Sym.THUG, Sym.THUG]},
		{"label":"1 Zivilist und 1 Handlanger", "value":[Sym.CIVILIAN, Sym.THUG]}], place)
