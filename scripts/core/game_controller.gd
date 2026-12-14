class_name GameController
extends RefCounted
## Regel-Engine. Kennt keine Grafik - die View liest den Zustand und ruft
## perform(action) bzw. resolve_choice(i) auf. Aktionen sind einfache Dictionaries
## und damit spaeter direkt ueber das Netzwerk uebertragbar (Online-Modus).
##
## Ablauf intern: Alle Regelschritte laufen ueber eine Schritt-Warteschlange.
## Braucht ein Schritt eine Entscheidung (z.B. welche Karte abwerfen), wird
## "pending" gesetzt und die Warteschlange pausiert, bis resolve_choice() kommt.

signal presentation(event: Dictionary)
signal changed
signal turn_started(actor_id: String, actor_name: String)
signal log_added(text: String)
signal game_ended(won: bool, reason: String)
signal villain_card_played(card: MasterPlanCard)

enum Phase { SETUP, VILLAIN, HERO_PLAY, HERO_ACTIONS, GAME_OVER }

var db: ContentDB
var effects: EffectLibrary
var rng := RandomNumberGenerator.new()
var scenario: Dictionary = {}

var heroes: Array = []      # HeroState, in Zugreihenfolge
var locations: Array = []   # LocationState, Index steigt im Uhrzeigersinn
var villain: VillainState
var storyline: Array = []   # {"type": "hero"/"villain", "card": ..., "hero": HeroState}
var missions: Array = []    # {"id","name","counter","slots","progress","complete"}
var missions_completed := 0
# Krisen gehören zum jeweiligen Spielobjekt und belegen keine Personenplätze.
var crisis_tokens: Dictionary = {}
var villain_interval := 3
var villain_delay := 0
var skip_villain_move := false
var villain_damageable := false
var hero_cards_since_villain := 0
var current_hero := 0
var phase: Phase = Phase.SETUP
## Aktueller Heldenzug: {"hero", "card", "pool": {symbol: anzahl}, "special_used"}
var turn: Dictionary = {}
## Offene Entscheidung: {"kind","prompt","options":[{"label","value",...}],"callback","chooser"}
var pending: Dictionary = {}
var log_lines: Array = []
var initial_seed := 0
var journal: Array = []
var game_over := false
var rescued_total := 0
var defeated_total := 0
var elapsed_before_ms := 0
var match_started_ms := 0

func elapsed_ms() -> int:
	return elapsed_before_ms + maxi(0,Time.get_ticks_msec()-match_started_ms)

var won := false
var game_over_reason := ""

# Nur die spielbare Szene pausiert zwischen Regelschritten. Bots und Tests
# können dieselben Regeln synchron ganz ohne Präsentation ausführen.
var paced := false
# Presentation preference only; never changes the underlying rules or journal.
var comic_animations := true
var rapid_attack_slots: Array[int] = []
var _rapid_attack_hero := -1
var _rapid_attack_location := -1
var _rapid_attack_window := false
var _rapid_removed_slot := -1
var waiting := false
var _queue: Array = []
var _staging: Array = []
var _in_step := false
var _processing := false
# Printed placements share one presentation boundary. Resolve them in rule
# order (including nested overflow effects) so saves and bot games stay equal.
var _collecting_placements := false
var _placement_cues: Array[Dictionary] = []


# ================================================================== Setup

func setup(p_db: ContentDB, seed_value: int = 0) -> void:
	db = p_db
	match_started_ms = Time.get_ticks_msec()
	effects = EffectLibrary.new()
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	initial_seed = rng.seed
	scenario = db.scenario
	villain_interval = int(scenario.get("villain_interval", 3))

	# 1) Orte zufaellig waehlen und Startmarker platzieren
	var pool: Array = scenario.get("location_pool", []).duplicate()
	if pool.is_empty():
		pool = db.locations.keys()
	_shuffle(pool)
	var count := mini(int(scenario.get("location_count", 6)), pool.size())
	for i in count:
		var loc := LocationState.from_dict(db.locations[pool[i]], i)
		for t in loc.start_tokens:
			loc.add_token(t)
		locations.append(loc)

	# 2) Schurke + Lebenspunkte je nach Heldenanzahl
	var hero_ids: Array = scenario.get("heroes", [])
	var vdef: Dictionary = db.villains[scenario.get("villain", "")]
	villain = VillainState.from_dict(vdef, hero_ids.size())

	# 3) Bedrohungen mischen, je eine pro Ort
	var threats: Array = []
	for td in vdef.get("threats", []):
		threats.append(ThreatCard.from_dict(td))
	_shuffle(threats)
	for i in locations.size():
		if i < threats.size():
			locations[i].threat = threats[i]

	# 4) Masterplan mischen, Schurke an zufaelligen Ort
	villain.deck.shuffle(rng)
	villain.location = rng.randi_range(0, locations.size() - 1)

	# 5) Helden gegenueber vom Schurken, Decks mischen, Starthand ziehen
	var start_loc := (villain.location + locations.size() / 2) % locations.size()
	for i in hero_ids.size():
		var h := HeroState.from_dict(db.heroes[hero_ids[i]], i)
		h.deck.shuffle(rng)
		h.location = start_loc
		h.draw_cards(int(scenario.get("starting_hand", 3)))
		heroes.append(h)

	# 6) Missionen
	for m in scenario.get("missions", []):
		missions.append({
			"id": str(m.get("id", "")),
			"name": str(m.get("name", "")),
			"counter": str(m.get("counter", "")),
			"slots": int(m.get("slots", 1)),
			"progress": 0,
			"complete": false,
		})

	log_msg("[b]Spielaufbau abgeschlossen.[/b] %s startet in %s." % [villain.name, locations[villain.location].name])

	# Das Spiel beginnt immer mit dem Schurkenzug.
	if training_mode():
		_add_steps([_start_hero_turn])
	else:
		_add_steps([_villain_turn, _start_hero_turn])
	process()


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


