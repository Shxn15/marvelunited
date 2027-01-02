class_name MissionRules
extends RefCounted
## Results of hero actions: defeating thugs, rescuing civilians, clearing threats,
## damaging the villain and the mission progress they feed.

const VillainPlan := preload("res://scripts/core/villain_plan.gd")


static func setup(g: GameController) -> void:
	for m: Dictionary in g.scenario.get("missions", []):
		g.missions.append({
			"id": str(m.get("id", "")),
			"name": str(m.get("name", "")),
			"counter": str(m.get("counter", "")),
			"slots": int(g.challenges.SLOTS[m.counter]) if g.challenges.plan_b else int(m.get("slots", 1)),
			"progress": 0,
			"complete": false,
		})


static func defeat_thug(g: GameController, loc_index: int) -> void:
	var loc: LocationState = g.locations[loc_index]
	var slot := loc.find_token(Sym.THUG)
	if slot < 0:
		return
	var piece: String = loc.tokens[slot]
	if loc.remove_token(Sym.THUG, slot):
		_hit_cue(g, loc_index, slot, -1, piece)
		_record_defeat_thug(g, loc_index, slot, piece)


static func _hit_cue(g: GameController, location: int, slot: int, hero: int, piece: String) -> void:
	var hit := {"kind":"thug_hit", "location":location, "slot":slot, "hero":hero}
	if piece != Sym.THUG:
		hit.piece = piece
	g.cue(hit)


static func _record_defeat_thug(g: GameController, loc_index: int, slot: int, piece := Sym.THUG) -> void:
	g.defeated_total += 1
	g.villain.behaviour.on_thug_defeated(g, loc_index, piece)
	g._update_hunter_slot(loc_index, slot)
	if g.turn.get("thug_move_reward", false) and not g.villain.resolving and g.active_hero() != null:
		g.active_hero().tokens[Sym.MOVE] += 1
	g.log_msg("  %s in %s besiegt." % [Sym.label(piece), g.locations[loc_index].name])
	_mission_progress(g, Sym.THUG, loc_index, slot, g.villain.behaviour.mission_piece(piece))


static func rescue_civilian(g: GameController, loc_index: int) -> void:
	var slot: int = g.locations[loc_index].tokens.find(Sym.CIVILIAN)
	if g.locations[loc_index].remove_token(Sym.CIVILIAN):
		_record_rescue_civilian(g, loc_index, slot)


static func _record_rescue_civilian(g: GameController, loc_index: int, slot: int) -> void:
	g.rescued_total += 1
	g._update_hunter_slot(loc_index, slot)
	if g.turn.get("rescue_move_reward", false) and not g.villain.resolving and g.active_hero() != null:
		g.active_hero().tokens[Sym.MOVE] += 1
	g.log_msg("  Zivilist in %s gerettet." % g.locations[loc_index].name)
	# After the ninth rescue there is no longer a destination on the dashboard.
	if not _mission_progress(g, Sym.CIVILIAN,loc_index,slot):
		g.cue({"kind":"rescue","location":loc_index,"slot":slot})


## Both paid attacks and card effects pass through here. Snapshot each hit
## before a multi-hit special can reduce the same henchman to zero.
static func contribute_threat(g: GameController, loc: LocationState, symbol: String, field := -1) -> bool:
	if g.villain.behaviour.protects_threats(g) or not loc.has_active_threat() or not loc.threat.needs(symbol) or (loc.threat.henchman and not g.can_hit_henchman(loc)):
		return false
	if loc.threat.henchman and symbol == Sym.ATTACK:
		HeroEffects.note_hit(g, "henchman/" + loc.threat.id)
	var tough: bool = g.villain.behaviour.henchmen_ignore_first_damage(g) or loc.threat.passives.has("ignores_first_hit")
	if loc.threat.henchman and symbol == Sym.ATTACK and tough and not g.villain.resolving:
		var shielded: Array = g.turn.get("henchmen_shielded", [])
		if loc.threat not in shielded:
			shielded.append(loc.threat)
			g.turn["henchmen_shielded"] = shielded
			g.log_msg("  %s ignoriert den ersten Treffer." % loc.threat.name)
			return false
	var threat := loc.threat
	var done := threat.contribute(symbol, field)
	if loc.threat.henchman and symbol == Sym.ATTACK:
		var hero := g.active_hero()
		g.cue({"kind":"henchman_hit","location":loc.index,"health":loc.threat.remaining_health(),
			"hero":hero.index if hero and hero.location == loc.index else -1,"cleared":done})
		g.villain.behaviour.on_henchman_damaged(g, loc, threat)
	return done


