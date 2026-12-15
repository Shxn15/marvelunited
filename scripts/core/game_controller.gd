class_name GameController
extends RefCounted

const VillainRules := preload("res://scripts/core/villain_rules.gd")
const VillainPlan := preload("res://scripts/core/villain_plan.gd")
const ActionRules := preload("res://scripts/core/action_rules.gd")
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
var gauntlet := preload("res://scripts/core/gauntlet.gd").new()
var storyline: Array = []   # {"type": "hero"/"villain", "card": ..., "hero": HeroState}
var missions: Array = []    # {"id","name","counter","slots","progress","complete"}
var missions_completed := 0
# Krisen gehören zum jeweiligen Spielobjekt und belegen keine Personenplätze.
var crisis_tokens: Dictionary = {}
var villain_interval := 3
var villain_delay := 0
var skip_villain_move := false
var skip_next_plan := false
var plan_luck_hero: HeroState
var next_spawn_guard: HeroState
var plan_spawn_guard: HeroState
var next_psionic_field := false
var next_bam_cancel := false
var plan_bam_cancel := false
var plan_psionic_field := false
var psionic_protected: Array = []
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
		pool = preload("res://scripts/core/location_pool.gd").enabled_ids(db, [])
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

	VillainRules.setup(self, threats, start_loc)
	gauntlet.setup(self)
	var start_name: String = locations[villain.location].name if villain.in_play else "der Brettmitte"
	log_msg("[b]Spielaufbau abgeschlossen.[/b] %s startet in %s." % [villain.name, start_name])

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
	# A terminal choice can have staged more effects in the same step.
	# Drop their bound references even if the remaining queue was cancelled.
	_staging = []


func process() -> void:
	if _processing:
		return
	_processing = true
	while not waiting and not game_over and pending.is_empty():
		if not _queue.is_empty():
			var step: Callable = _queue.pop_front()
			_exec_step(step)
		elif phase in [Phase.HERO_PLAY, Phase.HERO_ACTIONS] and active_hero().ko:
			# Reflected damage and extra plans can end the acting hero's turn.
			var played := phase == Phase.HERO_ACTIONS
			phase = Phase.VILLAIN
			_exec_step(_finish_hero_turn.bind(played))
		else:
			break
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
	return [VillainPlan.wrap_location(i - 1, n), VillainPlan.wrap_location(i + 1, n)]


func is_adjacent(a: int, b: int) -> bool:
	return neighbors(a).has(b)


func effective_villain_interval() -> int:
	return villain_interval + villain_delay


func can_damage_villain() -> bool:
	return VillainPlan.can_take_damage(villain_damageable, villain, locations, crisis_tokens) \
		and (villain.health > 1 or not has_threat_rule("no_win"))


func has_threat_rule(rule: String) -> bool:
	return locations.any(func(l): return l.has_passive(rule))


func can_hit_henchman(loc: LocationState) -> bool:
	return loc.has_active_threat() and loc.threat.henchman and not has_threat_rule("protect_henchmen")


static func story_symbols(entry: Dictionary) -> Array:
	if entry.is_empty() or entry.get("facedown", false):
		return []
	var symbols: Array = entry.card.symbols.duplicate()
	for sym in entry.get("covered", []):
		symbols.erase(sym)
	return symbols


func previous_hero_entry(before_index: int) -> Dictionary:
	return ActionRules.previous_hero_entry(storyline, before_index)


func heroes_at(loc_index: int) -> Array:
	return ActionRules.heroes_at(heroes, loc_index)


# ================================================================== Protokoll / Spielende

func log_msg(text: String) -> void:
	log_lines.append(text)
	log_added.emit(text)


func _lose(reason: String) -> void:
	if game_over:
		return
	game_over = true
	won = false
	reason = gauntlet.finish(self, false, reason)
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
	hero_cards_since_villain = 0
	villain_delay = 0
	_play_plan()


func _draw_plan() -> MasterPlanCard:
	var card: MasterPlanCard = villain.deck.draw()
	if card == null:
		_lose("%s muss eine Masterplan-Karte ziehen, aber das Deck ist leer." % villain.name)
	return card


func _claim_marker(retry: Callable) -> bool:
	if not gauntlet.next_marker(villain.deck):
		return false
	var marker: MasterPlanCard = villain.deck.draw()
	gauntlet.take(self, marker.id)
	if gauntlet.stones.size() >= 6:
		_lose("Alle sechs Infinity-Steine sind in Thanos’ Hand.")
	else:
		_add_steps([retry])
	return true


func blind_plan() -> void:
	if _claim_marker(blind_plan):
		return
	var card := _draw_plan()
	if card == null:
		return
	skip_next_plan = false
	next_spawn_guard = null
	next_psionic_field = false
	next_bam_cancel = false
	storyline.append({"type":"villain", "card":card, "facedown":true})
	log_msg("  Ein Masterplan wird verdeckt angelegt.")
	cue({"kind":"notice", "title":villain.name, "message":"Ein zusätzlicher Masterplan wird verdeckt angelegt."})


func request_plan() -> void:
	# Finish all steps of the current card before resolving any extra cards.
	log_msg("  %s spielt einen zusätzlichen Masterplan." % villain.name)
	if villain.resolving:
		villain.extra_plans += 1
	elif phase in [Phase.HERO_PLAY, Phase.HERO_ACTIONS]:
		_add_steps([_play_plan, _restore_turn.bind(phase)])
	else:
		_add_steps([_play_plan])


func _restore_turn(previous: Phase) -> void:
	phase = previous
	if not active_hero().ko:
		turn_started.emit(active_hero().id, active_hero().name)


