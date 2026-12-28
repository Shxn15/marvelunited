extends RefCounted
## Training room: commands that rebuild parts of the table (heroes, hands,
## locations, master plan, villain) and the snapshot that carries a table over to
## another villain. Called by TrainingTools inside the controller's step queue.


## Replaces hero `index` with hero `id`. The new hero keeps position, markers and
## hand size; the hand is drawn from the new, shuffled deck.
static func swap_hero(g: GameController, index: int, id: String) -> void:
	if not g.db.heroes.has(id) or g.heroes.any(func(h: HeroState) -> bool: return h.id == id):
		return
	var old: HeroState = g.heroes[index]
	var fresh := HeroState.from_dict(g.db.heroes[id], index)
	fresh.deck.shuffle(g.rng)
	fresh.location = old.location
	fresh.tokens = old.tokens.duplicate()
	fresh.draw_cards(maxi(old.hand.size(), 1 if old.ko else 0))
	if g.crisis_tokens.has(old):
		g.crisis_tokens[fresh] = g.crisis_tokens[old]
		g.crisis_tokens.erase(old)
	g.heroes[index] = fresh
	if index == g.current_hero:
		g.turn = {}
		g.phase = GameController.Phase.HERO_PLAY
		g.turn_started.emit(fresh.id, fresh.name)
	g.training_rebuild = true
	g.log_msg("[color=#9edbff]Training: %s ersetzt %s.[/color]" % [fresh.name, old.name])


## The distinct cards of a hero's deck, in deck order (card definitions).
static func card_catalog(g: GameController, hero_id: String) -> Array:
	var result: Array = []
	for entry in g.db.heroes[hero_id].get("deck", []):
		if not result.any(func(e: Dictionary) -> bool: return e.get("id") == entry.get("id")):
			result.append(entry)
	return result


## Sets the hand to the listed card ids (duplicates allowed). Cards leave the deck
## while it still holds them; old hand cards go back under the deck.
static func set_hand(g: GameController, h: HeroState, ids: Array) -> void:
	var catalog := card_catalog(g, h.id)
	for card in h.hand:
		h.deck.put_bottom(card)
	h.hand = []
	for id in ids:
		var card: HeroCard = null
		for c in h.deck.cards:
			if c.id == str(id):
				card = c
				break
		if card != null:
			h.deck.cards.erase(card)
		else:
			for entry in catalog:
				if str(entry.get("id")) == str(id):
					card = HeroCard.from_dict(entry, h.id)
		if card != null:
			h.hand.append(card)
	if h.hand.size() > 0 and h.ko:
		h.ko = false
		h.away = false
	g.log_msg("[color=#9edbff]Training: Hand von %s · %d Karten.[/color]" % [h.name, h.hand.size()])


## Puts location `id` into slot `index`; markers (up to its slots), threat and crises stay.
static func set_location(g: GameController, index: int, id: String) -> void:
	if not g.db.locations.has(id) or g.locations.any(func(l: LocationState) -> bool: return l.id == id):
		return
	var old: LocationState = g.locations[index]
	var fresh := LocationState.from_dict(g.db.locations[id], index)
	fresh.tokens = old.tokens.slice(0, fresh.slots)
	fresh.threat = old.threat
	fresh.hidden_threat = old.hidden_threat
	fresh.plan_number = old.plan_number
	fresh.bombs = old.bombs
	fresh.blocked_slots = old.blocked_slots
	fresh.end_blocked = old.end_blocked
	fresh.occupied = old.occupied
	if g.crisis_tokens.has(old):
		g.crisis_tokens[fresh] = g.crisis_tokens[old]
		g.crisis_tokens.erase(old)
	g.locations[index] = fresh
	g.training_rebuild = true
	g.log_msg("[color=#9edbff]Training: %s ersetzt %s.[/color]" % [fresh.name, old.name])


## Moves the master plan card `id` on top of the deck (a copy if it is not in the deck).
static func next_plan(g: GameController, id: String) -> void:
	var cards: Array = g.villain.deck.cards
	var card: MasterPlanCard = null
	for c in cards:
		if c.id == id:
			card = c
			break
	if card != null:
		cards.erase(card)
	else:
		for entry in g.db.villains[g.villain.id].get("master_plan", []):
			if str(entry.get("id")) == id:
				card = MasterPlanCard.from_dict(entry)
				break
	if card == null:
		return
	cards.push_front(card)
	g.log_msg("[color=#9edbff]Training: Nächster Masterplan · %s.[/color]" % card.name)


