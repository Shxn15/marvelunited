class_name HeroActions
extends RefCounted
## The active hero's actions: what is legal (get_actions), what it costs and how
## it resolves (do_action), including movement, remote actions and location actions.

const ActionRules := preload("res://scripts/core/action_rules.gd")
const VillainRules := preload("res://scripts/core/villain_rules.gd")


## Joker bleiben ein gemeinsamer Vorrat. Sie zählen bei der Reichweite mit,
## im Tableau aber nur einmal. Erhaltene Marker sind sofort einsetzbar.
static func remaining(g: GameController, sym: String) -> int:
	if g.phase != GameController.Phase.HERO_ACTIONS:
		return 0
	if sym == Sym.WILD and barred(g, sym):
		return 0
	return ActionRules.remaining(g.turn, usable_tokens(g), sym)


## The action tokens the active hero may spend (Saw That Coming forbids them).
static func usable_tokens(g: GameController) -> Dictionary:
	return {} if g.super_villain != null and g.super_villain.tokens_frozen else g.active_hero().tokens


## Whether the active hero cannot perform `sym` actions this turn (Passives no_*_actions).
static func barred(g: GameController, sym: String) -> bool:
	return sym in g.turn.get("barred", []) or (sym == Sym.ATTACK and g.turn.get("no_attack_actions", false))


static func _pool_has(g: GameController, sym: String) -> bool:
	if barred(g, sym):
		return false
	return remaining(g, sym) + remaining(g, Sym.WILD) > 0


## Jeder verlassene Ort zählt. Eine Falle kann die längere Route billiger machen.
static func move_targets(g: GameController) -> Dictionary:
	if g.is_busy() or g.phase != GameController.Phase.HERO_ACTIONS or barred(g, Sym.MOVE):
		return {}
	if g.sentinels and g.sentinels.captive == g.active_hero():
		return {}
	var budget := remaining(g, Sym.MOVE) + remaining(g, Sym.WILD)
	var blocked := g.villain.behaviour.blocked_location(g)
	var targets := ActionRules.move_targets(g.locations, g.active_hero().location, budget, blocked)
	if g.turn.get("astral_projection", false):
		for loc in g.locations:
			if loc.index in [g.active_hero().location, blocked]:
				continue
			for origin in g.neighbors(loc.index):
				var cost := 2 if g.locations[origin].has_passive("entangling_trap") else 1
				if cost <= budget:
					targets[loc.index] = mini(cost, int(targets.get(loc.index, cost)))
	if not g.ongoing(g.active_hero(), "teleport_moves").is_empty():
		var cost := 2 if g.locations[g.active_hero().location].has_passive("entangling_trap") else 1
		for loc: LocationState in g.locations:
			if cost <= budget and loc.index not in [g.active_hero().location, blocked]:
				targets[loc.index] = cost
	# Entry and passenger effects resolve after each individual move.
	if g.turn.get("speed_rescue", false) or g.turn.get("speed_fight", false) or g.turn.get("speed_passengers", false) or g.turn.get("radar_sense", false):
		for i in targets.keys():
			if not g.is_adjacent(g.active_hero().location, i):
				targets.erase(i)
	return targets


static func _can_free_hostage(g: GameController, h: HeroState) -> bool:
	return not barred(g, Sym.HEROIC) and g.villain.hostages > 0 and g.villain.location == h.location and remaining(g, Sym.HEROIC) + remaining(g, Sym.WILD) >= 2


static func _threat_cost(g: GameController, loc: LocationState, sym: String) -> int:
	if barred(g, sym):
		return 0
	if g.villain.behaviour.protects_threats(g) or not loc.has_active_threat() or sym not in Sym.ALL:
		return 0
	if loc.threat.henchman:
		if sym == Sym.HEROIC:
			return loc.threat.heroic_cost
		if not g.can_hit_henchman(loc):
			return 0
	return 1 if loc.threat.needs(sym) else 0


