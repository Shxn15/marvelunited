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
##
## Aufbau: Der Controller besitzt den Spielzustand, die Warteschlange, die Zugfolge
## und die Präsentations-Cues. Die Regeln selbst liegen in statischen Modulen, die
## den Controller als ersten Parameter erhalten: VillainTurn (Schurkenzug),
## HeroActions (Aktionen und Kosten), HeroDamage (Schaden und K.O.), MissionRules
## (Ergebnisse und Missionen), RapidAttacks, TrainingTools, VillainRules und die
## Effekt-Bibliotheken. Die kurzen Weiterleitungen unten halten die öffentliche API
## und die Callables der Warteschlange stabil. Schurken-Sonderregeln stehen in
## scripts/core/villains/<id>.gd (VillainBehaviour).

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
func ask(prompt: String, options: Array, callback: Callable, chooser: HeroState = null, kind := "option") -> void:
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
	VillainTurn._villain_turn(self)


func _draw_plan() -> MasterPlanCard:
	return VillainTurn._draw_plan(self)


func blind_plan() -> void:
	VillainTurn.blind_plan(self)


func request_plan() -> void:
	VillainTurn.request_plan(self)


func _restore_turn(previous: Phase) -> void:
	VillainTurn._restore_turn(self, previous)


func _play_plan() -> void:
	VillainTurn._play_plan(self)


func _resolve_revealed_plan(card: MasterPlanCard) -> void:
	VillainTurn._resolve_revealed_plan(self, card)


func _end_plan() -> void:
	VillainTurn._end_plan(self)


func _villain_move(card: MasterPlanCard) -> void:
	VillainTurn._villain_move(self, card)


func _arrive(destination: int, distance: int, direction: int, message: String) -> void:
	VillainTurn._arrive(self, destination, distance, direction, message)


func _villain_bam(card: MasterPlanCard) -> void:
	VillainTurn._villain_bam(self, card)


func trigger_bam(include_threats: bool) -> void:
	VillainTurn.trigger_bam(self, include_threats)


func _trigger_threat(loc: LocationState) -> void:
	VillainTurn._trigger_threat(self, loc)


func _villain_spawn(card: MasterPlanCard) -> void:
	VillainTurn._villain_spawn(self, card)


func _publish_placements() -> void:
	VillainTurn._publish_placements(self)


func _villain_special(card: MasterPlanCard) -> void:
	VillainTurn._villain_special(self, card)


func place_token(loc_index: int, token: String, spawn_key := "", overflowed: Dictionary = {}) -> void:
	VillainTurn.place_token(self, loc_index, token, spawn_key, overflowed)


func add_crisis(target: Variant, amount := 1) -> void:
	if target is LocationState:
		amount = villain.behaviour.location_crisis_amount(self, target, amount)
	if target != null and amount > 0:
		crisis_tokens[target] = int(crisis_tokens.get(target, 0)) + amount
		log_msg("  %s erhält %d Krisenmarker." % [target.name, amount])
		if target is LocationState or target is HeroState:
			cue({"kind":"crisis", "title":target.name, "amount":amount, "target":target, "total":crisis_tokens[target],
				"location":target.index if target is LocationState else target.location})
		if target is HeroState:
			VillainRules.check_elimination(self, target)
		elif target is LocationState:
			villain.behaviour.on_location_crisis(self, target)


func remove_crisis(target: Variant) -> void:
	if target is LocationState:
		target.blocked_slots = maxi(0, target.blocked_slots - 1)
		if int(crisis_tokens.get(target, 0)) <= 1:
			target.end_blocked = false
	if int(crisis_tokens.get(target, 0)) > 1:
		crisis_tokens[target] -= 1
	else:
		crisis_tokens.erase(target)


func advance_plot(amount: int) -> void:
	VillainTurn.advance_plot(self, amount)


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
	if not h.ko and tile.has_active_threat() and tile.threat.trigger == "hero_starts" and villain.threats_before_draw:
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
	if gauntlet.random_cards or (villain.hero_crisis_play == "random" and crisis_tokens.has(h)):
		_add_steps([_random_card])
	if not villain.threats_before_draw and loc.has_active_threat() and loc.threat.trigger == "hero_starts":
		_add_steps([_trigger_threat.bind(loc)])


func _random_card() -> void:
	var h := active_hero()
	if h.ko or h.hand.is_empty():
		return
	log_msg("  %s spielt eine zufällige Heldenkarte." % h.name)
	_play_card(rng.randi_range(0, h.hand.size()-1))
	if villain.hero_crisis_play == "random":
		remove_crisis(h)