# ================================================================== Schritt-Warteschlange

## Beim Schließen der Szene können noch Rückrufe auf diese Partie verweisen.
func abandon() -> void:
	pending.clear()
	_placement_cues.clear()
	_queue.clear()
	_staging.clear()
	_clear_rapid_attacks()


func cue(event: Dictionary) -> void:
	if paced and not presentation.get_connections().is_empty():
		if _collecting_placements:
			_placement_cues.append(event)
			return
		waiting = true
		event["comic"] = comic_animations
		presentation.emit(event)


func resume_presentation() -> void:
	if not waiting:
		return
	waiting = false
	process()
	_drain_rapid_attacks()


func _add_steps(steps: Array) -> void:
	if _in_step:
		_staging.append_array(steps)
	else:
		_queue.append_array(steps)


func _exec_step(step: Callable) -> void:
	_in_step = true
	_staging = []
	step.call()
	_in_step = false
	if not game_over and not _staging.is_empty():
		_queue = _staging + _queue
		_staging = []


func process() -> void:
	if _processing:
		return
	_processing = true
	while not waiting and not game_over and pending.is_empty() and not _queue.is_empty():
		var step: Callable = _queue.pop_front()
		_exec_step(step)
	if _collecting_placements and (game_over or not pending.is_empty()):
		_publish_placements()
	_processing = false
	changed.emit()


func queue_effects(list: Array, ctx: Dictionary) -> void:
	var steps: Array = []
	for e in list:
		steps.append(effects.execute.bind(self, e, ctx))
	_add_steps(steps)


## Fordert eine Entscheidung an. callback(value) wird nach resolve_choice aufgerufen.
## Bei genau einer Option wird automatisch gewaehlt.
func ask(prompt: String, options: Array, callback: Callable, chooser = null, kind := "option") -> void:
	if options.is_empty():
		return
	if options.size() == 1:
		callback.call(options[0]["value"])
		return
	pending = {"kind": kind, "prompt": prompt, "options": options, "callback": callback, "chooser": chooser}


func resolve_choice(index: int) -> void:
	if waiting or pending.is_empty() or index < 0 or index >= pending["options"].size():
		return
	journal.append({"choice": index})
	var value = pending["options"][index]["value"]
	var cb: Callable = pending["callback"]
	pending = {}
	_exec_step(cb.bind(value))
	process()


func is_busy() -> bool:
	return waiting or not pending.is_empty() or not _queue.is_empty() or game_over


# ================================================================== Abfragen

func active_hero() -> HeroState:
	return heroes[current_hero] if current_hero < heroes.size() else null


func neighbors(i: int) -> Array:
	var n := locations.size()
	return [(i - 1 + n) % n, (i + 1) % n]


func is_adjacent(a: int, b: int) -> bool:
	return neighbors(a).has(b)


func effective_villain_interval() -> int:
	return villain_interval + villain_delay


func can_damage_villain() -> bool:
	if not villain_damageable:
		return false
	for loc in locations:
		if villain.protected_by_location_crises and crisis_tokens.has(loc):
			return false
		if loc.has_passive("villain_invulnerable"):
			return false
	return true


func previous_hero_entry(before_index: int) -> Dictionary:
	for i in range(before_index - 1, -1, -1):
		if storyline[i]["type"] == "hero":
			return storyline[i]
	return {}


func heroes_at(loc_index: int) -> Array:
	var r: Array = []
	for h in heroes:
		if h.location == loc_index:
			r.append(h)
	return r


# ================================================================== Protokoll / Spielende

func log_msg(text: String) -> void:
	log_lines.append(text)
	log_added.emit(text)


func _lose(reason: String) -> void:
	if game_over:
		return
	game_over = true
	won = false
	game_over_reason = reason
	phase = Phase.GAME_OVER
	_queue.clear()
	pending = {}
	log_msg("[color=#ff6666][b]NIEDERLAGE:[/b] %s[/color]" % reason)
	game_ended.emit(false, reason)


func _win(reason: String) -> void:
	if game_over:
		return
	game_over = true
	won = true
	game_over_reason = reason
	phase = Phase.GAME_OVER
	_queue.clear()
	pending = {}
	log_msg("[color=#66ff88][b]SIEG:[/b] %s[/color]" % reason)
	game_ended.emit(true, reason)


# ================================================================== Schurkenzug

func _villain_turn() -> void:
	phase = Phase.VILLAIN
	hero_cards_since_villain = 0
	villain_delay = 0
	var card: MasterPlanCard = villain.deck.draw()
	if card == null:
		_lose("%s muss eine Masterplan-Karte ziehen, aber das Deck ist leer." % villain.name)
		return
	turn_started.emit(villain.id, villain.name)
	storyline.append({"type": "villain", "card": card})
	log_msg("[color=#ff8a80][b]Schurkenzug:[/b] %s spielt \"%s\".[/color]" % [villain.name, card.name])
	villain_card_played.emit(card)
	cue({"kind":"reveal","card":card})
	_add_steps([
		_villain_move.bind(card),
		_villain_bam.bind(card),
		_villain_spawn.bind(card),
		_villain_special.bind(card),
	])


