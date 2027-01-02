class_name VillainTurn
extends RefCounted
## Villain turn: master plan draw and reveal, movement, BAM!, threats, placements
## and overflow. Static rules on the GameController; the controller keeps the queue.

const VillainPlan := preload("res://scripts/core/villain_plan.gd")
const VillainRules := preload("res://scripts/core/villain_rules.gd")


static func _villain_turn(g: GameController) -> void:
	if g.hunting():
		return
	g.hero_cards_since_villain = 0
	g.villain_delay = 0
	g.villain.behaviour.on_villain_turn(g)
	var first: Array = []
	for hook: Callable in g.effects.hooks("villain_turn_start"):
		first.append_array(hook.call(g))
	if first.is_empty():
		_play_plan(g)
	else:
		g.phase = GameController.Phase.VILLAIN
		g._add_steps(first + [g._play_plan])
	g._add_steps([g._villain_turn_end])


## After the plan of a regular villain turn and every extra plan it caused.
static func villain_turn_end(g: GameController) -> void:
	if g.game_over:
		return
	g.villain.behaviour.on_villain_turn_end(g)
	if not g.stunned.is_empty():
		g.stunned.clear()
		g.log_msg("  Die Betäubt-Marker werden abgelegt.")
	for hook: Callable in g.effects.hooks("villain_turn_end"):
		hook.call(g)
	if g.commander != null:
		g.commander.villain_done(g)


static func _draw_plan(g: GameController) -> MasterPlanCard:
	var card: MasterPlanCard = g.villain.deck.draw()
	if card == null and not g.score.is_empty():
		g.finish_score("Der Masterplan ist erschöpft")
	elif card == null:
		g._lose("%s muss eine Masterplan-Karte ziehen, aber das Deck ist leer." % g.villain.name)
	return card


static func _claim_marker(g: GameController, retry: Callable) -> bool:
	if not g.gauntlet.next_marker(g.villain.deck):
		return false
	var marker: MasterPlanCard = g.villain.deck.draw()
	g.gauntlet.take(g, marker.id)
	if g.gauntlet.stones.size() >= 6:
		g._lose("Alle sechs Infinity-Steine sind in %s’ Hand." % g.villain.name)
	else:
		g._add_steps([retry])
	return true


static func blind_plan(g: GameController) -> void:
	if g.hunting():
		return
	if _claim_marker(g, g.blind_plan):
		return
	if g.super_villain != null:
		g.super_villain.lay_blind(g, _lay_blind.bind(g))
		return
	var card := _draw_plan(g)
	if card != null:
		_lay_blind(card, g)


static func _lay_blind(card: MasterPlanCard, g: GameController) -> void:
	var denied := g.skip_next_plan
	g.skip_next_plan = false
	g.next_resistance.clear()
	g.next_spawn_guard = null
	g.next_spawn_block = -1
	g.next_psionic_field = false
	g.next_bam_cancel = false
	g.storyline.append({"type":"villain", "card":card, "facedown":true})
	g.log_msg("  Ein Masterplan wird verdeckt angelegt.")
	if denied:
		plan_skipped(g)
	if not g.score.is_empty() and not _has_normal_plans(g) and not g.villain.resolving:
		g.finish_score("Der letzte Masterplan liegt verdeckt aus")
		return
	g.cue({"kind":"notice", "title":g.villain.name, "message":"Ein zusätzlicher Masterplan wird verdeckt angelegt."})


## A plan was played face down because of skip_next_plan.
static func plan_skipped(g: GameController) -> void:
	for hook: Callable in g.effects.hooks("plan_skipped"):
		hook.call(g)


static func request_plan(g: GameController) -> void:
	if g.hunting():
		return
	if g.super_villain != null:
		# In that mode an extra plan only comes face down out of his hand.
		g._add_steps([g.blind_plan])
		return
	# Finish all steps of the current card before resolving any extra cards.
	g.log_msg("  %s spielt einen zusätzlichen Masterplan." % g.villain.name)
	if g.villain.resolving:
		g.villain.extra_plans += 1
	elif g.phase in [GameController.Phase.HERO_PLAY, GameController.Phase.HERO_ACTIONS]:
		g._add_steps([g._play_plan, g._restore_turn.bind(g.phase)])
	else:
		g._add_steps([g._play_plan])