static func _can_clear_crisis(g: GameController, loc: LocationState, symbol: String) -> bool:
	return (g.prelude != null or (g.villain.protected_by_location_crises and loc.tokens.is_empty())) \
		and g.crisis_tokens.has(loc) and symbol in [Sym.ATTACK, Sym.HEROIC] and _pool_has(g, symbol)


## Without a `slot` the cost of the one that an effect would take.
static func _person_cost(g: GameController, loc: LocationState, token: String, slot := -1) -> int:
	var kind := Sym.THUG if token == Sym.DOOMBOT else token
	var cost := g.villain.behaviour.person_cost(g, loc, token, ActionRules.person_cost(loc, kind))
	return g.villain.behaviour.slot_cost(loc, slot if slot >= 0 else loc.find_token(token), cost)


static func _can_remove(g: GameController, loc: LocationState, token: String, sym: String, slot: int = -1) -> bool:
	if barred(g, sym):
		return false
	if slot < 0:
		slot = _preferred_person_slot(g, loc, token)
	return loc.matches(slot, token) and remaining(g, sym) + remaining(g, Sym.WILD) >= _paid_person_cost(g, loc, token, slot)


static func _preferred_person_slot(g: GameController, loc: LocationState, token: String) -> int:
	var target: Dictionary = g.turn.get("hunter_target", {})
	if token == Sym.THUG and target.get("kind") == "thug" and target.get("location") == loc.index:
		var slot := int(target.get("slot", -1))
		if loc.matches(slot, token):
			return slot
	return loc.find_token(token)


static func _hunter_multiplier(g: GameController, loc: LocationState, kind: String, slot: int = -1) -> int:
	var target: Dictionary = g.turn.get("hunter_target", {})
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


static func _paid_person_cost(g: GameController, loc: LocationState, token: String, slot: int) -> int:
	var cost := _person_cost(g, loc, loc.tokens[slot] if loc.matches(slot, token) else token, slot)
	if token == Sym.THUG and _hunter_multiplier(g, loc, "thug", slot) == 2:
		return ceili(cost / 2.0)
	return cost


static func _update_hunter_slot(g: GameController, loc_index: int, slot: int) -> void:
	var target: Dictionary = g.turn.get("hunter_target", {})
	if slot < 0 or target.get("kind") != "thug" or target.get("location") != loc_index:
		return
	var chosen := int(target.get("slot", -1))
	if chosen == slot:
		g.turn["hunter_target"] = {}
	elif chosen > slot:
		target["slot"] = chosen - 1


## Kartensymbol vor Joker, erst danach gespeicherte Aktionsmarker verbrauchen.
static func _pay(g: GameController, sym: String, prefer_wild := false, exact_first := false) -> String:
	g.challenges.observe(g, sym)
	if sym in [Sym.HEROIC, Sym.ATTACK]:
		# Heroic and attack actions per location this turn (Mojoverse).
		var done: Dictionary = g.turn.get("performed_at", {})
		var here := g.active_hero().location
		done[here] = int(done.get(here, 0)) + 1
		g.turn["performed_at"] = done
	if sym == Sym.ATTACK:
		g.turn["attack_action_used"] = true
	return ActionRules.pay(g.turn, usable_tokens(g), sym, prefer_wild, exact_first)


## A special action must have a legal target and must not silently disappear.
static func special_unavailable_reason(g: GameController) -> String:
	if g.phase != GameController.Phase.HERO_ACTIONS or g.turn.is_empty() or g.turn.get("special_used", true):
		return "Keine ungenutzte Spezialfähigkeit."
	var card: HeroCard = g.turn.card
	return HeroEffects.unavailable_reason(g, card, g.active_hero())