func _villain_move(card: MasterPlanCard) -> void:
	var n := locations.size()
	var origin := villain.location
	var movement := card.move
	if skip_villain_move:
		skip_villain_move = false
		movement = 0
		log_msg("  Toony Web verhindert die Schurkenbewegung.")
	villain.location = ((villain.location + movement * card.direction) % n + n) % n
	var loc: LocationState = locations[villain.location]
	cue({"kind":"move","from":origin,"steps":movement,"direction":card.direction})
	if movement > 0:
		log_msg("  %s bewegt sich %d Ort(e) nach %s." % [villain.name, movement, loc.name])
	else:
		log_msg("  %s bleibt in %s." % [villain.name, loc.name])
	# Bedrohung mit "Schurke kommt an" am Zielort ausloesen (auch bei Bewegung 0)
	if loc.has_active_threat() and loc.threat.trigger == "villain_arrives":
		log_msg("  Bedrohung \"%s\" wird ausgelöst." % loc.threat.name)
		_add_steps([_trigger_threat.bind(loc)])


func _villain_bam(card: MasterPlanCard) -> void:
	if card.bam:
		trigger_bam(true)


func trigger_bam(include_threats: bool) -> void:
	log_msg("  [color=#ffd54f][b]BAM![/b][/color] %s" % villain.bam_text)
	cue({"kind":"bam","message":villain.bam_text,"printed":include_threats})
	queue_effects(villain.bam_effects, {"location": villain.location})
	if include_threats:
		for loc in locations:
			if loc.has_active_threat() and loc.threat.trigger == "bam":
				log_msg("  BAM! auf Bedrohung \"%s\" (%s)." % [loc.threat.name, loc.name])
				_add_steps([_trigger_threat.bind(loc)])


func _trigger_threat(loc: LocationState) -> void:
	if not loc.has_active_threat():
		return
	var t := loc.threat
	cue({"kind":"effect","title":t.name,"location":loc.index,"message":t.text,"art":t.art,"trigger":t.trigger})
	var context := {"location": loc.index, "threat": t}
	if t.trigger == "hero_starts":
		context.hero = active_hero()
	queue_effects(t.effects, context)


func _villain_spawn(card: MasterPlanCard) -> void:
	var n := locations.size()
	var offsets := {"left": -1, "center": 0, "right": 1}
	var steps := []
	# Im Uhrzeigersinn: links-Nachbar, Schurkenort, rechts-Nachbar; jeweils erst Handlanger, dann Zivilisten.
	for key in MasterPlanCard.SPAWN_KEYS:
		var toks: Array = card.spawn.get(key, [])
		if toks.is_empty():
			continue
		var li: int = (villain.location + int(offsets[key]) + n) % n
		for t in [Sym.THUG, Sym.CIVILIAN]:
			for i in toks.count(t):
				steps.append(place_token.bind(li, t, key))
	if paced and not steps.is_empty():
		_collecting_placements = true
		steps.append(_publish_placements)
	_add_steps(steps)


func _publish_placements() -> void:
	_collecting_placements = false
	for event in _placement_cues:
		cue(event)
	_placement_cues.clear()


func _villain_special(card: MasterPlanCard) -> void:
	if card.special_effects.is_empty():
		return
	cue({"kind":"effect","title":card.name,"location":villain.location,"message":card.special_text,"art":card.art,"trigger":"special"})
	log_msg("  Spezialeffekt: %s" % card.special_text)
	queue_effects(card.special_effects, {"location": villain.location})


func place_token(loc_index: int, token: String, spawn_key := "") -> void:
	if game_over:
		return
	var origin := loc_index
	if villain.overflow_clockwise:
		for step in locations.size():
			if locations[loc_index].free_slots() > 0:
				break
			loc_index = (loc_index + 1) % locations.size()
	if origin != loc_index:
		log_msg("  Überlauf in %s → %s." % [locations[origin].name, locations[loc_index].name])
	var loc: LocationState = locations[loc_index]
	if loc.add_token(token):
		cue({"kind":"drop","location":loc_index,"origin":origin,"slot":loc.tokens.size()-1,"token":token,"spawn_key":spawn_key})
		log_msg("  +1 %s in %s." % [Sym.label(token), loc.name])
		if villain.full_board_loss and locations.all(func(l): return l.free_slots() == 0):
			_lose("Alle Orte sind vollständig belegt.")
	else:
		log_msg("  [color=#ffab40]Überlauf in %s![/color] %s" % [loc.name, villain.overflow_text])
		cue({"kind":"overflow", "location":loc_index, "token":token, "message":villain.overflow_text, "spawn_key":spawn_key, "origin":origin})
		queue_effects(villain.overflow_effects, {"location": loc_index})


func add_crisis(target, amount := 1) -> void:
	if target != null and amount > 0:
		crisis_tokens[target] = int(crisis_tokens.get(target, 0)) + amount
		log_msg("  %s erhält %d Krisenmarker." % [target.name, amount])
		if target is LocationState or target is HeroState:
			cue({"kind":"crisis", "title":target.name, "amount":amount, "target":target, "total":crisis_tokens[target],
				"location":target.index if target is LocationState else target.location})