static func _threat_cleared(g: GameController, loc: LocationState) -> void:
	g.crisis_tokens.erase(loc.threat)
	if g.super_villain != null:
		g.super_villain.cleared.append(loc.threat.id)
	if not g.score.is_empty():
		g.score.clears += 1
		if loc.threat.points == 10:
			g.score.jackpots += 1
	if g.villain != null and not g.villain.cleared_threats.is_empty():
		for data in g.db.villains[g.villain.id].threats:
			if data.id == loc.threat.id:
				g.villain.threat_deck.append(ThreatCard.from_dict(data, g.team_count()))
				if g.villain.cleared_threats == "shuffle_back":
					g._shuffle(g.villain.threat_deck)
				break
	g.log_msg("  [color=#81c784]Bedrohung \"%s\" beseitigt! Ortseffekt von %s ist frei.[/color]" % [loc.threat.name, loc.name])
	if g.gauntlet.needs("threat"):
		g._add_steps([g.gauntlet.assign_threat.bind(g, loc.index)])
	else:
		_mission_progress(g, "threat",loc.index,-1)
	g.villain.behaviour.on_threat_cleared(g, loc.threat)
	g.villain.behaviour.on_clear(g)


static func damage_villain(g: GameController, amount: int) -> void:
	if amount <= 0 or g.villain.behaviour.blocks_damage(g) or not VillainPlan.can_take_damage(true, g.villain, g.locations, g.crisis_tokens):
		return
	HeroEffects.note_hit(g, "villain")
	var tile: LocationState = g.locations[g.villain.location]
	if tile.has_passive("decoys") and not g.turn.get("precision_shot", false):
		amount -= 1
		g.log_msg("  %s verhindert 1 Schaden." % tile.threat.name)
		if amount <= 0:
			return
	if tile.has_passive("wings") and not g.turn.get("precision_shot", false):
		amount = 1
	if tile.armor > 0 and not g.villain.resolving and not g.turn.is_empty() and not g.turn.get("tile_armor_used", false):
		g.turn["tile_armor_used"] = true
		amount -= tile.armor
		g.log_msg("  %s verhindert 1 Schaden." % tile.name)
		if amount <= 0:
			return
	if g.villain.behaviour.redirect_villain_damage(g, amount):
		return
	amount = g.villain.behaviour.limit_villain_damage(g, amount)
	if amount <= 0:
		return
	if not g.turn.get("precision_shot", false) and not g.turn.get("armor_used", false) and (g.has_threat_rule("super_tough") or g.locations[g.villain.location].has_passive("masterful_fighter") or g.villain.behaviour.ignores_first_damage(g)):
		g.turn["armor_used"] = true
		amount -= 1
		g.log_msg("  %s ignoriert den ersten Treffer." % g.villain.name)
		if amount <= 0:
			return
	if g.has_threat_rule("no_win"):
		amount = mini(amount, g.villain.health - 1)
		if amount <= 0:
			g.log_msg("  %s verhindert den letzten Treffer." % Passives.card_name(g, "no_win"))
			return
	g.cue({"kind":"damage","actor":g.villain,"amount":amount})
	g.villain.health = maxi(0, g.villain.health - amount)
	if g.villain.plot_health:
		g.villain.plot_value = g.villain.health
	g.log_msg("  %s erleidet %d Schaden (%d/%d)." % [g.villain.name, amount, g.villain.health, g.villain.max_health])
	g.villain.behaviour.on_villain_damaged(g, amount)
	if g.villain.health <= 0:
		# A pair falls only together (VillainBehaviour.defeat_wins).
		if g.villain.behaviour.defeat_wins(g):
			g._win("%s wurde besiegt!" % g.villain.name)
	elif tile.has_passive("wings"):
		g._add_steps([g._arrive.bind((tile.index + g.locations.size()/2) % g.locations.size(), 0, 1, tile.threat.name)])
	elif g.locations[g.villain.location].has_passive("trickster"):
		g.queue_effects([{"op":"damage_heroes", "where":"here"}], {"location":g.villain.location})