func _play_plan() -> void:
	phase = Phase.VILLAIN
	if _claim_marker(_play_plan):
		return
	var card := _draw_plan()
	if card == null:
		return
	if skip_next_plan:
		skip_next_plan = false
		next_spawn_guard = null
		next_psionic_field = false
		next_bam_cancel = false
		turn_started.emit(villain.id, villain.name)
		storyline.append({"type":"villain", "card":card, "facedown":true})
		log_msg("  Avatar of Life · Masterplan verdeckt, ohne Effekt.")
		cue({"kind":"notice", "title":"Avatar of Life", "message":"Der Masterplan wird verdeckt gespielt."})
		_add_steps([_end_plan])
		return
	if plan_luck_hero != null:
		var chooser := plan_luck_hero
		plan_luck_hero = null
		var has_replacement: bool = villain.deck.cards.any(func(c): return not gauntlet.marker(c))
		if has_replacement:
			var choose := func(replace: bool):
				if replace:
					villain.deck.put_bottom(card)
					_add_steps([_play_plan])
				else:
					_resolve_revealed_plan(card)
			ask("Black Cat · " + card.describe(), [{"label":"Masterplan behalten","value":false,"art":card.art},{"label":"Unter das Deck legen und neu ziehen","value":true,"art":card.art}], choose, chooser, "masterplan")
			return
	_resolve_revealed_plan(card)


func _resolve_revealed_plan(card: MasterPlanCard) -> void:
	plan_spawn_guard = next_spawn_guard
	next_spawn_guard = null
	plan_psionic_field = next_psionic_field
	next_psionic_field = false
	plan_bam_cancel = next_bam_cancel
	next_bam_cancel = false
	psionic_protected.clear()
	villain.resolving = true
	turn_started.emit(villain.id, villain.name)
	storyline.append({"type": "villain", "card": card})
	for effect in card.special_effects:
		if effect.op == "goblin_formula":
			villain.health += 1
			villain.max_health += 1
	log_msg("[color=#ff8a80][b]Schurkenzug:[/b] %s spielt \"%s\".[/color]" % [villain.name, card.name])
	villain_card_played.emit(card)
	cue({"kind":"reveal","card":card})
	_add_steps([
		_villain_move.bind(card),
		_villain_bam.bind(card),
		_villain_spawn.bind(card),
		_villain_special.bind(card),
		_end_plan,
	])


func _end_plan() -> void:
	plan_spawn_guard = null
	plan_psionic_field = false
	plan_bam_cancel = false
	psionic_protected.clear()
	villain.resolving = false
	if villain.id == "dormammu" and not _has_normal_plans():
		_win("Dormammus letzter Masterplan ist überstanden.")
	elif villain.extra_plans > 0:
		villain.extra_plans -= 1
		_add_steps([_play_plan])


func _villain_move(card: MasterPlanCard) -> void:
	# A stone has no movement icon, including no "move zero" arrival.
	if card.movement != "stone":
		VillainRules.move(self, card)


func _arrive(destination: int, distance: int, direction: int, message: String) -> void:
	var origin := villain.location
	villain.location = destination
	villain.steps_moved = distance
	var loc: LocationState = locations[destination]
	cue({"kind":"move","from":origin,"steps":distance,"direction":direction,"message":message})
	if distance > 0:
		log_msg("  %s bewegt sich %d Ort(e) nach %s." % [villain.name, distance, loc.name])
	elif origin == destination:
		log_msg("  %s bleibt in %s." % [villain.name, loc.name])
	else:
		log_msg("  %s erscheint in %s." % [villain.name, loc.name])
	if loc.has_active_threat() and loc.threat.trigger == "villain_arrives":
		log_msg("  Bedrohung \"%s\" wird ausgelöst." % loc.threat.name)
		_add_steps([_trigger_threat.bind(loc)])


func _villain_bam(card: MasterPlanCard) -> void:
	if card.bam and not plan_bam_cancel:
		trigger_bam(true)


func trigger_bam(include_threats: bool) -> void:
	log_msg("  [color=#ffd54f][b]BAM![/b][/color] %s" % villain.bam_text)
	cue({"kind":"bam","message":villain.bam_text,"printed":include_threats})
	queue_effects(villain.bam_effects, {"location": villain.location, "printed":include_threats})
	if include_threats:
		# Snapshot before resolving the dashboard (Green Goblin may add a new threat).
		var first := 0 if villain.id in ["ultron","red_skull","taskmaster"] else villain.location
		for offset in locations.size():
			var loc: LocationState = locations[(first + offset) % locations.size()]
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
	if not villain.in_play:
		return
	var steps := []
	var overflowed := {}
	for placement in VillainPlan.placements(card, villain.location, locations.size()):
		steps.append(place_token.bind(placement.location, placement.token, placement.key, overflowed))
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


func _blocks_plan_spawn(loc_index: int, token: String) -> bool:
	return plan_spawn_guard != null and plan_spawn_guard.location == loc_index and token in [Sym.THUG, Sym.CIVILIAN]