func remove_crisis(target) -> void:
	if int(crisis_tokens.get(target, 0)) > 1:
		crisis_tokens[target] -= 1
	else:
		crisis_tokens.erase(target)


func advance_plot(amount: int) -> void:
	if villain.plot_max <= 0 or game_over or amount <= 0:
		return
	var previous := villain.plot_value
	villain.plot_value = mini(villain.plot_max, previous + amount)
	cue({"kind":"plot", "from":previous, "to":villain.plot_value})
	log_msg("  %s-Leiste: %d/%d" % [villain.plot_name, villain.plot_value, villain.plot_max])
	if villain.plot_value >= villain.plot_max:
		_lose("%s hat seinen Plan vollendet (%s-Leiste voll)." % [villain.name, villain.plot_name])


# ================================================================== Heldenzug

func _start_hero_turn() -> void:
	var h := active_hero()
	turn = {}
	if training_mode() and h.hand.is_empty() and h.deck.is_empty():
		var fresh := HeroState.from_dict(db.heroes[h.id], h.index)
		h.deck = fresh.deck
		h.draw_cards(3)
	if h.hand.is_empty() and h.deck.is_empty():
		_lose("%s beginnt den Zug ohne Karten in Hand und Deck." % h.name)
		return
	turn_started.emit(h.id, h.name)
	h.invulnerable = false
	h.protect_last_card = false
	log_msg("[color=#%s][b]Zug von %s[/b][/color]" % [h.color.to_html(false), h.name])
	# 1. Karte ziehen
	var hand_before_draw := h.hand.duplicate()
	if h.ko:
		h.ko = false
		var target := int(scenario.get("ko_draw", 4))
		var n := h.draw_cards(maxi(0, target - h.hand.size()))
		log_msg("  %s steht wieder auf und zieht %d Karte(n)." % [h.name, n])
	elif locations[h.location].has_passive("no_draw_here"):
		log_msg("  %s kann wegen \"%s\" keine Karte ziehen." % [h.name, locations[h.location].threat.name])
	else:
		if h.draw_cards(1) == 0:
			log_msg("  Deck leer - keine Karte gezogen.")
	if h.hand.is_empty():
		log_msg("  %s hat keine Karte zum Spielen." % h.name)
		_add_steps([_finish_hero_turn.bind(false)])
		return
	turn["drawn_cards"] = h.hand.filter(func(card): return not hand_before_draw.has(card))
	phase = Phase.HERO_PLAY
	var loc: LocationState = locations[h.location]
	if loc.has_active_threat() and loc.threat.trigger == "hero_starts":
		_add_steps([_trigger_threat.bind(loc)])


func _play_card(index: int) -> void:
	var h := active_hero()
	var card: HeroCard = h.hand.pop_at(index)
	storyline.append({"type": "hero", "card": card, "hero": h})
	var pool := {Sym.MOVE: 0, Sym.ATTACK: 0, Sym.HEROIC: 0, Sym.WILD: 0}
	for s in card.symbols:
		pool[s] = int(pool.get(s, 0)) + 1
	var prev := previous_hero_entry(storyline.size() - 1)
	var shared := ""
	if not prev.is_empty():
		for s in prev["card"].symbols:
			pool[s] = int(pool.get(s, 0)) + 1
		shared = " + Symbole von \"%s\" (%s)" % [prev["card"].name, Sym.list_text(prev["card"].symbols)]
	turn = {"hero": h, "card": card, "pool": pool, "spent": {}, "pool_spent": {}, "special_used": not card.has_special()}
	phase = Phase.HERO_ACTIONS
	if locations[h.location].has_passive("ignore_symbol"):
		var options := []
		for sym in Sym.ALL:
			if pool[sym] > 0:
				options.append({"value":sym,"label":Sym.label(sym)})
		ask("Ultron Virus · Welches Symbol ignorierst du?",options,func(sym):
			pool[sym] -= 1
			turn.pool_spent[sym] = int(turn.pool_spent.get(sym, 0)) + 1,h)
	log_msg("  %s spielt \"%s\" (%s)%s." % [h.name, card.name, Sym.list_text(card.symbols), shared])


## Joker bleiben ein gemeinsamer Vorrat. Sie zählen bei der Reichweite mit,
## im Tableau aber nur einmal. Erhaltene Marker sind sofort einsetzbar.
func remaining(sym: String) -> int:
	if phase != Phase.HERO_ACTIONS:
		return 0
	return int(turn.pool.get(sym, 0)) + int(active_hero().tokens.get(sym, 0)) * (2 if turn.get("double_tokens", false) else 1)


func _pool_has(sym: String) -> bool:
	return remaining(sym) + remaining(Sym.WILD) > 0


## Jeder verlassene Ort zählt. Eine Falle kann die längere Route billiger machen.
func move_targets() -> Dictionary:
	var targets := {}
	if is_busy() or phase != Phase.HERO_ACTIONS:
		return targets
	var budget := remaining(Sym.MOVE) + remaining(Sym.WILD)
	for direction in [-1, 1]:
		var index := active_hero().location
		var cost := 0
		for step in locations.size() - 1:
			cost += 2 if locations[index].has_passive("entangling_trap") else 1
			if cost > budget:
				break
			index = posmod(index + direction, locations.size())
			targets[index] = mini(cost, int(targets.get(index, cost)))
	return targets