static func _mission_progress(g: GameController, counter: String, location: int, slot: int, piece := "") -> bool:
	if g.has_threat_rule("block_" + counter):
		g.log_msg("  %ss Gefahr verhindert den Missionsfortschritt." % g.villain.name)
		return false
	for m in g.missions:
		if m["counter"] == counter and not m["complete"]:
			if m.progress + 1 >= m.slots and g.has_threat_rule("no_last_mission_token"):
				g.log_msg("  %s · Der letzte Marker dieser Mission wird abgelegt." % Passives.card_name(g, "no_last_mission_token"))
				return false
			if piece == Sym.DOOMBOT:
				if not m.has("bots"):
					m.bots = []
				m.bots.append(m.progress)
			m["progress"] += 1
			var transfer := {"kind":"transfer","token":counter,"location":location,"slot":slot,"progress":m.progress,"total":m.slots}
			if piece == Sym.DOOMBOT:
				transfer.piece = piece
			g.cue(transfer)
			if m["progress"] >= m["slots"]:
				complete_mission(g, m)
			return true
	return false


## Marks a mission as fulfilled and grants the reward of its position.
static func complete_mission(g: GameController, m: Dictionary) -> void:
	m["complete"] = true
	g.missions_completed += 1
	g.log_msg("[color=#81c784][b]Mission erfuellt: %s![/b][/color]" % m["name"])
	if g.challenges.plan_b and g.missions_completed == 3:
		g._win("Plan B · Alle drei Missionen sind erfüllt!")
		return
	if g.villain.missions_win and g.missions_completed == 3:
		g._win("Alle drei Missionen sind erfüllt!")
		return
	g.villain.behaviour.on_mission(g)
	if g.missions_completed == 3 and g.gauntlet.enabled and not g.gauntlet.finale:
		g.gauntlet.unlock(g, g.gauntlet.bonus)
	var override := g.villain.behaviour.reward_override(g, g.missions_completed)
	if not override.is_empty():
		g.log_msg("  " + override)
		return
	var rewards: Array = g.scenario.get("mission_rewards", [])
	var idx := g.missions_completed - 1
	if idx == 1 and g.villain != null and g.villain.invulnerable:
		g.log_msg("  Zweite Mission · %s verliert den obersten Masterplan." % g.villain.name)
		for plan in g.villain.deck.cards:
			if not g.gauntlet.marker(plan):
				g.villain.deck.cards.erase(plan)
				break
		if not g._has_normal_plans():
			g._win("%ss Masterpläne sind erschöpft." % g.villain.name)
	elif idx < rewards.size():
		g.log_msg("  " + str(rewards[idx].get("text", "")))
		g.queue_effects(rewards[idx].get("effects", []), {})


## The reward of the `number`-th completed mission in plain words, as _mission_progress
## applies it (an invulnerable villain loses a master plan instead of the second
## reward; the Gauntlet adds a Power-up with the third). Read-only, for the view.
static func reward_text(g: GameController, number: int) -> String:
	if g.challenges.plan_b and number == 3:
		return "Plan B erfüllt. Sofortiger Sieg!"
	if g.villain.missions_win and number == 3:
		return "Alle Missionen erfüllt. Sofortiger Sieg!"
	var override := g.villain.behaviour.reward_override(g, number)
	if not override.is_empty():
		return override
	var index := number - 1
	var text := ""
	if index == 1 and g.villain != null and g.villain.invulnerable:
		text = "%s verliert den obersten Masterplan." % g.villain.name
	else:
		var rewards: Array = g.scenario.get("mission_rewards", [])
		if index >= 0 and index < rewards.size():
			text = str(rewards[index].get("text", ""))
			# The scenario texts start with "Erste Mission erfüllt: ".
			if text.contains(": "):
				text = text.get_slice(": ", 1)
	if number == 3 and g.gauntlet.enabled and not g.gauntlet.finale:
		text += (" " if not text.is_empty() else "") + "Ein Power-up fürs Finale wird frei."
	return text


## Takes the last token off an unfinished mission; false when there is none.
static func lose_progress(g: GameController, counter: String) -> bool:
	for m: Dictionary in g.missions:
		if m.counter == counter and not m.complete and m.progress > 0:
			m.progress -= 1
			if m.has("bots"):
				m.bots.erase(m.progress)
			g.log_msg("  Mission „%s“ verliert 1 Marker (%d/%d)." % [m.name, m.progress, m.slots])
			return true
	return false