func place_token(loc_index: int, token: String, spawn_key := "", overflowed: Dictionary = {}) -> void:
	if game_over or _blocks_plan_spawn(loc_index, token):
		return
	var origin := loc_index
	if villain.overflow_clockwise:
		for step in locations.size():
			if locations[loc_index].free_slots() > 0:
				break
			loc_index = (loc_index + 1) % locations.size()
	if _blocks_plan_spawn(loc_index, token):
		return
	if origin != loc_index:
		log_msg("  Überlauf in %s → %s." % [locations[origin].name, locations[loc_index].name])
	var loc: LocationState = locations[loc_index]
	if loc.add_token(token):
		token = loc.tokens.back()
		cue({"kind":"drop","location":loc_index,"origin":origin,"slot":loc.tokens.size()-1,"token":token,"spawn_key":spawn_key})
		log_msg("  +1 %s in %s." % [Sym.label(token), loc.name])
		if villain.full_board_loss and locations.all(func(l): return l.free_slots() == 0):
			_lose("Alle Orte sind vollständig belegt.")
	else:
		var per_token := (villain.id == "proxima_midnight" and token == Sym.CIVILIAN) or (villain.id == "thanos" and loc.count(Sym.CIVILIAN) > 0)
		if villain.id == "thanos" and token != Sym.THUG:
			return
		per_token = per_token or villain.id in ["red_skull", "taskmaster", "ronan", "dormammu"]
		if not per_token and overflowed.has(loc_index):
			return
		if not per_token:
			overflowed[loc_index] = true
		log_msg("  [color=#ffab40]Überlauf in %s![/color] %s" % [loc.name, villain.overflow_text])
		cue({"kind":"overflow", "location":loc_index, "token":token, "message":villain.overflow_text, "spawn_key":spawn_key, "origin":origin})
		queue_effects(villain.overflow_effects, {"location": loc_index, "token":token})


func add_crisis(target, amount := 1) -> void:
	if target is LocationState and villain.id == "killmonger":
		amount = mini(amount, target.free_slots())
		target.blocked_slots += amount
	if target != null and amount > 0:
		crisis_tokens[target] = int(crisis_tokens.get(target, 0)) + amount
		log_msg("  %s erhält %d Krisenmarker." % [target.name, amount])
		if target is LocationState or target is HeroState:
			cue({"kind":"crisis", "title":target.name, "amount":amount, "target":target, "total":crisis_tokens[target],
				"location":target.index if target is LocationState else target.location})
		if target is HeroState:
			VillainRules.check_elimination(self, target)
		elif target is LocationState and villain.id == "kang":
			target.end_blocked = true
		elif target is LocationState and villain.id == "killmonger":
			if locations.filter(func(l): return l.blocked_slots >= 3).size() >= 4:
				_lose("Killmonger kontrolliert vier Orte mit je mindestens drei Krisen.")


func remove_crisis(target) -> void:
	if target is LocationState:
		target.blocked_slots = maxi(0, target.blocked_slots - 1)
		if int(crisis_tokens.get(target, 0)) <= 1:
			target.end_blocked = false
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
	if gauntlet.finale and active_hero().eliminated:
		gauntlet.reinforce(self)
		return
	while active_hero().eliminated:
		current_hero = (current_hero + 1) % heroes.size()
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
	h.bodyguard = false
	h.martial_artist = false
	h.moon_knight_suit = false
	log_msg("[color=#%s][b]Zug von %s[/b][/color]" % [h.color.to_html(false), h.name])
	var tile: LocationState = locations[h.location]
	if not h.ko and tile.has_active_threat() and tile.threat.trigger == "hero_starts" and villain.id == "ronan":
		_add_steps([_trigger_threat.bind(tile), _after_ambush])
	else:
		_draw_for_turn()


func _after_ambush() -> void:
	if active_hero().ko:
		_finish_hero_turn(false)
	else:
		_draw_for_turn()


func _draw_for_turn() -> void:
	var h := active_hero()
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
	turn["no_sharing"] = loc.has_passive("no_sharing")
	if gauntlet.random_cards or (villain.id == "ebony_maw" and crisis_tokens.has(h)):
		_add_steps([_random_card])
	if villain.id != "ronan" and loc.has_active_threat() and loc.threat.trigger == "hero_starts":
		_add_steps([_trigger_threat.bind(loc)])


func _random_card() -> void:
	var h := active_hero()
	if h.ko or h.hand.is_empty():
		return
	log_msg("  %s spielt eine zufällige Heldenkarte." % h.name)
	_play_card(rng.randi_range(0, h.hand.size()-1))
	if villain.id == "ebony_maw":
		remove_crisis(h)


func _play_card(index: int) -> void:
	var h := active_hero()
	var card: HeroCard = h.hand.pop_at(index)
	var entry := {"type":"hero", "card":card, "hero":h}
	if locations[h.location].has_passive("face_down") or (villain.id == "rhino" and crisis_tokens.has(h)):
		entry.facedown = true
		if villain.id == "rhino":
			crisis_tokens.erase(h)
	storyline.append(entry)
	var pool := {Sym.MOVE: 0, Sym.ATTACK: 0, Sym.HEROIC: 0, Sym.WILD: 0}
	for s in story_symbols(entry):
		pool[s] = int(pool.get(s, 0)) + 1
	var prev := previous_hero_entry(storyline.size() - 1)
	var shared := ""
	var no_sharing := bool(turn.get("no_sharing", false))
	if not no_sharing and not prev.is_empty() and not prev.get("facedown", false):
		for s in story_symbols(prev):
			pool[s] = int(pool.get(s, 0)) + 1
		shared = " + Symbole von \"%s\" (%s)" % [prev["card"].name, Sym.list_text(story_symbols(prev))]
	turn = {"hero": h, "card": card, "entry": entry, "pool": pool, "spent": {}, "pool_spent": {}, "special_used": not card.has_special()}
	turn["no_sharing"] = no_sharing
	phase = Phase.HERO_ACTIONS
	if gauntlet.finale:
		gauntlet.activate(self, pool)
	if entry.get("facedown", false):
		turn.special_used = true
		log_msg("  %s spielt verdeckt.%s" % [h.name, shared])
		VillainRules.check_storyline(self)
		return
	if locations[h.location].has_passive("ignore_symbol"):
		var options := []
		for sym in Sym.ALL:
			if pool[sym] > 0:
				options.append({"value":sym,"label":Sym.label(sym)})
		ask("Ultron Virus · Welches Symbol ignorierst du?",options,func(sym):
			pool[sym] -= 1
			turn.pool_spent[sym] = int(turn.pool_spent.get(sym, 0)) + 1,h)
	log_msg("  %s spielt \"%s\" (%s)%s." % [h.name, card.name, Sym.list_text(card.symbols), shared])
	if card.special_effects.size() == 1 and card.special_effects[0].get("op") in ["turn_ability", "immortality", "cat_luck", "avatar_of_life", "dora_milaje", "spymaster", "psionic_field", "orb_agamotto", "astral_projection", "empathic_manipulation", "elongation", "appearance_alteration", "master_marksman", "martial_artist", "moon_knight_suit", "enhanced_senses"]:
		turn["special_used"] = true
		log_msg("  Aktiver Spezialeffekt: " + card.special_text)
		queue_effects(card.special_effects, {"hero":h,"location":h.location})