func _can_clear_crisis(loc: LocationState, symbol: String) -> bool:
	return villain.protected_by_location_crises and loc.tokens.is_empty() \
		and crisis_tokens.has(loc) and symbol in [Sym.ATTACK, Sym.HEROIC] and _pool_has(symbol)


func _person_cost(loc: LocationState, token: String) -> int:
	return 2 if loc.has_passive("elite_thugs" if token == Sym.THUG else "explosive_trap") else 1


func _can_remove(loc: LocationState, token: String, sym: String) -> bool:
	return loc.count(token) > 0 and remaining(sym) + remaining(Sym.WILD) >= _person_cost(loc, token)


## Kartensymbol vor Joker, erst danach gespeicherte Aktionsmarker verbrauchen.
func _pay(sym: String, prefer_wild := false) -> String:
	# Über das Joker-Menü kann ein Spieler ein konkretes Symbol aufheben.
	if prefer_wild and remaining(Sym.WILD) > 0:
		sym = Sym.WILD
	for source in [turn.pool, active_hero().tokens]:
		for key in [sym, Sym.WILD]:
			if int(source.get(key, 0)) <= 0:
				continue
			source[key] -= 1
			turn.spent[key] = int(turn.spent.get(key, 0)) + 1
			if is_same(source, turn.pool):
				turn.pool_spent[key] = int(turn.pool_spent.get(key, 0)) + 1
				return " (Joker)" if key == Sym.WILD else ""
			var token_spent: Dictionary = turn.get("token_spent", {})
			token_spent[key] = int(token_spent.get(key, 0)) + 1
			turn["token_spent"] = token_spent
			if turn.get("gamora_bonus", false) and key in [Sym.ATTACK, Sym.WILD]:
				turn.pool[Sym.ATTACK] += 1
			if turn.get("double_tokens", false):
				turn.pool[key] = int(turn.pool.get(key, 0)) + 1
			return " (Joker-Marker)" if key == Sym.WILD else " (Marker)"
	return ""


func _finish_hero_turn(played: bool) -> void:
	var h := active_hero()
	if played and turn.get("toony_web", false) and h.location == villain.location:
		skip_villain_move = true
		log_msg("  Toony Web verhindert die nächste Schurkenbewegung.")
	# Wer seine letzte Karte gespielt hat, fuehrt den Zug komplett aus und ist dann K.O.
	if played and h.hand.is_empty() and not h.ko:
		_knock_out(h)
	turn = {}
	if played:
		hero_cards_since_villain += 1
	current_hero = (current_hero + 1) % heroes.size()
	if not training_mode() and hero_cards_since_villain >= effective_villain_interval():
		_add_steps([_villain_turn])
	_add_steps([_start_hero_turn])


# ================================================================== Spieleraktionen

## A special action must have a legal target and must not silently disappear.
func special_unavailable_reason() -> String:
	if phase != Phase.HERO_ACTIONS or turn.is_empty() or turn.get("special_used", true):
		return "Keine ungenutzte Spezialfähigkeit."
	var card: HeroCard = turn.card
	if card.id == "ant_man_12" and not turn.spent.is_empty():
		return "Quantum Leap muss vor dem Verbrauch von Aktionssymbolen gespielt werden."
	return HeroEffects.unavailable_reason(self, card, active_hero())


## Liste aller gerade erlaubten Aktionen (fuer UI-Buttons, KI oder Netzwerk).
func get_actions() -> Array:
	var actions: Array = []
	if is_busy():
		return actions
	var h := active_hero()
	if h == null:
		return actions
	var loc: LocationState = locations[h.location]
	if phase == Phase.HERO_PLAY:
		for i in h.hand.size():
			actions.append({"kind": "play", "index": i, "label": "Spielen: " + h.hand[i].name})
		return actions
	if phase != Phase.HERO_ACTIONS:
		return actions

	var targets := move_targets()
	for n in targets:
		actions.append({"kind": "move", "to": n, "cost": targets[n], "label": "Nach %s" % locations[n].name})
	if _pool_has(Sym.ATTACK):
		if _can_remove(loc, Sym.THUG, Sym.ATTACK):
			actions.append({"kind":"attack_thug", "cost":_person_cost(loc, Sym.THUG), "label":"Angriff · Handlanger besiegen"})
		if villain.location == h.location and can_damage_villain():
			actions.append({"kind": "attack_villain", "label": "Angriff: %s 1 Schaden" % villain.name})
	if _can_remove(loc, Sym.CIVILIAN, Sym.HEROIC):
		actions.append({"kind":"rescue", "cost":_person_cost(loc, Sym.CIVILIAN), "label":"Heldentat · Zivilist retten"})
	for sym in [Sym.ATTACK, Sym.HEROIC]:
		if _can_clear_crisis(loc, sym):
			actions.append({"kind":"clear_crisis", "symbol":sym, "label":"Krise entfernen · " + Sym.label(sym)})
	if loc.has_active_threat():
		for s in Sym.ACTIONS:
			if loc.threat.needs(s) and _pool_has(s):
				var lbl := "%s: Bedrohung \"%s\"" % [Sym.label(s), loc.threat.name]
				if loc.threat.henchman:
					lbl = "Angriff: Scherge \"%s\" 1 Schaden" % loc.threat.name
				actions.append({"kind": "threat", "symbol": s, "label": lbl})
	if special_unavailable_reason().is_empty():
		actions.append({"kind": "special", "label": "Spezial · " + turn["card"].special_text})
	if LocationEffects.available(self, loc, h):
		actions.append({"kind": "end_turn", "use_location": true, "label": "Zugende · " + loc.end_of_turn_text})
	actions.append({"kind": "end_turn", "use_location": false, "label": "Zug beenden"})
	return actions