## Liste aller gerade erlaubten Aktionen (fuer UI-Buttons, KI oder Netzwerk).
static func get_actions(g: GameController) -> Array:
	var actions: Array = []
	if g.is_busy():
		return actions
	var h := g.active_hero()
	if h == null:
		return actions
	var loc: LocationState = g.locations[h.location]
	if g.phase == GameController.Phase.HERO_PLAY:
		var forced := h.forced_card()
		for i in h.hand.size() if forced < 0 else [forced]:
			actions.append({"kind": "play", "index": i, "label": "Spielen: " + h.hand[i].name})
		return actions
	if g.phase != GameController.Phase.HERO_ACTIONS:
		return actions

	if g.sentinels and g.sentinels.captive == h:
		if _pool_has(g, Sym.MOVE):
			actions.append({"kind":"escape", "label":"Aus dem Griff befreien", "symbol":Sym.MOVE})
		actions.append({"kind":"end_turn", "use_location":false, "label":"Zug gefangen beenden"})
		return actions
	actions.append_array(g.gauntlet.actions(g))
	if g.six:
		actions.append_array(g.six.actions(g, h.location))
	if loc.hidden_threat:
		for s in Sym.ACTIONS:
			if _pool_has(g, s):
				actions.append({"kind":"reveal_threat","symbol":s,"label":"Gefahr aufdecken · " + Sym.label(s)})
	var targets := move_targets(g)
	for n in targets:
		actions.append({"kind": "move", "to": n, "cost": targets[n], "label": "Nach %s" % g.locations[n].name})
	if _pool_has(g, Sym.ATTACK):
		if _can_remove(g, loc, Sym.THUG, Sym.ATTACK):
			var slot := _preferred_person_slot(g, loc, Sym.THUG)
			actions.append({"kind":"attack_thug", "slot":slot, "cost":_paid_person_cost(g, loc, Sym.THUG, slot), "label":"Angriff · Handlanger besiegen"})
		if g.villain.location == h.location and g.can_damage_villain():
			actions.append({"kind": "attack_villain", "label": "Angriff: %s %d Schaden" % [g.villain.name, _hunter_multiplier(g, loc, "villain")]})
		for c: VillainCompanion in g.figures_at(h.location):
			if g.can_damage_companion(c):
				actions.append(_companion_attack(c))
	if _pool_has(g, Sym.HEROIC):
		if g.challenges.secret and not g.challenges.press.is_empty():
			actions.append({"kind":"journalist", "label":"Journalist versetzen"})
		if g.villain.location == h.location and g.villain.behaviour.heroic_damage() and g.can_damage_villain():
			actions.append({"kind":"heroic_hit", "label":"Heldentat · %s 1 Schaden" % g.villain.name})
	if _can_remove(g, loc, Sym.CIVILIAN, Sym.HEROIC):
		actions.append({"kind":"rescue", "cost":_person_cost(g, loc, Sym.CIVILIAN), "label":"Heldentat · Zivilist retten"})
	if _can_free_hostage(g, h):
		actions.append({"kind":"free_hostage", "cost":2, "label":"Entführten retten · 2 Heldentaten"})
	for sym in [Sym.ATTACK, Sym.HEROIC]:
		if _can_clear_crisis(g, loc, sym):
			actions.append({"kind":"clear_crisis", "symbol":sym, "label":"Krise entfernen · " + Sym.label(sym)})
	if loc.has_active_threat():
		for s in Sym.ALL:
			var cost := _threat_cost(g, loc, s)
			if cost > 0 and remaining(g, s) + remaining(g, Sym.WILD) >= cost:
				var lbl := "%s: Bedrohung \"%s\"" % [Sym.label(s), loc.threat.name]
				if loc.threat.henchman and s == Sym.HEROIC:
					lbl = "%s mit %d Heldentaten besiegen" % [loc.threat.name, cost]
				elif loc.threat.henchman:
					lbl = "Angriff: Scherge \"%s\" %d Schaden" % [loc.threat.name, _hunter_multiplier(g, loc, "henchman")]
				actions.append({"kind": "threat", "symbol": s, "cost":cost, "label": lbl})
	actions.append_array(g.effects.extra_actions(g))
	for symbol in [Sym.ATTACK, Sym.HEROIC, Sym.MOVE]:
		if not _remote_action_options(g, symbol).is_empty():
			actions.append({"kind":"remote_action", "symbol":symbol, "label":"Fernaktion · Ziel wählen"})
	if special_unavailable_reason(g).is_empty():
		actions.append({"kind": "special", "label": "Spezial · " + g.turn["card"].special_text})
	if not loc.mandatory and not g.chaos.at(g, h.location) and LocationEffects.available(g, loc, h):
		actions.append({"kind": "end_turn", "use_location": true, "label": "Zugende · " + loc.end_of_turn_text})
	actions.append({"kind": "end_turn", "use_location": false, "label": "Zug beenden · Pflichtabwurf" if loc.mandatory and loc.end_of_turn_available() else "Zug beenden"})
	return actions