func _play_card(index: int) -> void:
	var h := active_hero()
	var card: HeroCard = h.hand.pop_at(index)
	var entry := {"type":"hero", "card":card, "hero":h}
	if locations[h.location].has_passive("face_down") or (villain.hero_crisis_play == "face_down" and crisis_tokens.has(h)):
		entry.facedown = true
		if villain.hero_crisis_play == "face_down":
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
		villain.behaviour.on_storyline_flipped(self)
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


func remaining(sym: String) -> int:
	return HeroActions.remaining(self, sym)


func _pool_has(sym: String) -> bool:
	return HeroActions._pool_has(self, sym)


func move_targets() -> Dictionary:
	return HeroActions.move_targets(self)


func _threat_cost(loc: LocationState, sym: String) -> int:
	return HeroActions._threat_cost(self, loc, sym)


func _person_cost(loc: LocationState, token: String) -> int:
	return HeroActions._person_cost(self, loc, token)


func _can_remove(loc: LocationState, token: String, sym: String, slot: int = -1) -> bool:
	return HeroActions._can_remove(self, loc, token, sym, slot)


func _update_hunter_slot(loc_index: int, slot: int) -> void:
	HeroActions._update_hunter_slot(self, loc_index, slot)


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

func special_unavailable_reason() -> String:
	return HeroActions.special_unavailable_reason(self)


func get_actions() -> Array:
	return HeroActions.get_actions(self)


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
	RapidAttacks._clear_rapid_attacks(self)


func can_queue_rapid_attack(slot: int) -> bool:
	return RapidAttacks.can_queue_rapid_attack(self, slot)


func queue_rapid_attack_from_previous_slot(slot: int) -> bool:
	return RapidAttacks.queue_rapid_attack_from_previous_slot(self, slot)


func queue_rapid_attack(slot: int) -> bool:
	return RapidAttacks.queue_rapid_attack(self, slot)


func _drain_rapid_attacks() -> void:
	RapidAttacks._drain_rapid_attacks(self)


func _do_action(a: Dictionary) -> void:
	HeroActions._do_action(self, a)


func _use_location(loc: LocationState, h: HeroState) -> void:
	HeroActions._use_location(self, loc, h)


# ================================================================== Regel-Grundoperationen

func move_hero(h: HeroState, to: int, note := "") -> void:
	HeroActions.move_hero(self, h, to, note)


func defeat_thug(loc_index: int) -> void:
	MissionRules.defeat_thug(self, loc_index)


func _record_defeat_thug(loc_index: int, slot: int) -> void:
	MissionRules._record_defeat_thug(self, loc_index, slot)


func rescue_civilian(loc_index: int) -> void:
	MissionRules.rescue_civilian(self, loc_index)


func _record_rescue_civilian(loc_index: int, slot: int) -> void:
	MissionRules._record_rescue_civilian(self, loc_index, slot)


func contribute_threat(loc: LocationState, symbol: String) -> bool:
	return MissionRules.contribute_threat(self, loc, symbol)


func _threat_cleared(loc: LocationState) -> void:
	MissionRules._threat_cleared(self, loc)


func damage_villain(amount: int) -> void:
	MissionRules.damage_villain(self, amount)


func _has_normal_plans() -> bool:
	return VillainTurn._has_normal_plans(self)


func _mission_progress(counter: String, location: int, slot: int) -> bool:
	return MissionRules._mission_progress(self, counter, location, slot)


func damage_hero(h: HeroState, amount: int) -> void:
	HeroDamage.damage_hero(self, h, amount)


func _offer_bodyguard(h: HeroState, amount: int) -> void:
	HeroDamage._offer_bodyguard(self, h, amount)


func protects_last_card(h: HeroState) -> bool:
	return HeroDamage.protects_last_card(self, h)


func _discard_for_damage(h: HeroState) -> void:
	HeroDamage._discard_for_damage(self, h)


func _discard_card(index: int, h: HeroState) -> void:
	HeroDamage._discard_card(self, index, h)


func _knock_out(h: HeroState) -> void:
	HeroDamage._knock_out(self, h)


# ================================================================== Training
func training_mode() -> bool:
	return bool(scenario.get("training", false))


func training_command(command: Dictionary) -> void:
	TrainingTools.training_command(self, command)


func _do_training(command: Dictionary) -> void:
	TrainingTools._do_training(self, command)


func revealed_top_plan() -> MasterPlanCard:
	return VillainTurn.revealed_top_plan(self)


func _redirect_martial_damage(h: HeroState, amount: int) -> void:
	HeroDamage._redirect_martial_damage(self, h, amount)

func _moon_suit_evade(h: HeroState) -> void:
	HeroDamage._moon_suit_evade(self, h)
