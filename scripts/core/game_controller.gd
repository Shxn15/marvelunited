class_name GameController
extends GameState
## Regel-Engine. Kennt keine Grafik - die View liest den Zustand und ruft perform(action) bzw.
## resolve_choice(i) auf, beides einfache Daten, die auch übers Netzwerk gehen (scripts/net).
## Alle Regelschritte laufen über eine Warteschlange. Braucht ein Schritt eine Entscheidung
## (z.B. welche Karte abwerfen), wird "pending" gesetzt, und sie wartet auf resolve_choice().
##
## Aufbau: Der Controller besitzt den Spielzustand, die Warteschlange, die Zugfolge
## und die Präsentations-Cues. Die Regeln selbst liegen in statischen Modulen, die
## den Controller als ersten Parameter erhalten: VillainTurn (Schurkenzug),
## HeroActions (Aktionen und Kosten), HeroDamage (Schaden und K.O.), MissionRules
## (Ergebnisse und Missionen), RapidAttacks, TrainingTools, VillainRules und die
## Effekt-Bibliotheken. Die kurzen Weiterleitungen unten halten die öffentliche API
## und die Callables der Warteschlange stabil. Schurken-Sonderregeln stehen in
## scripts/core/villains/<id>.gd (VillainBehaviour).


const Solo := preload("res://scripts/core/solo_mode.gd")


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
	var vdef: Dictionary = db.villains[scenario.get("villain", "")]
	if vdef.get("mode") == "days_of_future_past":
		scenario = scenario.duplicate(true)
		scenario.missions = []
		scenario.challenges = scenario.get("challenges", {})
		scenario.challenges.erase("sentinel")
		scenario.challenges.erase("plan_b")
	if vdef.get("mode") == "prelude":
		scenario = scenario.duplicate(true)
		var level: String = scenario.get("challenges", {}).get("difficulty", "standard")
		scenario.challenges = {"difficulty":level, "solo":solo_mode()}
		scenario.missions = []
	villain_interval = int(scenario.get("villain_interval", 3))

	# 1) Orte zufaellig waehlen und Startmarker platzieren
	var pool: Array = scenario.get("location_pool", []).duplicate()
	if pool.is_empty():
		pool = preload("res://scripts/core/location_pool.gd").enabled_ids(db, [])
	# A rebuilt training room keeps its locations in their slots.
	var fixed: Array = scenario.get("training_locations", []) if training_mode() else SuperVillain.table(scenario)
	if not fixed.is_empty():
		pool = fixed.duplicate()
	else:
		_shuffle(pool)
	var opposite: Array = vdef.get("opposite_locations", [])
	if not opposite.is_empty():
		for id in opposite:
			pool.erase(id)
		pool.push_front(opposite[0])
		pool.insert(3, opposite[1])
	var starting := str(vdef.get("starting_location", ""))
	if not starting.is_empty():
		pool.erase(starting)
		pool.push_front(starting)
	var count := mini(int(scenario.get("location_count", 6)), pool.size())
	for i in count:
		var loc := LocationState.from_dict(db.locations[pool[i]], i)
		for t in loc.start_tokens:
			loc.add_token(t)
		locations.append(loc)

	# 2) Schurke + Lebenspunkte je nach Heldenanzahl
	var hero_ids: Array = scenario.get("heroes", [])
	if CommanderMode.chosen(scenario):
		commander = CommanderMode.new()
	var team := CommanderMode.TEAM if commander != null else hero_ids.size()
	villain = VillainState.from_dict(vdef, team)
	for id in hero_ids:
		var team_card := str(db.heroes[id].get("team_card", ""))
		if not team_card.is_empty():
			team_cards[team_card] = []
	challenges.configure(scenario, vdef)

	# 3) Bedrohungen mischen, je eine pro Ort
	var threats: Array = []
	for td in vdef.get("threats", []):
		threats.append(ThreatCard.from_dict(td, team))
	_shuffle(threats)
	for i in locations.size():
		if i < threats.size():
			locations[i].threat = threats[i]

	# 4) Masterplan mischen, Schurke an zufaelligen Ort
	villain.behaviour.before_shuffle(self)
	villain.deck.shuffle(rng)
	villain.location = rng.randi_range(0, locations.size() - 1) if opposite.is_empty() and starting.is_empty() else 0

	if not fixed.is_empty() and not training_mode():
		villain.location = clampi(int(scenario.challenges.super_villain.get("start", 0)), 0, locations.size() - 1)

	# 5) Helden gegenueber vom Schurken, Decks mischen, Starthand ziehen
	villain_start = locations[villain.location]
	var start_loc := (villain.location + locations.size() / 2) % locations.size()
	for i in hero_ids.size():
		var h := HeroState.from_dict(db.heroes[hero_ids[i]], i)
		challenges.prepare_deck(h)
		h.deck.shuffle(rng)
		h.starting_hand_on_top()
		h.location = start_loc
		if not solo_mode():
			villain.behaviour.prepare_hand(self, h, int(scenario.get("starting_hand", 3)))
		heroes.append(h)
	if solo_mode():
		Solo.setup(self)
	if commander != null:
		commander.setup(self)
	MissionRules.setup(self)
	VillainRules.setup(self, threats, start_loc)
	if SuperVillain.chosen(scenario):
		super_villain = SuperVillain.new()
		super_villain.setup(self)
	gauntlet.setup(self)
	challenges.setup(self)
	chaos.setup(self)
	var start_name: String = locations[villain.location].name if villain.in_play else "der Brettmitte"
	if hunting():
		log_msg("[b]Days of Future Past[/b] · Die Sentinels starten in %s. Die Helden beginnen." % locations[villain.location].name)
	else:
		log_msg("[b]Spielaufbau abgeschlossen.[/b] %s startet in %s." % [villain.name, start_name])

	if training_mode() or hunting():
		_add_steps([_start_hero_turn])
	else:
		_add_steps([_villain_turn, _start_hero_turn])
	process()