## Fields that tell two offered actions apart; the view may add a slot or use_wild,
## and may leave out a field that only one action of that kind could have.
const IDENTITY := ["index", "to", "symbol", "id", "use_location", "location"]


## Whether `action` is one of the actions get_actions() offers right now, or an action
## at another location that a remote ability offers (Fernaktion).
static func offered(g: GameController, action: Dictionary) -> bool:
	var candidates := get_actions(g)
	if not (g.sentinels and g.sentinels.captive == g.active_hero()) and action.has("location") and g.active_hero() != null and int(action.location) != g.active_hero().location:
		for symbol in [Sym.ATTACK, Sym.HEROIC, Sym.MOVE]:
			for option: Dictionary in _remote_action_options(g, symbol):
				candidates.append(option.value)
	for a: Dictionary in candidates:
		if a.get("kind") == action.get("kind") and _same_fields(a, action):
			return true
	return false


static func _same_fields(offered_action: Dictionary, action: Dictionary) -> bool:
	for key: String in IDENTITY:
		if offered_action.has(key) and action.has(key) and str(offered_action[key]) != str(action[key]):
			return false
	return true


static func _do_action(g: GameController, a: Dictionary) -> void:
	var h := g.active_hero()
	if g.phase != GameController.Phase.HERO_ACTIONS and a.get("kind") != "play":
		return
	var wild := bool(a.get("use_wild", false))
	var remote := int(a.get("location", h.location))
	var uses_reach: bool = remote != h.location and not g.turn.get("astral_projection", false) and remote != int(g.turn.get("reach_location", -1))
	var spent_before := g.turn.get("spent", {}).duplicate() as Dictionary if uses_reach else {}
	match str(a.get("kind", "")):
		"play":
			if g.phase == GameController.Phase.HERO_PLAY and int(a.index) >= 0 and int(a.index) < h.hand.size():
				if g.solo_mode():
					preload("res://scripts/core/solo_mode.gd").choose_hero(g, int(a.index))
				g._play_card(int(a["index"]))
		"escape":
			g.sentinels.escape(g, wild)
		"reveal_threat":
			var loc: LocationState = g.locations[h.location]
			var s := str(a.get("symbol", ""))
			if loc.hidden_threat and s in Sym.ACTIONS and _pool_has(g, s):
				_pay(g, s, wild)
				loc.threat = loc.hidden_threat
				loc.hidden_threat = null
				g.log_msg("  %s deckt %s auf." % [h.name, loc.threat.name])
				g._trigger_threat(loc)
		"weak_spot", "six_attack":
			if not g.six:
				return
			var id := str(a.get("id", ""))
			var m: SixEncounter.Member = g.six.members.get(id)
			var s := str(a.get("symbol", ""))
			if not m or m.health <= 0 or s not in Sym.ACTIONS or not _pool_has(g, s):
				return
			if a.kind == "weak_spot" and h.location == m.location and m.needs(s) >= 0:
				if s == Sym.ATTACK:
					g.turn.attack_action_used = true
				g.challenges.observe(g, s)
				ActionRules.pay(g.turn, h.tokens, s, wild, true)
				g.six.contribute(g, id, s)
			elif a.kind == "six_attack" and s == Sym.ATTACK and m.vulnerable() and _action_reaches(g, m.location, s, "attack_villain"):
				_pay(g, s, wild)
				var marked: Dictionary = g.turn.get("hunter_target", {})
				g.six.hit(g, id, 2 if marked.get("kind") == "six/" + id else 1)
		"power_up":
			var symbol := str(a.get("symbol", ""))
			if symbol in Sym.ACTIONS and g.gauntlet.needs(symbol) and _pool_has(g, symbol):
				if symbol == Sym.ATTACK:
					g.turn["attack_action_used"] = true
				g.challenges.observe(g, symbol)
				ActionRules.pay(g.turn, h.tokens, symbol, wild, true)
				g.gauntlet.contribute(g, symbol)
		"move":
			var target := int(a.get("to", -1))
			var cost := int(move_targets(g).get(target, 0))
			if cost > 0:
				var src := ""
				for step in cost:
					src += _pay(g, Sym.MOVE, wild)
				move_hero(g, h, target, src)
		"remote_action":
			var symbol := str(a.get("symbol", ""))
			var options := _remote_action_options(g, symbol)
			var choose := func(action: Dictionary):
				action.use_wild = wild
				_do_action(g, action)
			g.ask("Fernaktion · Ziel wählen", options, choose, h, "option")
		"attack_thug", "rescue":
			var target := int(a.get("location", h.location))
			var token_symbol := Sym.ATTACK if a.kind == "attack_thug" else Sym.HEROIC
			if not _action_reaches(g, target, token_symbol, a.kind):
				return
			var loc: LocationState = g.locations[target]
			var token := Sym.THUG if a.kind == "attack_thug" else Sym.CIVILIAN
			var symbol := Sym.ATTACK if token == Sym.THUG else Sym.HEROIC
			var slot := int(a.get("slot", _preferred_person_slot(g, loc, token)))
			var cost := _paid_person_cost(g, loc, token, slot)
			var piece: String = loc.tokens[slot] if loc.matches(slot, token) else token
			if uses_reach and cost > 1 and _extended(g, target, symbol):
				return
			if slot >= 0 and _can_remove(g, loc, token, symbol, slot) and loc.remove_token(token, slot):
				var src := ""
				for step in cost:
					src += _pay(g, symbol, wild and step == 0)
				g.log_msg("  %d × %s%s" % [cost, Sym.label(symbol), src])
				if token == Sym.THUG:
					g._rapid_removed_slot = slot
					MissionRules._hit_cue(g, target, slot, h.index, piece)
					g._record_defeat_thug(target, slot, piece)
				else:
					g._record_rescue_civilian(target, slot)
		"free_hostage":
			var target := int(a.get("location", h.location))
			if _action_reaches(g, target, Sym.HEROIC, a.kind) and g.villain.hostages > 0 and g.villain.location == target and remaining(g, Sym.HEROIC) + remaining(g, Sym.WILD) >= 2:
				_pay(g, Sym.HEROIC, wild)
				_pay(g, Sym.HEROIC)
				g.villain.hostages -= 1
				g._record_rescue_civilian(target, -1)
		"clear_crisis":
			var target := int(a.get("location", h.location))
			var symbol := str(a.get("symbol", ""))
			if not _action_reaches(g, target, symbol, a.kind):
				return
			var loc: LocationState = g.locations[target]
			if _can_clear_crisis(g, loc, symbol):
				var source := _pay(g, symbol, wild)
				g.remove_crisis(loc)
				g.log_msg("  %s%s entfernt 1 Krise in %s." % [Sym.label(symbol), source, loc.name])
		"journalist":
			g.challenges.interview(g, wild)
		"heroic_hit":
			var target := int(a.get("location", h.location))
			if g.villain.behaviour.heroic_damage() and g.villain.location == target and _action_reaches(g, target, Sym.HEROIC, a.kind) and _pool_has(g, Sym.HEROIC) and g.can_damage_villain():
				_pay(g, Sym.HEROIC, wild)
				g.damage_villain(1)
		"attack_companion":
			var target := int(a.get("location", h.location))
			for c: VillainCompanion in g.figures_at(target):
				if c.id == str(a.get("id", "")) and _pool_has(g, Sym.ATTACK) and g.can_damage_companion(c) and _action_reaches(g, target, Sym.ATTACK, a.kind):
					g.log_msg("  Angriff%s:" % _pay(g, Sym.ATTACK, wild))
					HeroEffects.note_hit(g, "companion/" + c.id)
					if g.sentinels and c in g.sentinels.units:
						g.sentinels.hit(g, c, 1)
					else:
						g.villain.behaviour.damage_companion(g, c, 1)
		"attack_villain":
			var target := int(a.get("location", h.location))
			if _pool_has(g, Sym.ATTACK) and g.villain.location == target and _action_reaches(g, target, Sym.ATTACK, a.kind) and g.can_damage_villain():
				g.log_msg("  Angriff%s:" % _pay(g, Sym.ATTACK, wild))
				g.damage_villain(_hunter_multiplier(g, g.locations[target], "villain"))
		"threat":
			var s := str(a["symbol"])
			var target := int(a.get("location", h.location))
			if not _action_reaches(g, target, s, a.kind):
				return
			var loc: LocationState = g.locations[target]
			var cost := _threat_cost(g, loc, s)
			if cost > 0 and remaining(g, s) + remaining(g, Sym.WILD) >= cost:
				var src := _pay(g, s, wild)
				if loc.threat.henchman and s == Sym.HEROIC:
					for n in cost - 1:
						_pay(g, s)
					loc.threat.cleared = true
					g._threat_cleared(loc)
					return
				var stamp := loc.threat.next_field(s, int(a.get("field", -1)))
				var multiplier := _hunter_multiplier(g, loc, "henchman") if loc.threat.henchman and s == Sym.ATTACK else 1
				var done := g.contribute_threat(loc, s, stamp)
				if multiplier == 2 and not done:
					done = g.contribute_threat(loc, s)
				if not loc.threat.henchman:
					g.cue({"kind":"heroic_drop","location":loc.index,"stamp":stamp,"cleared":done,"symbol":s})
				if s == Sym.HEROIC and not done and not loc.threat.henchman and g.turn.get("double_threat_heroic", false):
					stamp = loc.threat.next_field(s)
					done = g.contribute_threat(loc, s, stamp)
					g.cue({"kind":"heroic_drop","location":loc.index,"stamp":stamp,"cleared":done,"symbol":s})
				g.log_msg("  %s%s auf \"%s\" (%s)." % [Sym.label(s), src, loc.threat.name, loc.threat.progress_text()])
				if done:
					g._threat_cleared(loc)
		"special":
			if special_unavailable_reason(g).is_empty():
				g.challenges.observe(g, "special")
				g.turn["special_used"] = true
				g.log_msg("  Spezialeffekt: %s" % g.turn["card"].special_text)
				g.queue_effects(g.turn["card"].special_effects, {"hero": h, "location": h.location})
		"end_turn":
			if g.phase != GameController.Phase.HERO_ACTIONS:
				return
			ActionFlow.barrier(g)
			g.phase = GameController.Phase.VILLAIN  # Eingaben sperren, bis der naechste Zug beginnt
			var loc: LocationState = g.locations[h.location]
			g._add_steps([VillainRules.finish_effects.bind(g, h)])
			if g.sentinels and g.sentinels.captive == h:
				g._add_steps([g._finish_hero_turn.bind(true)])
				return
			var borrowed := int(g.turn.get("borrowed", -1))
			if borrowed >= 0:
				g._add_steps([_borrow_location.bind(g, g.locations[borrowed], h)])
			elif g.chaos.at(g, h.location):
				g._add_steps([g.chaos.encounter.bind(g, true, h), g.chaos.offer_location.bind(g, h)])
			elif (loc.mandatory or bool(a.get("use_location", false))) and LocationEffects.available(g, loc, h):
				g._add_steps([g._use_location.bind(loc, h)])
			g._add_steps([g._finish_hero_turn.bind(true)])
		_:
			g.effects.run_action(g, a)
	if uses_reach and spent_before != g.turn.get("spent", {}):
		g.turn["reach_used"] = true


