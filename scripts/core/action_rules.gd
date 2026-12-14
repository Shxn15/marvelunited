extends RefCounted
## Pure movement and person-action costs; the controller owns the turn state.

static func move_targets(locations: Array, origin: int, budget: int) -> Dictionary:
	var targets := {}
	for direction in [-1, 1]:
		var index := origin
		var cost := 0
		for step in locations.size() - 1:
			cost += 2 if locations[index].has_passive("entangling_trap") else 1
			if cost > budget:
				break
			index = posmod(index + direction, locations.size())
			targets[index] = mini(cost, int(targets.get(index, cost)))
	return targets


static func person_cost(loc: LocationState, token: String) -> int:
	return 2 if loc.has_passive("elite_thugs" if token == Sym.THUG else "explosive_trap") else 1


static func remaining(turn: Dictionary, tokens: Dictionary, sym: String) -> int:
	return int(turn.pool.get(sym, 0)) + int(tokens.get(sym, 0)) * (2 if turn.get("double_tokens", false) else 1)


static func previous_hero_entry(storyline: Array, before_index: int) -> Dictionary:
	for i in range(before_index - 1, -1, -1):
		if storyline[i]["type"] == "hero":
			return storyline[i]
	return {}


static func heroes_at(heroes: Array, loc_index: int) -> Array:
	var r: Array = []
	for h in heroes:
		if h.location == loc_index:
			r.append(h)
	return r
