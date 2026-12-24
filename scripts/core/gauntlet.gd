extends RefCounted
## State for one game. Only checkpoint() crosses the boundary between games.
## The original scenario stays immutable so replay starts before any draws.

## The campaign's cast: Thanos's children first (any order), Thanos in the finale.
const CHILDREN := ["black_dwarf", "ebony_maw", "proxima_midnight"]
const FINAL_OPPONENT := "thanos"
const REGULAR := "Gauntlet"
const GOLD := "Gauntlet Thanos"
const SAVE := "user://infinity_campaign.cfg"

var enabled := false
var finale := false
var stones: Array = []
var unlocked: Array = []
var opponents: Array = []
var deck_stones: Array = []
var fallen: Array = []
var random_cards := false
var ignore_move := false
var powers: Array = []
var gems := {}
var challenge := {}
var bonus := {}
var filled: Array = []
var triggered: Array = []


static func locations(db: ContentDB, final_game: bool) -> Array:
	var pack := GOLD if final_game else REGULAR
	return db.locations.keys().filter(func(id): return db.locations[id].get("expansion") == pack)


static func candidates(db: ContentDB, state: Dictionary) -> Array:
	var previous: Array = state.get("opponents", [])
	if previous.size() == 3:
		return [FINAL_OPPONENT]
	var result := []
	for id in CHILDREN + db.villains.keys():
		if db.villains.has(id) and not db.villains[id].has("mode") and id != FINAL_OPPONENT and not previous.has(id) and not result.has(id):
			result.append(id)
	return result


static func configure(db: ContentDB, state: Dictionary, opponent: String, pool: Array = []) -> bool:
	if not candidates(db, state).has(opponent) or state.get("stones", []).size() >= 6:
		return false
	var final_game := opponent == FINAL_OPPONENT
	var chosen := locations(db, final_game)
	if not final_game and not pool.is_empty():
		chosen = []
		for id in pool:
			if db.locations.has(id) and db.locations[id].get("expansion") != GOLD and not chosen.has(id):
				chosen.append(id)
	if chosen.size() < 6:
		return false
	db.scenario["gauntlet"] = state.duplicate(true)
	db.scenario.villain = opponent
	db.scenario["location_pool"] = chosen
	db.scenario["training"] = false
	return true


func setup(g: GameController) -> void:
	if not g.scenario.has("gauntlet"):
		return
	enabled = true
	var state: Dictionary = g.scenario.gauntlet
	opponents = state.get("opponents", []).duplicate()
	stones = state.get("stones", []).duplicate()
	unlocked = state.get("unlocked", []).duplicate()
	finale = opponents.size() == 3
	var data: Dictionary = g.db._load_json("res://data/gauntlet.json")
	powers = data.powers
	var available := []
	for gem in data.stones:
		gems[gem.id] = gem
		if not stones.has(gem.id):
			available.append(gem.id)
	var deck: Deck = g.villain.deck
	if finale:
		for id in stones:
			deck.put_bottom(MasterPlanCard.from_dict(gems[id]))
		deck.shuffle(g.rng)
		g.log_msg("Finale · Steine bei Thanos: %d. Freigeschaltete Power-ups: %d." % [stones.size(), unlocked.size()])
		return
	g._shuffle(available)
	deck_stones = available.slice(0, 3)
	# Count ordinary plans, ignoring earlier markers. A shortened deck still
	# gets the last marker on the bottom.
	var count := deck.size()
	for i in deck_stones.size():
		var at := mini([6,10,count][i], count) + i
		deck.cards.insert(at, MasterPlanCard.from_dict(gems[deck_stones[i]]))
	var choices := powers.filter(func(p): return not unlocked.has(int(p.id)))
	g._shuffle(choices)
	challenge = choices[0]
	bonus = choices[1]
	g.log_msg("Infinity Battle %d · %d Steine im Stapel." % [opponents.size()+1, deck_stones.size()])


func mask() -> int:
	var bits := 0
	for id in stones:
		bits |= 1 << int(gems[id].socket)
	return bits


func marker(card: MasterPlanCard) -> bool:
	return enabled and not finale and card != null and card.movement == "stone"


func stone_on_top(deck: Deck) -> bool:
	return enabled and not deck.is_empty() and deck.cards.front().movement == "stone"


func next_marker(deck: Deck) -> bool:
	return not finale and stone_on_top(deck)


func take(g: GameController, id: String) -> void:
	if stones.has(id):
		return
	stones.append(id)
	var gem: Dictionary = gems[id]
	g.log_msg("  Thanos erhält den %s (%d/6)." % [gem.name, stones.size()])
	g.cue({"kind":"stone", "mask":mask(), "title":gem.name, "art":gem.art, "count":stones.size()})


func finish(g: GameController, won: bool, reason: String) -> String:
	if not enabled or finale:
		return reason
	if not won:
		for id in deck_stones:
			take(g, id)
	if stones.size() == 6:
		return "Thanos hat alle sechs Infinity-Steine. Er schnippt mit den Fingern."
	return reason


func can_continue() -> bool:
	return enabled and not finale and stones.size() < 6


func checkpoint(g: GameController) -> Dictionary:
	if not g.game_over or not can_continue():
		return {}
	return {"opponents": opponents + [g.villain.id], "stones": stones.duplicate(),
		"unlocked": unlocked.duplicate(), "team": g.scenario.heroes.duplicate()}


static func save_point(state: Dictionary, path := SAVE) -> bool:
	var file := ConfigFile.new()
	file.set_value("gauntlet", "progress", state)
	if file.save(path + ".tmp") != OK:
		return false
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