## Joker bleiben ein gemeinsamer Vorrat. Sie zählen bei der Reichweite mit,
## im Tableau aber nur einmal. Erhaltene Marker sind sofort einsetzbar.
func remaining(sym: String) -> int:
	if phase != Phase.HERO_ACTIONS:
		return 0
	return ActionRules.remaining(turn, active_hero().tokens, sym)


func _pool_has(sym: String) -> bool:
	if sym == Sym.ATTACK and turn.get("no_attack_actions", false):
		return false
	return remaining(sym) + remaining(Sym.WILD) > 0


## Jeder verlassene Ort zählt. Eine Falle kann die längere Route billiger machen.
func move_targets() -> Dictionary:
	if is_busy() or phase != Phase.HERO_ACTIONS:
		return {}
	var budget := remaining(Sym.MOVE) + remaining(Sym.WILD)
	var targets := ActionRules.move_targets(locations, active_hero().location, budget)
	if turn.get("astral_projection", false):
		for loc in locations:
			if loc.index == active_hero().location:
				continue
			for origin in neighbors(loc.index):
				var cost := 2 if locations[origin].has_passive("entangling_trap") else 1
				if cost <= budget:
					targets[loc.index] = mini(cost, int(targets.get(loc.index, cost)))
	# Entry and passenger effects resolve after each individual move.
	if turn.get("speed_rescue", false) or turn.get("speed_fight", false) or turn.get("speed_passengers", false) or turn.get("radar_sense", false):
		for i in targets.keys():
			if not is_adjacent(active_hero().location, i):
				targets.erase(i)
	return targets


func _can_free_hostage(h: HeroState) -> bool:
	return villain.hostages > 0 and villain.location == h.location and remaining(Sym.HEROIC) + remaining(Sym.WILD) >= 2


func _threat_cost(loc: LocationState, sym: String) -> int:
	if sym == Sym.ATTACK and turn.get("no_attack_actions", false):
		return 0
	if not loc.has_active_threat() or sym not in Sym.ACTIONS:
		return 0
	if loc.threat.henchman:
		if sym == Sym.HEROIC:
			return loc.threat.heroic_cost
		if not can_hit_henchman(loc):
			return 0
	return 1 if loc.threat.needs(sym) else 0


func _can_clear_crisis(loc: LocationState, symbol: String) -> bool:
	return villain.protected_by_location_crises and loc.tokens.is_empty() \
		and crisis_tokens.has(loc) and symbol in [Sym.ATTACK, Sym.HEROIC] and _pool_has(symbol)


func _person_cost(loc: LocationState, token: String) -> int:
	return ActionRules.person_cost(loc, token)


func _can_remove(loc: LocationState, token: String, sym: String, slot: int = -1) -> bool:
	if sym == Sym.ATTACK and turn.get("no_attack_actions", false):
		return false
	if slot < 0:
		slot = _preferred_person_slot(loc, token)
	return slot >= 0 and slot < loc.tokens.size() and loc.tokens[slot] == token and remaining(sym) + remaining(Sym.WILD) >= _paid_person_cost(loc, token, slot)


func _preferred_person_slot(loc: LocationState, token: String) -> int:
	var target: Dictionary = turn.get("hunter_target", {})
	if token == Sym.THUG and target.get("kind") == "thug" and target.get("location") == loc.index:
		var slot := int(target.get("slot", -1))
		if slot >= 0 and slot < loc.tokens.size() and loc.tokens[slot] == token:
			return slot
	return loc.tokens.find(token)


func _hunter_multiplier(loc: LocationState, kind: String, slot: int = -1) -> int:
	var target: Dictionary = turn.get("hunter_target", {})
	if target.get("kind") != kind:
		return 1
	match kind:
		"villain":
			return 2
		"henchman":
			if loc.threat != null and target.get("location") == loc.index and target.get("id") == loc.threat.id:
				return 2
		"thug":
			if target.get("location") == loc.index and target.get("slot") == slot:
				return 2
	return 1


func _paid_person_cost(loc: LocationState, token: String, slot: int) -> int:
	var cost := _person_cost(loc, token)
	if token == Sym.THUG and _hunter_multiplier(loc, "thug", slot) == 2:
		return ceili(cost / 2.0)
	return cost