static func _restore_turn(g: GameController, previous: GameController.Phase) -> void:
	g.phase = previous
	if not g.active_hero().ko:
		g.turn_started.emit(g.active_hero().id, g.active_hero().name)


static func _play_plan(g: GameController) -> void:
	g.phase = GameController.Phase.VILLAIN
	g.villain.behaviour.start_plan()
	if _claim_marker(g, g._play_plan):
		return
	if g.super_villain != null:
		g.super_villain.play(g)
		return
	var card := _draw_plan(g)
	if card != null:
		use_plan(g, card)


static func use_plan(g: GameController, card: MasterPlanCard) -> void:
	if g.skip_next_plan:
		g.skip_next_plan = false
		g.next_resistance.clear()
		g.next_spawn_guard = null
		g.next_spawn_block = -1
		g.next_psionic_field = false
		g.next_bam_cancel = false
		g.turn_started.emit(g.villain.id, g.villain.name)
		g.storyline.append({"type":"villain", "card":card, "facedown":true})
		var title := str(g.effect_titles.get("skip_next_plan", ""))
		g.log_msg("  %s · Masterplan verdeckt, ohne Effekt." % title)
		g.cue({"kind":"notice", "title":title, "message":"Der Masterplan wird verdeckt gespielt."})
		plan_skipped(g)
		g._add_steps([g._end_plan])
		return
	if g.plan_luck_hero != null:
		var chooser := g.plan_luck_hero
		g.plan_luck_hero = null
		var has_replacement: bool = g.villain.deck.cards.any(func(c): return not g.gauntlet.marker(c))
		if has_replacement:
			var choose := func(replace: bool):
				if replace:
					g.villain.deck.put_bottom(card)
					g._add_steps([g._play_plan])
				else:
					_resolve_revealed_plan(g, card)
			g.ask(chooser.name + " · " + card.describe(), [{"label":"Masterplan behalten","value":false,"art":card.art},{"label":"Unter das Deck legen und neu ziehen","value":true,"art":card.art}], choose, chooser, "masterplan")
			return
	_resolve_revealed_plan(g, card)


static func _resolve_revealed_plan(g: GameController, card: MasterPlanCard) -> void:
	if g.riders:
		g.riders.revealed(card)
	g.plan_resistance = g.next_resistance
	g.next_resistance = []
	g.plan_spawn_guard = g.next_spawn_guard
	g.next_spawn_guard = null
	g.plan_spawn_block = g.next_spawn_block
	g.next_spawn_block = -1
	g.plan_psionic_field = g.next_psionic_field
	g.next_psionic_field = false
	g.plan_bam_cancel = g.next_bam_cancel
	g.next_bam_cancel = false
	g.psionic_protected.clear()
	g.villain.resolving = true
	g.turn_started.emit(g.villain.id, g.villain.name)
	g.storyline.append({"type": "villain", "card": card})
	for effect in card.special_effects:
		if effect.op == "goblin_formula":
			g.villain.health += 1
			g.villain.max_health += 1
	g.log_msg("[color=#ff8a80][b]Schurkenzug:[/b] %s spielt \"%s\".[/color]" % [g.villain.name, card.name])
	g.villain_card_played.emit(card)
	g.cue({"kind":"reveal","card":card})
	for hook: Callable in g.effects.hooks("plan_revealed"):
		g._add_steps([hook.bind(g)])
	if g.super_villain != null:
		g._add_steps([SuperVillainCards.begin.bind(g, g.super_villain)])
	if g.six:
		g.six.plan(g, card)
		return
	g._add_steps([
		g._villain_move.bind(card),
		g._villain_bam.bind(card),
		g._villain_special.bind(card) if card.special_before_spawn else g._villain_spawn.bind(card),
		g._villain_spawn.bind(card) if card.special_before_spawn else g._villain_special.bind(card),
		g._end_plan,
	])