static func _use_location(g: GameController, loc: LocationState, h: HeroState) -> void:
	if not h.ko and h.location == loc.index and LocationEffects.available(g, loc, h):
		g.log_msg("  Ortseffekt %s: %s" % [loc.name, loc.end_of_turn_text])
		g.queue_effects(loc.end_of_turn_effects, {"hero":h, "location":h.location})


## Whether `h` could use the end-of-turn effect of `loc` if he stood there.
static func usable_there(g: GameController, loc: LocationState, h: HeroState) -> bool:
	var home := h.location
	h.location = loc.index
	var usable := not g.chaos.at(g, loc.index) and LocationEffects.available(g, loc, h)
	h.location = home
	return usable


## Remote Possession: as if he were there. He is back afterwards, unless the effect moved him.
static func _borrow_location(g: GameController, loc: LocationState, h: HeroState) -> void:
	if h.ko or not usable_there(g, loc, h):
		return
	var home := h.location
	h.location = loc.index
	g.log_msg("  Ortseffekt %s, als wäre %s dort: %s" % [loc.name, h.name, loc.end_of_turn_text])
	g.queue_effects(loc.end_of_turn_effects, {"hero":h, "location":loc.index})
	g._add_steps([func() -> void:
		if h.location == loc.index:
			h.location = home])