## Plays the villain's next master plan now; the hero turn continues afterwards.
static func villain_turn(g: GameController) -> void:
	var previous := g.phase
	g._add_steps([g._villain_turn, g._restore_turn.bind(previous)])


static func set_mission(g: GameController, index: int, delta: int) -> void:
	if index < 0 or index >= g.missions.size():
		return
	var m: Dictionary = g.missions[index]
	if delta > 0 and not m.complete:
		m.progress = mini(int(m.progress) + 1, int(m.slots))
		if m.progress >= m.slots:
			MissionRules.complete_mission(g, m)
	elif delta < 0 and int(m.progress) > 0:
		m.progress = int(m.progress) - 1
		if m.complete:
			m.complete = false
			g.missions_completed -= 1


static func set_tokens(h: HeroState, symbol: String, delta: int) -> void:
	if h.tokens.has(symbol):
		h.tokens[symbol] = maxi(0, int(h.tokens[symbol]) + delta)


# ---------------------------------------------------------------- villain change

## Everything of the table that survives a change of villain.
static func snapshot(g: GameController) -> Dictionary:
	var heroes: Array = []
	for h in g.heroes:
		heroes.append({"location": h.location, "hand": h.hand.map(func(c: HeroCard) -> String: return c.id),
			"tokens": h.tokens.duplicate(), "ko": h.knocked_out()})
	var missions: Array = []
	for m in g.missions:
		missions.append({"id": m.id, "progress": m.progress})
	return {
		"locations": g.locations.map(func(l: LocationState) -> String: return l.id),
		"tokens": g.locations.map(func(l: LocationState) -> Array: return l.tokens.duplicate()),
		"threats": g.locations.map(func(l: LocationState) -> bool: return l.has_active_threat() or l.hidden_threat != null),
		"heroes": heroes,
		"hero_ids": g.heroes.map(func(h: HeroState) -> String: return h.id),
		"current_hero": g.current_hero,
		"villain_location": g.villain.location if g.villain.in_play else -1,
		"missions": missions,
		"damageable": g.villain_damageable,
		"villain_turns": g.training_villain_turns,
		"loop": g.training_loop_hero,
	}


## Scenario for the same table with another villain (setup keeps the locations).
static func scenario_for_villain(g: GameController, villain_id: String, table: Dictionary) -> Dictionary:
	var scenario := g.scenario.duplicate(true)
	scenario["villain"] = villain_id
	scenario["heroes"] = table.hero_ids.duplicate()
	scenario["training_locations"] = table.locations.duplicate()
	return scenario


## Restores a snapshot on a freshly set-up table. Locations without a threat
## before stay free; all others keep the threat the new villain dealt there.
static func restore(g: GameController, table: Dictionary) -> void:
	for i in mini(g.locations.size(), table.tokens.size()):
		var loc: LocationState = g.locations[i]
		loc.tokens = (table.tokens[i] as Array).slice(0, loc.slots)
		if not bool(table.threats[i]):
			if loc.threat != null:
				g.crisis_tokens.erase(loc.threat)
			loc.threat = null
			loc.hidden_threat = null
	for i in mini(g.heroes.size(), table.heroes.size()):
		var h: HeroState = g.heroes[i]
		var data: Dictionary = table.heroes[i]
		h.location = clampi(int(data.location), 0, g.locations.size() - 1)
		set_hand(g, h, data.hand)
		for key in data.tokens:
			h.tokens[key] = int(data.tokens[key])
		h.ko = bool(data.ko)
	var spot := int(table.villain_location)
	if spot >= 0 and g.villain.in_play:
		g.villain.location = clampi(spot, 0, g.locations.size() - 1)
	for saved in table.missions:
		for m in g.missions:
			if m.id == saved.id:
				m.progress = mini(int(saved.progress), int(m.slots))
				m.complete = m.progress >= m.slots
	g.missions_completed = g.missions.filter(func(m: Dictionary) -> bool: return m.complete).size()
	g.villain_damageable = bool(table.damageable)
	g.training_villain_turns = bool(table.get("villain_turns", false))
	g.training_loop_hero = int(table.get("loop", -1))
	g.current_hero = clampi(int(table.current_hero), 0, g.heroes.size() - 1)
	g.turn = {}
	g.phase = GameController.Phase.HERO_PLAY
	g.turn_started.emit(g.active_hero().id, g.active_hero().name)
	g.log_msg("[color=#9edbff]Training: %s übernimmt den Tisch.[/color]" % g.villain.name)