func perform(action: Dictionary) -> void:
	if is_busy():
		return
	if action.get("kind") != "attack_thug" or phase != Phase.HERO_ACTIONS or active_hero() == null:
		_clear_rapid_attacks()
	else:
		_rapid_attack_hero = active_hero().index
		_rapid_attack_location = active_hero().location
		_rapid_attack_window = true
	journal.append({"action": action.duplicate(true)})
	_exec_step(_do_action.bind(action))
	process()


func _clear_rapid_attacks() -> void:
	rapid_attack_slots.clear()
	_rapid_attack_hero = -1
	_rapid_attack_location = -1
	_rapid_attack_window = false
	_rapid_removed_slot = -1


func can_queue_rapid_attack(slot: int) -> bool:
	if not waiting or not _rapid_attack_window or game_over or not pending.is_empty() or not _queue.is_empty():
		return false
	if phase != Phase.HERO_ACTIONS or active_hero() == null:
		return false
	var h := active_hero()
	if h.index != _rapid_attack_hero or h.location != _rapid_attack_location:
		return false
	var loc: LocationState = locations[h.location]
	if slot < 0 or slot >= loc.tokens.size() or loc.tokens[slot] != Sym.THUG or slot in rapid_attack_slots:
		return false
	var cost := _person_cost(loc, Sym.THUG)
	return remaining(Sym.ATTACK) + remaining(Sym.WILD) >= cost * (rapid_attack_slots.size() + 1)


func queue_rapid_attack_from_previous_slot(slot: int) -> bool:
	# The previous marker row may have compacted since the player aimed.
	if _rapid_removed_slot < 0 or slot <= _rapid_removed_slot:
		return false
	return queue_rapid_attack(slot - 1)


func queue_rapid_attack(slot: int) -> bool:
	if not can_queue_rapid_attack(slot):
		return false
	rapid_attack_slots.append(slot)
	return true


## Keep the rules serialized; only inputs are buffered during the animation.
## Re-index the remaining targets when the compact token array loses a slot.
func _drain_rapid_attacks() -> void:
	if waiting or not pending.is_empty() or not _queue.is_empty() or game_over:
		_clear_rapid_attacks()
		return
	while not rapid_attack_slots.is_empty():
		if phase != Phase.HERO_ACTIONS or active_hero() == null or active_hero().index != _rapid_attack_hero or active_hero().location != _rapid_attack_location:
			break
		var slot: int = rapid_attack_slots.pop_front()
		var loc: LocationState = locations[_rapid_attack_location]
		if slot < 0 or slot >= loc.tokens.size() or loc.tokens[slot] != Sym.THUG or not _can_remove(loc, Sym.THUG, Sym.ATTACK):
			break
		for i in rapid_attack_slots.size():
			if rapid_attack_slots[i] > slot:
				rapid_attack_slots[i] -= 1
		perform({"kind":"attack_thug", "slot":slot})
		if waiting:
			return
		if is_busy():
			break
	_clear_rapid_attacks()


func _do_action(a: Dictionary) -> void:
	var h := active_hero()
	if phase != Phase.HERO_ACTIONS and a.get("kind") != "play":
		return
	var wild := bool(a.get("use_wild", false))
	match str(a.get("kind", "")):
		"play":
			if phase == Phase.HERO_PLAY and int(a.index) >= 0 and int(a.index) < h.hand.size():
				_play_card(int(a["index"]))
		"move":
			var target := int(a.get("to", -1))
			var cost := int(move_targets().get(target, 0))
			if cost > 0:
				var src := ""
				for step in cost:
					src += _pay(Sym.MOVE, wild)
				move_hero(h, target, src)
		"attack_thug", "rescue":
			var loc: LocationState = locations[h.location]
			var token := Sym.THUG if a.kind == "attack_thug" else Sym.CIVILIAN
			var symbol := Sym.ATTACK if token == Sym.THUG else Sym.HEROIC
			var slot := int(a.get("slot", loc.tokens.find(token)))
			if slot >= 0 and _can_remove(loc, token, symbol) and loc.remove_token(token, slot):
				var cost := _person_cost(loc, token)
				var src := ""
				for step in cost:
					src += _pay(symbol, wild and step == 0)
				log_msg("  %d × %s%s" % [cost, Sym.label(symbol), src])
				if token == Sym.THUG:
					_rapid_removed_slot = slot
					if comic_animations:
						cue({"kind":"thug_hit","location":h.location,"slot":slot,"hero":h.index})
					_record_defeat_thug(h.location, slot)
				else:
					_record_rescue_civilian(h.location, slot)
		"clear_crisis":
			var loc: LocationState = locations[h.location]
			var symbol := str(a.get("symbol", ""))
			if _can_clear_crisis(loc, symbol):
				var source := _pay(symbol, wild)
				remove_crisis(loc)
				log_msg("  %s%s entfernt 1 Krise in %s." % [Sym.label(symbol), source, loc.name])
		"attack_villain":
			if _pool_has(Sym.ATTACK) and villain.location == h.location and can_damage_villain():
				log_msg("  Angriff%s:" % _pay(Sym.ATTACK, wild))
				damage_villain(1)
		"threat":
			var s := str(a["symbol"])
			var loc: LocationState = locations[h.location]
			if loc.has_active_threat() and loc.threat.needs(s) and _pool_has(s):
				var src := _pay(s, wild)
				var stamp := int(loc.threat.progress[s])
				for key in loc.threat.requirements:
					if key == s:
						break
					stamp += int(loc.threat.requirements[key])
				var done := contribute_threat(loc, s)
				if comic_animations and not loc.threat.henchman and s == Sym.HEROIC:
					cue({"kind":"heroic_drop","location":loc.index,"stamp":stamp,"cleared":done})
				log_msg("  %s%s auf \"%s\" (%s)." % [Sym.label(s), src, loc.threat.name, loc.threat.progress_text()])
				if done:
					_threat_cleared(loc)
		"special":
			if special_unavailable_reason().is_empty():
				turn["special_used"] = true
				log_msg("  Spezialeffekt: %s" % turn["card"].special_text)
				queue_effects(turn["card"].special_effects, {"hero": h, "location": h.location})
		"end_turn":
			if phase != Phase.HERO_ACTIONS:
				return
			phase = Phase.VILLAIN  # Eingaben sperren, bis der naechste Zug beginnt
			var loc: LocationState = locations[h.location]
			if bool(a.get("use_location", false)) and LocationEffects.available(self, loc, h):
				log_msg("  Ortseffekt %s: %s" % [loc.name, loc.end_of_turn_text])
				queue_effects(loc.end_of_turn_effects, {"hero": h, "location": h.location})
			_add_steps([_finish_hero_turn.bind(true)])