static func move_hero(g: GameController, h: HeroState, to: int, note := "") -> void:
	if g.sentinels and g.sentinels.captive == h:
		return
	if to == g.villain.behaviour.blocked_location(g):
		return
	if g.protected_from_plan(h):
		return
	if g.villain.resolving and g.has_threat_rule("no_villain_turn_moves"):
		g.log_msg("  %s · %s kann sich im Schurkenzug nicht bewegen." % [Passives.card_name(g, "no_villain_turn_moves"), h.name])
		return
	var origin := h.location
	h.location = to
	g.log_msg("  %s bewegt sich nach %s%s." % [h.name, g.locations[to].name, note])
	HeroEffects.on_hero_moved(g, h, origin, to)
	g.villain.behaviour.on_hero_moved(g, h, origin, to)
	for hook: Callable in g.effects.hooks("hero_moved"):
		hook.call(g, h, origin, to)


static func _has_reach(g: GameController, symbol: String) -> bool:
	return symbol in [Sym.ATTACK, Sym.HEROIC] and not g.turn.get("reach_used", false) \
		and (not g.ongoing(g.active_hero(), "extended_reach").is_empty() or not g.ongoing(g.active_hero(), "spider_bots").is_empty())


static func _extended(g: GameController, index: int, symbol: String) -> bool:
	if not _has_reach(g, symbol):
		return false
	var h := g.active_hero()
	# Spider-Bots: one action per turn as if he stood beside one of them.
	if g.locations[index].spider_bots > 0 and not g.ongoing(h, "spider_bots").is_empty():
		return true
	var reach := g.ongoing(h, "extended_reach")
	return not reach.is_empty() and (g.is_adjacent(h.location, index) or int(reach.range) < 0)