func _update_hunter_slot(loc_index: int, slot: int) -> void:
	var target: Dictionary = turn.get("hunter_target", {})
	if slot < 0 or target.get("kind") != "thug" or target.get("location") != loc_index:
		return
	var chosen := int(target.get("slot", -1))
	if chosen == slot:
		turn["hunter_target"] = {}
	elif chosen > slot:
		target["slot"] = chosen - 1


## Kartensymbol vor Joker, erst danach gespeicherte Aktionsmarker verbrauchen.
func _pay(sym: String, prefer_wild := false) -> String:
	if sym == Sym.ATTACK:
		turn["attack_action_used"] = true
	return ActionRules.pay(turn, active_hero().tokens, sym, prefer_wild)


func _finish_hero_turn(played: bool) -> void:
	var h := active_hero()
	if played and turn.get("toony_web", false) and villain.in_play and h.location == villain.location:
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

	actions.append_array(gauntlet.actions(self))
	var targets := move_targets()
	for n in targets:
		actions.append({"kind": "move", "to": n, "cost": targets[n], "label": "Nach %s" % locations[n].name})
	if _pool_has(Sym.ATTACK):
		if _can_remove(loc, Sym.THUG, Sym.ATTACK):
			var slot := _preferred_person_slot(loc, Sym.THUG)
			actions.append({"kind":"attack_thug", "slot":slot, "cost":_paid_person_cost(loc, Sym.THUG, slot), "label":"Angriff · Handlanger besiegen"})
		if villain.location == h.location and can_damage_villain():
			actions.append({"kind": "attack_villain", "label": "Angriff: %s %d Schaden" % [villain.name, _hunter_multiplier(loc, "villain")]})
	if _can_remove(loc, Sym.CIVILIAN, Sym.HEROIC):
		actions.append({"kind":"rescue", "cost":_person_cost(loc, Sym.CIVILIAN), "label":"Heldentat · Zivilist retten"})
	if _can_free_hostage(h):
		actions.append({"kind":"free_hostage", "cost":2, "label":"Entführten retten · 2 Heldentaten"})
	for sym in [Sym.ATTACK, Sym.HEROIC]:
		if _can_clear_crisis(loc, sym):
			actions.append({"kind":"clear_crisis", "symbol":sym, "label":"Krise entfernen · " + Sym.label(sym)})
	if loc.has_active_threat():
		for s in Sym.ACTIONS:
			var cost := _threat_cost(loc, s)
			if cost > 0 and remaining(s) + remaining(Sym.WILD) >= cost:
				var lbl := "%s: Bedrohung \"%s\"" % [Sym.label(s), loc.threat.name]
				if loc.threat.henchman and s == Sym.HEROIC:
					lbl = "%s mit %d Heldentaten besiegen" % [loc.threat.name, cost]
				elif loc.threat.henchman:
					lbl = "Angriff: Scherge \"%s\" %d Schaden" % [loc.threat.name, _hunter_multiplier(loc, "henchman")]
				actions.append({"kind": "threat", "symbol": s, "cost":cost, "label": lbl})
	for symbol in Sym.ALL:
		if _can_convert_marksman(symbol):
			actions.append({"kind":"marksman_convert","symbol":symbol,"label":"Master Marksman · Symbol in zwei Angriffe umwandeln"})
	for symbol in [Sym.ATTACK, Sym.HEROIC, Sym.MOVE]:
		if not _remote_action_options(symbol).is_empty():
			actions.append({"kind":"remote_action", "symbol":symbol, "label":"Fernaktion · Ziel wählen"})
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
	if not waiting or not _rapid_attack_window or game_over or not pending.is_empty() or not _queue.is_empty() or not turn.get("hunter_target", {}).is_empty():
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
		"power_up":
			var symbol := str(a.get("symbol", ""))
			if symbol in Sym.ACTIONS and gauntlet.needs(symbol) and _pool_has(symbol):
				if symbol == Sym.ATTACK:
					turn["attack_action_used"] = true
				ActionRules.pay(turn, h.tokens, symbol, wild, true)
				gauntlet.contribute(self, symbol)
		"move":
			var target := int(a.get("to", -1))
			var cost := int(move_targets().get(target, 0))
			if cost > 0:
				var src := ""
				for step in cost:
					src += _pay(Sym.MOVE, wild)
				move_hero(h, target, src)
		"marksman_convert":
			var symbol := str(a.get("symbol", ""))
			if _can_convert_marksman(symbol):
				turn.marksman_sources[symbol] -= 1
				turn.pool[symbol] -= 1
				turn.pool[Sym.ATTACK] += 2
				turn.pool_spent[symbol] = int(turn.pool_spent.get(symbol, 0)) + 1
				turn.spent[symbol] = int(turn.spent.get(symbol, 0)) + 1
				log_msg("  Master Marksman · zwei Angriffe erhalten.")
		"remote_action":
			var symbol := str(a.get("symbol", ""))
			var options := _remote_action_options(symbol)
			var choose := func(action: Dictionary):
				action.use_wild = wild
				_do_action(action)
			ask("Fernaktion · Ziel wählen", options, choose, h, "option")
		"attack_thug", "rescue":
			var target := int(a.get("location", h.location))
			var token_symbol := Sym.ATTACK if a.kind == "attack_thug" else Sym.HEROIC
			if not _action_reaches(target, token_symbol, a.kind):
				return
			var loc: LocationState = locations[target]
			var token := Sym.THUG if a.kind == "attack_thug" else Sym.CIVILIAN
			var symbol := Sym.ATTACK if token == Sym.THUG else Sym.HEROIC
			var slot := int(a.get("slot", _preferred_person_slot(loc, token)))
			var cost := _paid_person_cost(loc, token, slot)
			if slot >= 0 and _can_remove(loc, token, symbol, slot) and loc.remove_token(token, slot):
				var src := ""
				for step in cost:
					src += _pay(symbol, wild and step == 0)
				log_msg("  %d × %s%s" % [cost, Sym.label(symbol), src])
				if token == Sym.THUG:
					_rapid_removed_slot = slot
					if comic_animations:
						cue({"kind":"thug_hit","location":target,"slot":slot,"hero":h.index})
					_record_defeat_thug(target, slot)
				else:
					_record_rescue_civilian(target, slot)
		"free_hostage":
			var target := int(a.get("location", h.location))
			if _action_reaches(target, Sym.HEROIC, a.kind) and villain.hostages > 0 and villain.location == target and remaining(Sym.HEROIC) + remaining(Sym.WILD) >= 2:
				_pay(Sym.HEROIC, wild)
				_pay(Sym.HEROIC)
				villain.hostages -= 1
				_record_rescue_civilian(target, -1)
		"clear_crisis":
			var target := int(a.get("location", h.location))
			var symbol := str(a.get("symbol", ""))
			if not _action_reaches(target, symbol, a.kind):
				return
			var loc: LocationState = locations[target]
			if _can_clear_crisis(loc, symbol):
				var source := _pay(symbol, wild)
				remove_crisis(loc)
				log_msg("  %s%s entfernt 1 Krise in %s." % [Sym.label(symbol), source, loc.name])
		"attack_villain":
			var target := int(a.get("location", h.location))
			if _pool_has(Sym.ATTACK) and villain.location == target and _action_reaches(target, Sym.ATTACK, a.kind) and can_damage_villain():
				log_msg("  Angriff%s:" % _pay(Sym.ATTACK, wild))
				damage_villain(_hunter_multiplier(locations[target], "villain"))
		"threat":
			var s := str(a["symbol"])
			var target := int(a.get("location", h.location))
			if not _action_reaches(target, s, a.kind):
				return
			var loc: LocationState = locations[target]
			var cost := _threat_cost(loc, s)
			if cost > 0 and remaining(s) + remaining(Sym.WILD) >= cost:
				var src := _pay(s, wild)
				if loc.threat.henchman and s == Sym.HEROIC:
					for n in cost - 1:
						_pay(s)
					loc.threat.cleared = true
					_threat_cleared(loc)
					return
				var stamp := int(loc.threat.progress[s])
				for key in loc.threat.requirements:
					if key == s:
						break
					stamp += int(loc.threat.requirements[key])
				var multiplier := _hunter_multiplier(loc, "henchman") if loc.threat.henchman and s == Sym.ATTACK else 1
				var done := contribute_threat(loc, s)
				if multiplier == 2 and not done:
					done = contribute_threat(loc, s)
				if comic_animations and not loc.threat.henchman:
					cue({"kind":"heroic_drop","location":loc.index,"stamp":stamp,"cleared":done,"symbol":s})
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
			_add_steps([VillainRules.finish_effects.bind(self, h)])
			if bool(a.get("use_location", false)) and LocationEffects.available(self, loc, h):
				_add_steps([_use_location.bind(loc, h)])
			_add_steps([_finish_hero_turn.bind(true)])