static func _end_plan(g: GameController) -> void:
	g.plan_spawn_guard = null
	g.plan_spawn_block = -1
	g.plan_psionic_field = false
	g.plan_bam_cancel = false
	g.psionic_protected.clear()
	g.villain.resolving = false
	g.plan_resistance.clear()
	g.resolving_special = false
	if g.riders and g.riders.unleashed:
		# Close the current turn before starting another, even for an extra
		# master plan drawn during a hero action.
		if g._villain_turn_end not in g._queue:
			g._add_steps([g._villain_turn_end])
	elif not g.score.is_empty() and not _has_normal_plans(g):
		g.finish_score("Deadpool hat genug und zieht ab")
	elif g.villain.invulnerable and not g.villain.missions_win and not g.prelude and not _has_normal_plans(g):
		g._win("%ss letzter Masterplan ist überstanden." % g.villain.name)
	elif g.villain.extra_plans > 0:
		g.villain.extra_plans -= 1
		g._add_steps([g._play_plan])


static func _villain_move(g: GameController, card: MasterPlanCard) -> void:
	# A stone has no movement icon, including no "move zero" arrival.
	if card.movement != "stone" and not (g.riders and g.riders.unleashed):
		VillainRules.move(g, card if g.super_villain == null else SuperVillainCards.moved(g.super_villain, card))


static func _arrive(g: GameController, destination: int, distance: int, direction: int, message: String) -> void:
	var origin := g.villain.location
	g.villain.location = destination
	g.villain.steps_moved = distance
	var loc: LocationState = g.locations[destination]
	g.villain.behaviour.on_villain_moved(g, origin, distance, direction)
	g.cue({"kind":"move","from":origin,"steps":distance,"direction":direction,"message":message})
	if distance > 0:
		g.log_msg("  %s bewegt sich %d Ort(e) nach %s." % [g.villain.name, distance, loc.name])
	elif origin == destination:
		g.log_msg("  %s bleibt in %s." % [g.villain.name, loc.name])
	else:
		g.log_msg("  %s erscheint in %s." % [g.villain.name, loc.name])
	ends_move(g, destination)
	if loc.has_active_threat() and loc.threat.trigger == "villain_arrives":
		g.log_msg("  Bedrohung \"%s\" wird ausgelöst." % loc.threat.name)
		g._add_steps([g._trigger_threat.bind(loc)])
	after_arrival(g, destination, distance)


static func ends_move(g: GameController, destination: int) -> void:
	for hook: Callable in g.effects.hooks("villain_ends_move"):
		hook.call(g, destination)
	if g.super_villain != null and g.villain.resolving:
		SuperVillainCards.arrived(g, g.super_villain, destination)


static func after_arrival(g: GameController, destination: int, distance: int) -> void:
	for hook: Callable in g.effects.hooks("villain_arrived"):
		hook.call(g, destination)
	g.chaos.arrival(g, destination, distance)


static func _villain_bam(g: GameController, card: MasterPlanCard) -> void:
	if not card.bam or g.plan_bam_cancel:
		return
	if g.super_villain != null and g.super_villain.now == "now_you_see_me":
		SuperVillainCards.bam_next_door(g, trigger_bam.bind(g, true))
	else:
		trigger_bam(g, true)


static func trigger_bam(g: GameController, include_threats: bool) -> void:
	var shielded := not g.bam_shields.is_empty() and not g.bam_shield_active
	if shielded:
		g.bam_shield_active = true
	if stunned(g, g.villain):
		g.log_msg("  %s ist betäubt: das BAM! entfällt." % g.villain.name)
	else:
		g.log_msg("  [color=#ffd54f][b]BAM![/b][/color] %s" % g.villain.bam_text)
		g.cue({"kind":"bam","message":g.villain.bam_text,"printed":include_threats})
		g.queue_effects(g.villain.bam_effects, {"location": g.villain.location, "printed":include_threats})
		for bam: Dictionary in g.villain.behaviour.inherited_bams(g):
			g._add_steps([_inherited_bam.bind(g, bam, include_threats)])
	if include_threats and g.riders:
		g._add_steps([g.riders.ordered_bam.bind(g)])
	elif include_threats:
		# Snapshot before resolving the dashboard (Green Goblin may add a new threat).
		var first := 0 if g.villain.bam_threats_from_board_start else g.villain.location
		for offset in g.locations.size():
			var loc: LocationState = g.locations[(first + offset) % g.locations.size()]
			if loc.has_active_threat() and loc.threat.trigger == "bam":
				if stunned(g, loc.threat):
					g.log_msg("  %s ist betäubt: sein BAM! entfällt." % loc.threat.name)
					continue
				g.log_msg("  BAM! auf Bedrohung \"%s\" (%s)." % [loc.threat.name, loc.name])
				g._add_steps([g._trigger_threat.bind(loc)])
	if shielded:
		g._add_steps([g._end_bam_shield])