static func _action_reaches(g: GameController, target: int, symbol: String, kind: String) -> bool:
	var h := g.active_hero()
	if target < 0 or target >= g.locations.size():
		return false
	if target == h.location or g.turn.get("astral_projection", false):
		return true
	if _extended(g, target, symbol):
		return true
	if target == int(g.turn.get("reach_location", -1)) and symbol in [Sym.ATTACK, Sym.HEROIC]:
		return true
	if not g.turn.get("elongation", false) or symbol != Sym.ATTACK or not g.is_adjacent(h.location, target):
		return false
	return kind in ["attack_thug", "attack_villain", "attack_rider", "attack_companion"] or (kind == "threat" and g.locations[target].has_active_threat() and g.locations[target].threat.henchman)


static func _remote_action_options(g: GameController, symbol: String) -> Array:
	var options := []
	if not g.turn.get("astral_projection", false) and not g.turn.get("elongation", false) and int(g.turn.get("reach_location", -1)) < 0 and not _has_reach(g, symbol):
		return options
	var h := g.active_hero()
	var budget := remaining(g, symbol) + remaining(g, Sym.WILD)
	if budget <= 0 or barred(g, symbol):
		return options
	for loc in g.locations:
		var index: int = loc.index
		if index == h.location:
			continue
		var unlimited: bool = g.turn.get("astral_projection", false) or index == int(g.turn.get("reach_location", -1))
		var limit_one: bool = not unlimited and _extended(g, index, symbol)
		var token := Sym.THUG if symbol == Sym.ATTACK else Sym.CIVILIAN
		var kind := "attack_thug" if symbol == Sym.ATTACK else "rescue"
		if symbol in [Sym.ATTACK, Sym.HEROIC] and _action_reaches(g, index, symbol, kind) and _can_remove(g, loc, token, symbol) and (not limit_one or _person_cost(g, loc, token) <= 1):
			options.append({"label":loc.name + " · " + Sym.label(token), "value":{"kind":kind,"location":index}})
		if g.six and symbol == Sym.ATTACK and _action_reaches(g, index, symbol, "attack_villain"):
			for a in g.six.actions(g, index, true):
				options.append({"label":loc.name + " · " + a.label,"value":a})
		if symbol == Sym.ATTACK and g.riders and _action_reaches(g, index, symbol, "attack_rider") and not g.riders.at(index).is_empty():
			var riders: Array = g.riders.at(index)
			options.append({"label":loc.name + " · " + (riders[0].name if riders.size() == 1 else "Reiter"), "value":{"kind":"attack_rider","location":index}})
		if symbol == Sym.ATTACK and _action_reaches(g, index,symbol,"attack_villain") and g.villain.location == index and g.can_damage_villain():
			options.append({"label":loc.name + " · " + g.villain.name,"value":{"kind":"attack_villain","location":index}})
		if symbol == Sym.ATTACK and _action_reaches(g, index, symbol, "attack_companion"):
			for c: VillainCompanion in g.figures_at(index):
				if g.can_damage_companion(c):
					var attack := _companion_attack(c)
					attack.location = index
					options.append({"label":loc.name + " · " + c.name, "value":attack})
		if symbol == Sym.HEROIC and g.villain.behaviour.heroic_damage() and _action_reaches(g,index,symbol,"heroic_hit") and g.villain.location == index and g.can_damage_villain():
			options.append({"label":loc.name + " · " + g.villain.name,"value":{"kind":"heroic_hit","location":index}})
		if symbol == Sym.HEROIC and _action_reaches(g, index,symbol,"free_hostage") and g.villain.location == index and g.villain.hostages > 0 and budget >= 2 and not limit_one:
			options.append({"label":loc.name + " · Entführten retten","value":{"kind":"free_hostage","location":index}})
		if _action_reaches(g, index,symbol,"threat"):
			var cost := _threat_cost(g, loc, symbol)
			if cost > 0 and budget >= cost and (not limit_one or cost <= 1):
				options.append({"label":loc.name + " · " + loc.threat.name,"value":{"kind":"threat","symbol":symbol,"location":index}})
		if _action_reaches(g, index,symbol,"clear_crisis") and _can_clear_crisis(g, loc,symbol):
			options.append({"label":loc.name + " · Krise entfernen","value":{"kind":"clear_crisis","symbol":symbol,"location":index}})
	return options


static func _companion_attack(c: VillainCompanion) -> Dictionary:
	return {"kind":"attack_companion", "id":c.id, "name":c.name, "symbol":Sym.ATTACK, "art":c.art, "label":"Angriff: %s 1 Schaden" % c.name}