# ================================================================== Regel-Grundoperationen

func move_hero(h: HeroState, to: int, note := "") -> void:
	h.location = to
	log_msg("  %s bewegt sich nach %s%s." % [h.name, locations[to].name, note])


func defeat_thug(loc_index: int) -> void:
	var slot: int = locations[loc_index].tokens.find(Sym.THUG)
	if locations[loc_index].remove_token(Sym.THUG):
		if comic_animations:
			cue({"kind":"thug_hit","location":loc_index,"slot":slot,"hero":-1})
		_record_defeat_thug(loc_index, slot)


func _record_defeat_thug(loc_index: int, slot: int) -> void:
	defeated_total += 1
	if not comic_animations:
		cue({"kind":"punch"})
	log_msg("  Handlanger in %s besiegt." % locations[loc_index].name)
	_mission_progress(Sym.THUG,loc_index,slot)


func rescue_civilian(loc_index: int) -> void:
	var slot: int = locations[loc_index].tokens.find(Sym.CIVILIAN)
	if locations[loc_index].remove_token(Sym.CIVILIAN):
		_record_rescue_civilian(loc_index, slot)


func _record_rescue_civilian(loc_index: int, slot: int) -> void:
	rescued_total += 1
	log_msg("  Zivilist in %s gerettet." % locations[loc_index].name)
	# After the ninth rescue there is no longer a destination on the dashboard.
	if not _mission_progress(Sym.CIVILIAN,loc_index,slot) and comic_animations:
		cue({"kind":"rescue","location":loc_index,"slot":slot})


## Both paid attacks and card effects pass through here. Snapshot each hit
## before a multi-hit special can reduce the same henchman to zero.
func contribute_threat(loc: LocationState, symbol: String) -> bool:
	if not loc.has_active_threat() or not loc.threat.needs(symbol):
		return false
	var done := loc.threat.contribute(symbol)
	if not comic_animations and loc.threat.henchman and symbol == Sym.ATTACK:
		cue({"kind":"punch"})
	if comic_animations and loc.threat.henchman and symbol == Sym.ATTACK:
		var hero := active_hero()
		cue({"kind":"henchman_hit","location":loc.index,"health":loc.threat.remaining_health(),
			"hero":hero.index if hero and hero.location == loc.index else -1,"cleared":done})
	return done


func _threat_cleared(loc: LocationState) -> void:
	crisis_tokens.erase(loc.threat)
	log_msg("  [color=#81c784]Bedrohung \"%s\" beseitigt! Ortseffekt von %s ist frei.[/color]" % [loc.threat.name, loc.name])
	_mission_progress("threat",loc.index,-1)


func damage_villain(amount: int) -> void:
	cue({"kind":"damage","actor":villain,"amount":amount})
	villain.health = maxi(0, villain.health - amount)
	log_msg("  %s erleidet %d Schaden (%d/%d)." % [villain.name, amount, villain.health, villain.max_health])
	if villain.health <= 0:
		_win("%s wurde besiegt!" % villain.name)


func _mission_progress(counter: String, location: int, slot: int) -> bool:
	for m in missions:
		if m["counter"] == counter and not m["complete"]:
			m["progress"] += 1
			cue({"kind":"transfer","token":counter,"location":location,"slot":slot,"progress":m.progress,"total":m.slots})
			if m["progress"] >= m["slots"]:
				m["complete"] = true
				missions_completed += 1
				log_msg("[color=#81c784][b]Mission erfuellt: %s![/b][/color]" % m["name"])
				var rewards: Array = scenario.get("mission_rewards", [])
				var idx := missions_completed - 1
				if idx < rewards.size():
					log_msg("  " + str(rewards[idx].get("text", "")))
					queue_effects(rewards[idx].get("effects", []), {})
			return true
	return false


