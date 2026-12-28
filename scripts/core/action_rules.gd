extends RefCounted
## Pure movement and person-action costs; the controller owns the turn state.

static func move_targets(locations: Array, origin: int, budget: int, blocked := -1) -> Dictionary:
	var targets := {}
	for direction in [-1, 1]:
		var index := origin
		var cost := 0
		for step in locations.size() - 1:
			cost += 2 if locations[index].has_passive("entangling_trap") else 1
			if cost > budget:
				break
			index = posmod(index + direction, locations.size())
			if index == blocked:
				break
			targets[index] = mini(cost, int(targets.get(index, cost)))
	return targets


static func person_cost(loc: LocationState, token: String) -> int:
	if token == Sym.THUG and loc.has_passive("chitauri"):
		return 3
	return 2 if loc.has_passive("elite_thugs" if token == Sym.THUG else "explosive_trap") else 1


## Genius Intellect (turn.tokens_as_wild): the tokens of every kind count as wild ones, and only so.
static func remaining(turn: Dictionary, tokens: Dictionary, sym: String) -> int:
	if turn.get("tokens_as_wild", false):
		if sym == Sym.WILD:
			return int(turn.pool.get(sym, 0)) + tokens.values().reduce(func(sum: int, n: Variant) -> int: return sum + int(n), 0) * (2 if turn.get("double_tokens", false) else 1)
		return int(turn.pool.get(sym, 0))
	return int(turn.pool.get(sym, 0)) + int(tokens.get(sym, 0)) * (2 if turn.get("double_tokens", false) else 1)


static func previous_hero_entry(storyline: Array, before_index: int) -> Dictionary:
	for i in range(before_index - 1, -1, -1):
		if storyline[i]["type"] == "hero":
			return storyline[i]
	return {}


static func heroes_at(heroes: Array, loc_index: int) -> Array:
	var r: Array = []
	for h in heroes:
		if h.location == loc_index and not h.away:
			r.append(h)
	return r


## Consume symbols in exactly the existing card/joker/marker order.
static func pay(turn: Dictionary, tokens: Dictionary, sym: String, prefer_wild := false, exact_first := false) -> String:
	# Über das Joker-Menü kann ein Spieler ein konkretes Symbol aufheben.
	if prefer_wild and remaining(turn, tokens, Sym.WILD) > 0:
		sym = Sym.WILD
	# A matching marker can be paid into a Power-up while keeping the
	# printed joker. Explicit joker clicks still take priority.
	var order := [turn.pool, tokens]
	if exact_first and int(turn.pool.get(sym, 0)) == 0 and int(tokens.get(sym, 0)) > 0:
		order.reverse()
	var keys := [sym] if Sym.WILD in turn.get("barred", []) else [sym, Sym.WILD]
	for source in order:
		if source == tokens and turn.get("tokens_as_wild", false) and Sym.WILD in keys:
			keys = ([sym, Sym.WILD] + Sym.ALL)
		for key: String in keys:
			if int(source.get(key, 0)) <= 0:
				continue
			source[key] -= 1
			turn.spent[key] = int(turn.spent.get(key, 0)) + 1
			if is_same(source, turn.pool):
				if turn.has("marksman_sources"):
					turn.marksman_sources[key] = maxi(0, int(turn.marksman_sources.get(key, 0)) - 1)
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