func _use_location(loc: LocationState, h: HeroState) -> void:
	if not h.ko and h.location == loc.index and LocationEffects.available(self, loc, h):
		log_msg("  Ortseffekt %s: %s" % [loc.name, loc.end_of_turn_text])
		queue_effects(loc.end_of_turn_effects, {"hero":h, "location":h.location})


# ================================================================== Regel-Grundoperationen

func move_hero(h: HeroState, to: int, note := "") -> void:
	var origin := h.location
	h.location = to
	log_msg("  %s bewegt sich nach %s%s." % [h.name, locations[to].name, note])
	HeroEffects.on_hero_moved(self, h, origin, to)


func defeat_thug(loc_index: int) -> void:
	var slot: int = locations[loc_index].tokens.find(Sym.THUG)
	if locations[loc_index].remove_token(Sym.THUG):
		if comic_animations:
			cue({"kind":"thug_hit","location":loc_index,"slot":slot,"hero":-1})
		_record_defeat_thug(loc_index, slot)


func _record_defeat_thug(loc_index: int, slot: int) -> void:
	defeated_total += 1
	_update_hunter_slot(loc_index, slot)
	if turn.get("thug_move_reward", false) and not villain.resolving and active_hero() != null:
		active_hero().tokens[Sym.MOVE] += 1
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
	_update_hunter_slot(loc_index, slot)
	if turn.get("rescue_move_reward", false) and not villain.resolving and active_hero() != null:
		active_hero().tokens[Sym.MOVE] += 1
	log_msg("  Zivilist in %s gerettet." % locations[loc_index].name)
	# After the ninth rescue there is no longer a destination on the dashboard.
	if not _mission_progress(Sym.CIVILIAN,loc_index,slot) and comic_animations:
		cue({"kind":"rescue","location":loc_index,"slot":slot})


## Both paid attacks and card effects pass through here. Snapshot each hit
## before a multi-hit special can reduce the same henchman to zero.
func contribute_threat(loc: LocationState, symbol: String) -> bool:
	if not loc.has_active_threat() or not loc.threat.needs(symbol) or (loc.threat.henchman and not can_hit_henchman(loc)):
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
	if villain != null and villain.id in ["green_goblin", "hela"]:
		for data in db.villains[villain.id].threats:
			if data.id == loc.threat.id:
				villain.threat_deck.append(ThreatCard.from_dict(data))
				if villain.id == "green_goblin":
					_shuffle(villain.threat_deck)
				break
	log_msg("  [color=#81c784]Bedrohung \"%s\" beseitigt! Ortseffekt von %s ist frei.[/color]" % [loc.threat.name, loc.name])
	if gauntlet.needs("threat"):
		_add_steps([gauntlet.assign_threat.bind(self, loc.index)])
	else:
		_mission_progress("threat",loc.index,-1)