## The BAM! line of a villain defeated earlier; "the villain" on it is the current one.
static func _inherited_bam(g: GameController, bam: Dictionary, printed: bool) -> void:
	g.log_msg("  [color=#ffd54f][b]BAM![/b][/color] %s · %s" % [bam.name, bam.text])
	g.cue({"kind":"bam","message":bam.text,"printed":printed,"inherited":bam.name})
	g.queue_effects(bam.effects, {"location": g.villain.location, "printed":printed})


## After the BAM! that met a shield: the heroes it spared lose their shield.
static func end_bam_shield(g: GameController) -> void:
	g.bam_shield_active = false
	for h in g.bam_shield_used:
		g.bam_shields.erase(h)
	g.bam_shield_used.clear()


## A Stunned villain or henchman skips its BAM! during the villain turn.
static func stunned(g: GameController, who: Object) -> bool:
	return g.phase == GameController.Phase.VILLAIN and who in g.stunned


static func _trigger_threat(g: GameController, loc: LocationState) -> void:
	if loc not in g.locations or not loc.has_active_threat():
		return
	var t := loc.threat
	g.cue({"kind":"effect","title":t.name,"location":loc.index,"message":t.text,"art":t.art,"trigger":t.trigger})
	var context := {"location": loc.index, "threat": t}
	if t.trigger in ["hero_starts", "reveal"]:
		context.hero = g.active_hero()
	g.queue_effects(t.effects, context)


static func _villain_spawn(g: GameController, card: MasterPlanCard) -> void:
	if not g.villain.in_play:
		return
	if g.super_villain != null and g.super_villain.now == "misdirection":
		SuperVillainCards.split(g, VillainPlan.placements(card, g.villain.location, g.locations.size()), {})
		return
	var steps := []
	var overflowed := {}
	for placement in VillainPlan.placements(card, g.villain.location, g.locations.size()):
		if g.villain.behaviour.changes_ring():
			steps.append(_place_at.bind(g, g.locations[placement.location], placement, overflowed))
		else:
			steps.append(g.place_token.bind(placement.location, placement.token, placement.key, overflowed))
	if not steps.is_empty() and not g.villain.behaviour.changes_ring():
		g._collecting_placements = true
		steps.append(g._publish_placements)
	g._add_steps(steps)


static func _place_at(g: GameController, loc: LocationState, placement: Dictionary, overflowed: Dictionary) -> void:
	if loc in g.locations:
		g.place_token(loc.index, placement.token, placement.key, overflowed)


static func _publish_placements(g: GameController) -> void:
	g._collecting_placements = false
	for event in g._placement_cues:
		g.cue(event)
	g._placement_cues.clear()


static func _villain_special(g: GameController, card: MasterPlanCard) -> void:
	if card.special_effects.is_empty():
		return
	g.cue({"kind":"effect","title":card.name,"location":g.villain.location,"message":card.special_text,"art":card.art,"trigger":"special"})
	g.log_msg("  Spezialeffekt: %s" % card.special_text)
	g.resolving_special = not g.plan_resistance.is_empty()
	g.queue_effects(card.special_effects, {"location": g.villain.location})
	if g.resolving_special:
		g._add_steps([func(): g.resolving_special = false])


static func _blocks_plan_spawn(g: GameController, loc_index: int, token: String) -> bool:
	if token not in [Sym.THUG, Sym.DOOMBOT, Sym.CIVILIAN]:
		return false
	return (g.plan_spawn_guard != null and g.plan_spawn_guard.location == loc_index) or g.plan_spawn_block == loc_index