## Beim Schließen der Szene können noch Rückrufe auf diese Partie verweisen.
func abandon() -> void:
	pending.clear()
	_placement_cues.clear()
	_queue.clear()
	_staging.clear()
	_clear_rapid_attacks()


func cue(event: Dictionary) -> void:
	if _collecting_placements:
		_placement_cues.append(event)
		return
	_shown = true
	if paced and not presentation.get_connections().is_empty():
		flow_open = ActionFlow.runs_along(self, event)
		waiting = not flow_open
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
		if _shown:
			_check_plot()
		elif not _queue.is_empty():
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
	_check_plot()
	_processing = false
	changed.emit()


## After every step with something to see, whether this table has a view that shows it or not:
## a match ends at the same moment in a replay, in a save and on every screen.
func _check_plot() -> void:
	_shown = false
	if not game_over and villain != null and not training_mode():
		villain.behaviour.check_plot(self)


func queue_effects(list: Array, ctx: Dictionary) -> void:
	var steps: Array = []
	if villain and villain.behaviour.changes_ring() and ctx.has("location"):
		ctx = ctx.duplicate()
		ctx.tile = locations[ctx.location]
	for e in list:
		steps.append(effects.execute.bind(self, e, ctx))
	_add_steps(steps)


## Fordert eine Entscheidung an. callback(value) wird nach resolve_choice aufgerufen.
## Bei genau einer Option wird automatisch gewaehlt.
func ask(prompt: String, options: Array, callback: Callable, chooser: HeroState = null, kind := "option", context := {}) -> void:
	if options.is_empty():
		return
	if options.size() == 1 and not (confirm_story_swap and context.has("swap_hand")):
		callback.call(options[0]["value"])
		return
	pending = {"kind": kind, "prompt": prompt, "options": options, "callback": callback, "chooser": chooser}
	pending.merge(context)
	ActionFlow.barrier(self)


func resolve_choice(index: int) -> void:
	if refuses() or waiting or pending.is_empty() or index < 0 or index >= pending["options"].size():
		return
	if pending.options.size() > 1:
		journal.append({"choice": index})
		decided.emit(journal.back())
	var value = pending["options"][index]["value"]
	var cb: Callable = pending["callback"]
	pending = {}
	_exec_step(cb.bind(value))
	process()


static func story_symbols(entry: Dictionary) -> Array:
	if entry.is_empty() or entry.get("facedown", false):
		return []
	var symbols: Array = entry.card.symbols.duplicate()
	for sym in entry.get("covered", []):
		symbols.erase(sym)
	return symbols


func finish_score(reason: String) -> void:
	if game_over:
		return
	ActionFlow.barrier(self)
	game_over = true
	won = false
	game_over_reason = "%s · %d Punkte · %s" % [reason, points(), score_rank()]
	phase = Phase.GAME_OVER
	_queue.clear()
	pending = {}
	log_msg("[color=#ffd54f][b]WERTUNG[/b] %s[/color]" % game_over_reason)
	game_ended.emit(false, game_over_reason)


func _lose(reason: String) -> void:
	if game_over:
		return
	ActionFlow.barrier(self)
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
	if has_threat_rule("no_win"):
		log_msg("  %s verhindert den Sieg, solange diese Bedrohung im Spiel ist." % Passives.card_name(self, "no_win"))
		return
	ActionFlow.barrier(self)
	game_over = true
	won = true
	game_over_reason = reason
	phase = Phase.GAME_OVER
	_queue.clear()
	pending = {}
	log_msg("[color=#66ff88][b]SIEG:[/b] %s[/color]" % reason)
	game_ended.emit(true, reason)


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


func _forced_card() -> void:
	HeroTurn.forced_card(self)


func _end_bam_shield() -> void:
	VillainTurn.end_bam_shield(self)


func _villain_turn_end() -> void:
	VillainTurn.villain_turn_end(self)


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
	VillainRules.add_crisis(self, target, amount)


func remove_crisis(target: Variant) -> void:
	VillainRules.remove_crisis(self, target)


func advance_plot(amount: int) -> void:
	VillainTurn.advance_plot(self, amount)


func _start_hero_turn() -> void:
	HeroTurn.start(self)


func _after_ambush() -> void:
	HeroTurn.after_ambush(self)