func damage_villain(amount: int) -> void:
	if amount <= 0 or not VillainPlan.can_take_damage(true, villain, locations, crisis_tokens):
		return
	if not turn.get("precision_shot", false) and not turn.get("armor_used", false) and (has_threat_rule("super_tough") or locations[villain.location].has_passive("masterful_fighter")):
		turn["armor_used"] = true
		amount -= 1
		log_msg("  %s ignoriert den ersten Treffer." % villain.name)
		if amount <= 0:
			return
	if has_threat_rule("no_win"):
		amount = mini(amount, villain.health - 1)
		if amount <= 0:
			log_msg("  Diversion verhindert den letzten Treffer.")
			return
	cue({"kind":"damage","actor":villain,"amount":amount})
	villain.health = maxi(0, villain.health - amount)
	log_msg("  %s erleidet %d Schaden (%d/%d)." % [villain.name, amount, villain.health, villain.max_health])
	if villain.health <= 0:
		_win("%s wurde besiegt!" % villain.name)
	elif locations[villain.location].has_passive("trickster"):
		queue_effects([{"op":"damage_heroes", "where":"here"}], {"location":villain.location})


func _has_normal_plans() -> bool:
	return villain.deck.cards.any(func(c): return not gauntlet.marker(c))


func _mission_progress(counter: String, location: int, slot: int) -> bool:
	if has_threat_rule("block_" + counter):
		log_msg("  Kingpins Gefahr verhindert den Missionsfortschritt.")
		return false
	for m in missions:
		if m["counter"] == counter and not m["complete"]:
			m["progress"] += 1
			cue({"kind":"transfer","token":counter,"location":location,"slot":slot,"progress":m.progress,"total":m.slots})
			if m["progress"] >= m["slots"]:
				m["complete"] = true
				missions_completed += 1
				log_msg("[color=#81c784][b]Mission erfuellt: %s![/b][/color]" % m["name"])
				if missions_completed == 3 and gauntlet.enabled and not gauntlet.finale:
					gauntlet.unlock(self, gauntlet.bonus)
				var rewards: Array = scenario.get("mission_rewards", [])
				var idx := missions_completed - 1
				if idx == 1 and villain != null and villain.id == "dormammu":
					log_msg("  Zweite Mission · Dormammu verliert den obersten Masterplan.")
					for plan in villain.deck.cards:
						if not gauntlet.marker(plan):
							villain.deck.cards.erase(plan)
							break
					if not _has_normal_plans():
						_win("Dormammus Masterpläne sind erschöpft.")
				elif idx < rewards.size():
					log_msg("  " + str(rewards[idx].get("text", "")))
					queue_effects(rewards[idx].get("effects", []), {})
			return true
	return false


## Schaden an einem Helden: pro Schaden 1 Handkarte unter das eigene Deck.
func damage_hero(h: HeroState, amount: int) -> void:
	if h.ko or amount <= 0:
		return
	if h.invulnerable:
		log_msg("  %s ist unverwundbar." % h.name)
		return
	if locations[h.location].has_passive("extra_damage"):
		amount += 1
	if not _bodyguards(h).is_empty():
		_add_steps([_offer_bodyguard.bind(h, amount)])
		return
	_apply_hero_damage(h, amount)


func _bodyguards(h: HeroState) -> Array:
	return heroes.filter(func(other): return other != h and other.bodyguard and not other.ko and not other.eliminated and other.location == h.location)


func _offer_bodyguard(h: HeroState, amount: int) -> void:
	if h.ko or h.invulnerable:
		return
	var guards := _bodyguards(h)
	if guards.is_empty():
		_apply_hero_damage(h, amount)
		return
	var options := [{"label":h.name + " erleidet den Schaden", "value":h}]
	for guard in guards:
		options.append({"label":guard.name + " übernimmt den Schaden", "value":guard})
	var choose := func(recipient: HeroState):
		_apply_hero_damage(recipient, amount)
	ask("Dora Milaje · Schaden übernehmen?", options, choose, guards[0], "option")


func _apply_hero_damage(h: HeroState, amount: int) -> void:
	if h.ko or h.invulnerable or amount <= 0:
		return
	if plan_psionic_field and h not in psionic_protected:
		psionic_protected.append(h)
		amount -= 1
		log_msg("  Psionic Energy Field verhindert einen Schaden bei " + h.name + ".")
		if amount <= 0:
			return
	if h.moon_knight_suit:
		_add_steps([_moon_suit_evade.bind(h)])
		return
	if h.martial_artist and not HeroEffects._targets(self,h.location,1).is_empty():
		_add_steps([_redirect_martial_damage.bind(h, amount)])
		return
	_deal_hero_damage(h, amount)


func _deal_hero_damage(h: HeroState, amount: int) -> void:
	if h.ko or h.invulnerable or amount <= 0:
		return
	if protects_last_card(h):
		amount = mini(amount, maxi(0, h.hand.size() - 1))
		if amount <= 0:
			log_msg("  Die letzte Handkarte ist geschützt.")
			return
	if not h.hand.is_empty() and locations[h.location].has_passive("crisis_on_hit"):
		add_crisis(h)
	cue({"kind":"damage","actor":h,"amount":amount})
	log_msg("  %s erleidet %d Schaden." % [h.name, amount])
	var steps: Array = []
	for i in amount:
		steps.append(_discard_for_damage.bind(h))
	_add_steps(steps)