## Schaden an einem Helden: pro Schaden 1 Handkarte unter das eigene Deck.
func damage_hero(h: HeroState, amount: int) -> void:
	if h.ko:
		return
	if h.invulnerable:
		log_msg("  %s ist unverwundbar." % h.name)
		return
	if h.protect_last_card:
		amount = mini(amount, maxi(0, h.hand.size() - 1))
		if amount <= 0:
			log_msg("  Toony Essence schützt die letzte Handkarte.")
			return
	cue({"kind":"damage","actor":h,"amount":amount})
	log_msg("  %s erleidet %d Schaden." % [h.name, amount])
	var steps: Array = []
	for i in amount:
		steps.append(_discard_for_damage.bind(h))
	_add_steps(steps)


func _discard_for_damage(h: HeroState) -> void:
	if h.ko or h.hand.is_empty() or (h.protect_last_card and h.hand.size() == 1):
		return
	var options: Array = []
	for i in h.hand.size():
		options.append({"label": h.hand[i].name, "value": i, "card_index": i})
	ask("%s erleidet Schaden. Wähle eine Handkarte zum Abwerfen." % h.name, options, _discard_card.bind(h), h, "discard")


func _discard_card(index: int, h: HeroState) -> void:
	var card: HeroCard = h.hand.pop_at(index)
	h.deck.put_bottom(card)
	log_msg("  %s legt \"%s\" unter das Deck." % [h.name, card.name])
	if h.hand.is_empty():
		_knock_out(h)


func _knock_out(h: HeroState) -> void:
	h.ko = true
	log_msg("  [color=#ff6666][b]%s ist K.O.![/b][/color]" % h.name)
	trigger_bam(false)



# ================================================================== Training
func training_mode() -> bool:
	return bool(scenario.get("training", false))


func training_command(command: Dictionary) -> void:
	if not training_mode() or is_busy():
		return
	journal.append({"training": command.duplicate(true)})
	_exec_step(_do_training.bind(command))
	process()


func _do_training(command: Dictionary) -> void:
	var idx := clampi(int(command.get("hero", current_hero)), 0, heroes.size() - 1)
	var pos := clampi(int(command.get("location", 0)), 0, locations.size() - 1)
	var hero: HeroState = heroes[idx]
	var loc: LocationState = locations[pos]
	var kind := str(command.get("kind", ""))
	match kind:
		"hero":
			current_hero = idx
			hero.ko = false
			turn = {}
			phase = Phase.HERO_PLAY
			if hero.hand.is_empty():
				var fresh := HeroState.from_dict(db.heroes[hero.id], idx)
				hero.deck = fresh.deck
				hero.draw_cards(3)
			turn_started.emit(hero.id, hero.name)
		"card":
			var fresh := HeroState.from_dict(db.heroes[hero.id], idx)
			var card_index := int(command.get("card", -1))
			if card_index < 0 or card_index >= fresh.deck.size():
				return
			var card: HeroCard = fresh.deck.cards[card_index]
			var hand_idx := _training_card_index(hero.hand, card.id)
			if hand_idx < 0:
				var deck_idx := _training_card_index(hero.deck.cards, card.id)
				hero.hand.append(hero.deck.cards.pop_at(deck_idx) if deck_idx >= 0 else card)
				hand_idx = hero.hand.size() - 1
			current_hero = idx
			hero.ko = false
			turn = {}
			phase = Phase.HERO_PLAY
			_play_card(hand_idx)
		"move_hero":
			hero.location = pos
		"move_villain":
			villain.location = pos
		"add_thug":
			loc.add_token(Sym.THUG)
		"add_civilian":
			loc.add_token(Sym.CIVILIAN)
		"remove_thug":
			loc.remove_token(Sym.THUG)
		"remove_civilian":
			loc.remove_token(Sym.CIVILIAN)
		"wild":
			hero.tokens[Sym.WILD] = int(hero.tokens.get(Sym.WILD, 0)) + 1
		"clear_tokens":
			for key in hero.tokens:
				hero.tokens[key] = 0
		"health_up":
			villain.health = mini(villain.health + 1, villain.max_health)
		"health_down":
			villain.health = maxi(villain.health - 1, 1)
		"threat":
			var definitions: Array = db.villains[villain.id].get("threats", [])
			var n := int(command.get("threat", -1))
			if n >= 0 and n < definitions.size():
				if loc.threat != null:
					crisis_tokens.erase(loc.threat)
				loc.threat = ThreatCard.from_dict(definitions[n])
		"clear_threat":
			if loc.threat != null:
				crisis_tokens.erase(loc.threat)
				loc.threat.cleared = true
		"unlock_villain":
			villain_damageable = true
		"repeat_special":
			if phase == Phase.HERO_ACTIONS and not turn.is_empty() and turn.card.has_special():
				turn.special_used = false
		"bam":
			trigger_bam(true)
	log_msg("[color=#9edbff]Training: %s · %s[/color]" % [kind, loc.name])


func _training_card_index(cards: Array, id: String) -> int:
	for i in cards.size():
		if cards[i].id == id:
			return i
	return -1