static func load_point(path := SAVE) -> Dictionary:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return {}
	var state = file.get_value("gauntlet", "progress", {})
	if not state is Dictionary or state.is_empty():
		return {}
	for key in ["team", "opponents", "stones", "unlocked"]:
		if not state.get(key) is Array:
			return {}
	if not state.opponents.size() in [1, 2, 3] or state.stones.size() >= 6 or state.unlocked.size() > 2 * state.opponents.size():
		return {}
	return state


func needs(symbol: String) -> bool:
	return not challenge.is_empty() and challenge.cost.count(symbol) > filled.count(symbol)


func can_spend_special(g: GameController, hero: HeroState, symbol: String) -> bool:
	return needs(symbol) and hero == g.active_hero() and g.phase == g.Phase.HERO_ACTIONS


func actions(g: GameController) -> Array:
	var result := []
	for s in Sym.ACTIONS:
		if needs(s) and g._pool_has(s):
			result.append({"kind":"power_up", "symbol":s, "label":"Power-up · "+Sym.label(s)})
	return result


func contribute(g: GameController, symbol: String) -> void:
	if not needs(symbol):
		return
	filled.append(symbol)
	g.log_msg("  Power-up · %d/4 Felder belegt." % filled.size())
	if filled.size() == challenge.cost.size():
		unlock(g, challenge)


func unlock(g: GameController, card: Dictionary) -> void:
	if card.is_empty() or unlocked.has(int(card.id)):
		return
	unlocked.append(int(card.id))
	var message := "%s → %s" % [Sym.list_text(card.requires), Sym.label(card.gain)]
	g.log_msg("  Power-up fürs Finale freigeschaltet · " + message)
	g.cue({"kind":"notice", "title":"Power-up fürs Finale", "message":message})


func assign_threat(g: GameController, index: int) -> void:
	var choose := func(use_power: bool):
		if use_power:
			contribute(g, "threat")
		else:
			g._mission_progress("threat", index, -1)
	if g.missions.any(func(m): return m.counter == "threat" and not m.complete):
		g.ask("Wohin soll der Bedrohungsmarker?", [
			{"label":"Auf die Mission", "value":false}, {"label":"Auf das Power-up", "value":true}], choose)
	else:
		contribute(g, "threat")


func activate(g: GameController, pool: Dictionary) -> void:
	# Freeze printed symbols before granting anything. Joker, markers, and
	# bonuses cannot satisfy requirements. Nothing is consumed here.
	triggered.clear()
	var printed := pool.duplicate()
	for p in powers:
		if not unlocked.has(int(p.id)):
			continue
		if p.requires.all(func(s): return int(printed.get(s, 0)) >= p.requires.count(s)):
			pool[p.gain] += 1
			triggered.append(int(p.id))
			g.log_msg("  Power-up · +1 " + Sym.label(p.gain))
	if ignore_move and pool[Sym.MOVE] > 0:
		pool[Sym.MOVE] -= 1
		g.log_msg("  Raumstein · 1 Bewegung entfällt.")
		g.turn["space_applied"] = true


func play_stone(g: GameController, id: String) -> void:
	match id:
		"mind": random_cards = true
		"space": ignore_move = true
		"soul": g.villain.health += 6
		"power": g.queue_effects([{"op":"damage_heroes", "where":"all"}], {})
		"time":
			g.request_plan()
			g.request_plan()
		"reality":
			for mission in g.missions:
				if mission.complete:
					mission.complete = false
					mission.progress = 0
			g.missions_completed = 0
			g.villain_interval = int(g.scenario.get("villain_interval", 3))
			g.villain_damageable = false


func eliminate(g: GameController, h: HeroState) -> void:
	h.eliminated = true
	fallen.append(h.id)
	g.crisis_tokens.erase(h)
	g.log_msg("  %s scheidet aus (%d/%d)." % [h.name, fallen.size(), g.heroes.size()])
	if fallen.size() >= g.heroes.size():
		g._lose("Thanos hat %d Helden ausgeschaltet." % fallen.size())


func reinforce(g: GameController) -> void:
	var choices := []
	# Existing saves store the position of a choice, not its hero ID. Append
	# subsequent releases without shifting the original alphabetical roster.
	var pool := g.db.heroes.keys()
	pool.sort_custom(func(a, b):
		var wa := int(g.db.heroes[a].get("reinforcement_wave", 0))
		var wb := int(g.db.heroes[b].get("reinforcement_wave", 0))
		return wa < wb if wa != wb else a < b)
	for id in pool:
		if not fallen.has(id) and not g.heroes.any(func(h): return h.id == id):
			choices.append({"label":g.db.heroes[id].name, "value":id})
	if choices.is_empty():
		g._lose("Es ist kein Ersatzheld mehr verfügbar.")
		return
	var pick := func(id: String):
		var places := []
		for loc in g.locations:
			places.append({"label":loc.name, "location":loc.index, "value":loc.index})
		var deploy := func(index: int):
			var h := HeroState.from_dict(g.db.heroes[id], g.current_hero)
			g.challenges.prepare_deck(h)
			for tile in g.challenges.links:
				if g.challenges.links[tile] == g.active_hero():
					g.challenges.links[tile] = h
			h.deck.shuffle(g.rng)
			h.starting_hand_on_top()
			h.location = index
			h.ko = true # The ordinary recovery step draws four, without a fifth draw.
			g.heroes[g.current_hero] = h
			g.log_msg("  %s übernimmt in %s." % [h.name, g.locations[index].name])
			g._add_steps([g._start_hero_turn])
		g.ask("Wo startet %s?" % g.db.heroes[id].name, places, deploy, null, "location", {"effect":"Hier einsteigen"})
	g.ask("Verstärkung für %s wählen" % g.active_hero().name, choices, pick)