func protects_last_card(h: HeroState) -> bool:
	if h.protect_last_card:
		return true
	for entry in storyline:
		if entry.get("type") == "hero" and entry.get("hero") == h and not entry.get("facedown", false):
			var card: HeroCard = entry.card
			if card.special_effects.any(func(effect): return effect.get("op") == "immortality"):
				return true
	return false


func _discard_for_damage(h: HeroState) -> void:
	if h.ko or h.hand.is_empty() or (protects_last_card(h) and h.hand.size() == 1):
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
	if h.ko:
		return
	h.ko = true
	log_msg("  [color=#ff6666][b]%s ist K.O.![/b][/color]" % h.name)
	VillainRules.on_ko(self, h)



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
			villain.in_play = true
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
			if villain.id == "hela" and not villain.in_play:
				VillainRules.enter_hela(self)
			else:
				trigger_bam(true)
	log_msg("[color=#9edbff]Training: %s · %s[/color]" % [kind, loc.name])


func _training_card_index(cards: Array, id: String) -> int:
	for i in cards.size():
		if cards[i].id == id:
			return i
	return -1


func revealed_top_plan() -> MasterPlanCard:
	if villain == null or villain.deck.is_empty():
		return null
	for entry in storyline:
		if entry.get("type") == "hero" and not entry.get("facedown", false):
			var card: HeroCard = entry.card
			if card.special_effects.any(func(effect): return effect.get("op") == "orb_agamotto"):
				var plan: MasterPlanCard = villain.deck.cards[0]
				if not gauntlet.marker(plan):
					return plan
	return null

func _action_reaches(target: int, symbol: String, kind: String) -> bool:
	var h := active_hero()
	if target < 0 or target >= locations.size():
		return false
	if target == h.location or turn.get("astral_projection", false):
		return true
	if not turn.get("elongation", false) or symbol != Sym.ATTACK or not is_adjacent(h.location, target):
		return false
	return kind in ["attack_thug", "attack_villain"] or (kind == "threat" and locations[target].has_active_threat() and locations[target].threat.henchman)


func _remote_action_options(symbol: String) -> Array:
	var options := []
	if not turn.get("astral_projection", false) and not turn.get("elongation", false):
		return options
	var h := active_hero()
	var budget := remaining(symbol) + remaining(Sym.WILD)
	if budget <= 0:
		return options
	for loc in locations:
		var index: int = loc.index
		if index == h.location:
			continue
		var token := Sym.THUG if symbol == Sym.ATTACK else Sym.CIVILIAN
		var kind := "attack_thug" if symbol == Sym.ATTACK else "rescue"
		if symbol in [Sym.ATTACK, Sym.HEROIC] and _action_reaches(index, symbol, kind) and _can_remove(loc, token, symbol):
			options.append({"label":loc.name + " · " + Sym.label(token), "value":{"kind":kind,"location":index}})
		if symbol == Sym.ATTACK and _action_reaches(index,symbol,"attack_villain") and villain.location == index and can_damage_villain():
			options.append({"label":loc.name + " · " + villain.name,"value":{"kind":"attack_villain","location":index}})
		if symbol == Sym.HEROIC and _action_reaches(index,symbol,"free_hostage") and villain.location == index and villain.hostages > 0 and budget >= 2:
			options.append({"label":loc.name + " · Entführten retten","value":{"kind":"free_hostage","location":index}})
		if _action_reaches(index,symbol,"threat"):
			var cost := _threat_cost(loc, symbol)
			if cost > 0 and budget >= cost:
				options.append({"label":loc.name + " · " + loc.threat.name,"value":{"kind":"threat","symbol":symbol,"location":index}})
		if _action_reaches(index,symbol,"clear_crisis") and _can_clear_crisis(loc,symbol):
			options.append({"label":loc.name + " · Krise entfernen","value":{"kind":"clear_crisis","symbol":symbol,"location":index}})
	return options

func _can_convert_marksman(symbol: String) -> bool:
	return symbol in Sym.ALL and int(turn.get("marksman_sources", {}).get(symbol, 0)) > 0 and int(turn.get("pool", {}).get(symbol, 0)) > 0


func _redirect_martial_damage(h: HeroState, amount: int) -> void:
	if amount <= 0 or h.ko or h.invulnerable or game_over:
		return
	var options := HeroEffects._targets(self, h.location, 1)
	if options.is_empty():
		_deal_hero_damage(h, amount)
		return
	options.append({"label":"Schaden selbst erleiden","value":"self"})
	var choose := func(kind: String):
		if kind == "self":
			_deal_hero_damage(h, 1)
		else:
			HeroEffects._hit(self, h.location, kind, 1)
		if amount > 1:
			_add_steps([_redirect_martial_damage.bind(h, amount - 1)])
	ask("Martial Artist · Schaden umleiten", options, choose, h, "option")

func _moon_suit_evade(h: HeroState) -> void:
	if h.ko or h.eliminated or game_over:
		return
	var options := []
	for loc in locations:
		if loc.index != h.location:
			options.append({"label":loc.name,"value":loc.index})
	var choose := func(index: int):
		move_hero(h,index)
		log_msg("  Moon Knight’s Suit verhindert den Schaden.")
	ask("Moon Knight’s Suit · Ausweichort wählen", options, choose, h, "location")
