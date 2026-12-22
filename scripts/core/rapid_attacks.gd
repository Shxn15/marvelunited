class_name RapidAttacks
extends RefCounted
## Attacks clicked while an attack animation still runs: reserved targets that
## resolve one after another once the presentation resumes. Not needed when the rules do
## not wait for the animation at all (ActionFlow).


static func _clear_rapid_attacks(g: GameController) -> void:
	g.rapid_attack_slots.clear()
	g._rapid_attack_hero = -1
	g._rapid_attack_location = -1
	g._rapid_attack_window = false
	g._rapid_removed_slot = -1


static func can_queue_rapid_attack(g: GameController, slot: int) -> bool:
	if g.flowing or not g.waiting or not g._rapid_attack_window or g.game_over or not g.pending.is_empty() or not g._queue.is_empty() or not g.turn.get("hunter_target", {}).is_empty():
		return false
	if g.phase != GameController.Phase.HERO_ACTIONS or g.active_hero() == null:
		return false
	var h := g.active_hero()
	if h.index != g._rapid_attack_hero or h.location != g._rapid_attack_location:
		return false
	var loc: LocationState = g.locations[h.location]
	if slot < 0 or slot >= loc.tokens.size() or loc.tokens[slot] != Sym.THUG or slot in g.rapid_attack_slots:
		return false
	var cost := g._person_cost(loc, Sym.THUG)
	return g.remaining(Sym.ATTACK) + g.remaining(Sym.WILD) >= cost * (g.rapid_attack_slots.size() + 1)


static func queue_rapid_attack_from_previous_slot(g: GameController, slot: int) -> bool:
	# The previous marker row may have compacted since the player aimed.
	if g._rapid_removed_slot < 0 or slot <= g._rapid_removed_slot:
		return false
	return queue_rapid_attack(g, slot - 1)


static func queue_rapid_attack(g: GameController, slot: int) -> bool:
	if not can_queue_rapid_attack(g, slot):
		return false
	g.rapid_attack_slots.append(slot)
	return true


## Keep the rules serialized; only inputs are buffered during the animation.
## Re-index the remaining targets when the compact token array loses a slot.
static func _drain_rapid_attacks(g: GameController) -> void:
	if g.waiting or not g.pending.is_empty() or not g._queue.is_empty() or g.game_over:
		_clear_rapid_attacks(g)
		return
	while not g.rapid_attack_slots.is_empty():
		if g.phase != GameController.Phase.HERO_ACTIONS or g.active_hero() == null or g.active_hero().index != g._rapid_attack_hero or g.active_hero().location != g._rapid_attack_location:
			break
		var slot: int = g.rapid_attack_slots.pop_front()
		var loc: LocationState = g.locations[g._rapid_attack_location]
		if slot < 0 or slot >= loc.tokens.size() or loc.tokens[slot] != Sym.THUG or not g._can_remove(loc, Sym.THUG, Sym.ATTACK):
			break
		for i in g.rapid_attack_slots.size():
			if g.rapid_attack_slots[i] > slot:
				g.rapid_attack_slots[i] -= 1
		g.perform({"kind":"attack_thug", "slot":slot})
		if g.waiting:
			return
		if g.is_busy():
			break
	_clear_rapid_attacks(g)