func _draw_for_turn() -> void:
	HeroTurn.draw_for_turn(self)


func _random_card() -> void:
	HeroTurn.random_card(self)


func _play_card(index: int) -> void:
	HeroTurn.play_card(self, index)


func remaining(sym: String) -> int:
	return HeroActions.remaining(self, sym)


func _pool_has(sym: String) -> bool:
	return HeroActions._pool_has(self, sym)


func move_targets() -> Dictionary:
	return HeroActions.move_targets(self)


func _threat_cost(loc: LocationState, sym: String) -> int:
	return HeroActions._threat_cost(self, loc, sym)


func _person_cost(loc: LocationState, token: String, slot := -1) -> int:
	return HeroActions._person_cost(self, loc, token, slot)


func _can_remove(loc: LocationState, token: String, sym: String, slot: int = -1) -> bool:
	return HeroActions._can_remove(self, loc, token, sym, slot)


func _update_hunter_slot(loc_index: int, slot: int) -> void:
	HeroActions._update_hunter_slot(self, loc_index, slot)


func _finish_hero_turn(played: bool) -> void:
	HeroTurn.finish(self, played)


func special_unavailable_reason() -> String:
	return HeroActions.special_unavailable_reason(self)


func get_actions() -> Array:
	return HeroActions.get_actions(self)


func perform(action: Dictionary) -> void:
	if is_busy() or refuses():
		return
	# Only an offered action is played and written to the journal (saves, replays
	# and later network play never carry a move the rules did not allow).
	if not HeroActions.offered(self, action):
		return
	TurnUndo.before_action(self, action)
	if action.get("kind") != "attack_thug" or phase != Phase.HERO_ACTIONS or active_hero() == null:
		_clear_rapid_attacks()
	else:
		_rapid_attack_hero = active_hero().index
		_rapid_attack_location = active_hero().location
		_rapid_attack_window = true
	journal.append({"action": action.duplicate(true)})
	decided.emit(journal.back())
	_exec_step(_do_action.bind(action))
	process()


func _clear_rapid_attacks() -> void:
	RapidAttacks._clear_rapid_attacks(self)


func can_queue_rapid_attack(slot: int) -> bool:
	return RapidAttacks.can_queue_rapid_attack(self, slot)


## Replay viewer: applies one recorded journal entry while players are locked out.
func replay_entry(entry: Dictionary) -> void:
	unlocked(ChoicePoint.play.bind(self, entry))


## Whoever has the say while players are locked out (replay viewer, bot) decides in `act`.
func unlocked(act: Callable) -> void:
	_replaying = true
	act.call()
	_replaying = false


func queue_rapid_attack_from_previous_slot(slot: int) -> bool:
	return not locked() and RapidAttacks.queue_rapid_attack_from_previous_slot(self, slot)


func queue_rapid_attack(slot: int) -> bool:
	return not locked() and RapidAttacks.queue_rapid_attack(self, slot)


func _drain_rapid_attacks() -> void:
	RapidAttacks._drain_rapid_attacks(self)


func _do_action(a: Dictionary) -> void:
	HeroActions._do_action(self, a)


func _use_location(loc: LocationState, h: HeroState) -> void:
	HeroActions._use_location(self, loc, h)


func move_hero(h: HeroState, to: int, note := "") -> void:
	HeroActions.move_hero(self, h, to, note)


func defeat_thug(loc_index: int) -> void:
	MissionRules.defeat_thug(self, loc_index)


func _record_defeat_thug(loc_index: int, slot: int, piece := Sym.THUG) -> void:
	MissionRules._record_defeat_thug(self, loc_index, slot, piece)


func rescue_civilian(loc_index: int) -> void:
	MissionRules.rescue_civilian(self, loc_index)


func _record_rescue_civilian(loc_index: int, slot: int) -> void:
	MissionRules._record_rescue_civilian(self, loc_index, slot)


func contribute_threat(loc: LocationState, symbol: String, field := -1) -> bool:
	return MissionRules.contribute_threat(self, loc, symbol, field)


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


## A queued step of a hero guard (EffectLibrary.register_guard); `amount` is the
## damage it handles. Kept on the controller so queued steps name the hero first.
func _guard_step(h: HeroState, amount: int, id: String) -> void:
	var step := effects.guard_step(id)
	if step.is_valid():
		step.call(self, h, amount)


func protects_last_card(h: HeroState) -> bool:
	return HeroDamage.protects_last_card(self, h)


func _discard_for_damage(h: HeroState, step := 1, steps := 1, unavoidable := false) -> void:
	HeroDamage._discard_for_damage(self, h, step, steps, unavoidable)


func _discard_card(index: int, h: HeroState) -> void:
	HeroDamage._discard_card(self, index, h)


func _knock_out(h: HeroState) -> void:
	HeroDamage._knock_out(self, h)


func training_command(command: Dictionary) -> void:
	TrainingTools.training_command(self, command)


func _do_training(command: Dictionary) -> void:
	TrainingTools._do_training(self, command)


func revealed_top_plan() -> MasterPlanCard:
	return VillainTurn.revealed_top_plan(self)