static func place_token(g: GameController, loc_index: int, token: String, spawn_key := "", overflowed: Dictionary = {}) -> void:
	if g.game_over or _blocks_plan_spawn(g, loc_index, token):
		return
	# Group identical placements at a location (one bonus per source, never recursive).
	var bonus_key := "bonus_%d_%s" % [loc_index, token]
	if not overflowed.has(bonus_key):
		var extra := g.villain.behaviour.extra_placements(g, loc_index, token)
		if extra > 0:
			overflowed[bonus_key] = true
			for i in extra:
				g._add_steps([g.place_token.bind(loc_index, token, spawn_key, overflowed)])
	token = g.villain.behaviour.placement_piece(g, token)
	var origin := loc_index
	if g.villain.overflow_clockwise:
		for step in g.locations.size():
			if g.locations[loc_index].free_slots() > 0:
				break
			g.challenges.overflow(g, g.locations[loc_index], overflowed)
			loc_index = (loc_index + 1) % g.locations.size()
	if _blocks_plan_spawn(g, loc_index, token):
		return
	if origin != loc_index:
		g.log_msg("  Überlauf in %s → %s." % [g.locations[origin].name, g.locations[loc_index].name])
	var loc: LocationState = g.locations[loc_index]
	if loc.add_token(token):
		token = loc.tokens.back()
		g.cue({"kind":"drop","location":loc_index,"origin":origin,"slot":loc.tokens.size()-1,"token":token,"spawn_key":spawn_key})
		g.log_msg("  +1 %s in %s." % [Sym.label(token), loc.name])
		if g.villain.full_board_loss and g.locations.all(func(l): return l.free_slots() == 0):
			g._lose("Alle Orte sind vollständig belegt.")
	else:
		if not g.villain.overflow_only.is_empty() and token != g.villain.overflow_only:
			if g.challenges.takeover_limit:
				g.challenges.takeover(g, token)
			return
		var per_token := g.villain.overflow_counts_each_token(token, loc)
		var key: Variant = loc if g.villain.behaviour.changes_ring() else loc_index
		if not per_token and overflowed.has(key):
			if g.challenges.takeover_limit:
				g.challenges.takeover(g, token)
			return
		if not per_token:
			overflowed[key] = true
		var overflow := _overflow.bind(g, loc, token, spawn_key, origin, overflowed)
		if g.super_villain == null or not SuperHeroCards.holds_crowd(g, loc_index, overflow):
			overflow.call()


static func _overflow(g: GameController, loc: LocationState, token: String, spawn_key: String, origin: int, overflowed: Dictionary) -> void:
	var loc_index := loc.index
	g.log_msg("  [color=#ffab40]Überlauf in %s![/color] %s" % [loc.name, g.villain.overflow_text])
	g.cue({"kind":"overflow", "location":loc_index, "token":token, "message":g.villain.overflow_text, "spawn_key":spawn_key, "origin":origin})
	g.challenges.overflow(g, loc, overflowed)
	g.queue_effects(g.villain.overflow_effects, {"location": loc_index, "token":token})
	if g.challenges.takeover_limit:
		g._add_steps([g.challenges.takeover.bind(g, token)])


static func advance_plot(g: GameController, amount: int) -> void:
	if g.villain.plot_max <= 0 or g.game_over or amount <= 0:
		return
	var previous := g.villain.plot_value
	g.villain.plot_value = mini(g.villain.plot_max, previous + amount)
	g.cue({"kind":"plot", "from":previous, "to":g.villain.plot_value})
	g.log_msg("  %s-Leiste: %d/%d" % [g.villain.plot_name, g.villain.plot_value, g.villain.plot_max])
	if g.villain.plot_value >= g.villain.plot_max:
		g._lose("%s hat seinen Plan vollendet (%s-Leiste voll)." % [g.villain.name, g.villain.plot_name])


static func revealed_top_plan(g: GameController) -> MasterPlanCard:
	if g.villain == null or g.villain.protected_plan_deck or g.villain.deck.is_empty():
		return null
	if g.open_plan != null and g.villain.deck.cards[0] == g.open_plan:
		return g.open_plan
	for entry in g.storyline:
		if entry.get("type") == "hero" and not entry.get("facedown", false):
			var card: HeroCard = entry.card
			if card.special_effects.any(func(effect): return effect.get("op") == "orb_agamotto"):
				var plan: MasterPlanCard = g.villain.deck.cards[0]
				if not g.gauntlet.marker(plan):
					return plan
	return null


static func _has_normal_plans(g: GameController) -> bool:
	return g.villain.deck.cards.any(func(c): return not g.gauntlet.marker(c)) or (g.super_villain != null and not g.super_villain.hand.is_empty())
