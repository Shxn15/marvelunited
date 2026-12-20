extends RefCounted


static func check(t: SceneTree, g: GameController, h: HeroState, other: HeroState, card: HeroCard, op: String) -> bool:
	var delay := g.villain_delay
	var plans := g.villain.deck.size()
	match op:
		"plan_z":
			var m: Dictionary = g.missions.front()
			return t._play(g, card) and m.progress == (1 if m.counter == "threat" else 2) and g.villain_delay == delay - 1
		"run_away":
			t._play(g, card)
			g._arrive(h.location, 3, 1, "Test")
			t._settle(g)
			return h.location == 1
		"accidentally_heroic":
			g.locations[0].threat = ThreatCard.from_dict({"id":"fixture","requirements":{Sym.HEROIC:3}})
			t._play(g, card)
			return h.ko and h.hand.is_empty() and not g.locations[0].has_active_threat()
		"join_aim":
			other.tokens[Sym.ATTACK] = 2
			return t._play(g, card) and other.tokens[Sym.ATTACK] == 1 and h.tokens[Sym.WILD] == 1
		"pool_pet":
			return t._play(g, card) and h.has_guard("pool_pet")
		"messing_up":
			return t._play(g, card) and g.turn.pool[Sym.WILD] >= 2 and g.villain.deck.size() == plans - 1
		"clumsy_throw":
			return t._play(g, card) and other.tokens[Sym.ATTACK] == 2 and g.villain_delay == delay - 1
		"fourth_wall":
			g.chaos.pile = [19, 0]
			return t._play(g, card) and g.chaos.draws == 2 and g.chaos.last.id == "nothing"
		"plan_resistance":
			return t._play(g, card) and h in g.next_resistance
		"fight_pain":
			var before := h.hand.size()
			t._play(g, card)
			g.damage_hero(h, 1)
			t._settle(g)
			return h.hand.size() == before and not h.has_guard("fight_pain") and h.tokens[Sym.ATTACK] == 1
		"unpredictable":
			return not card.mandatory and t._play(g, card) and h.random_next and h.tokens[Sym.WILD] == 1
		"rescuing_charles":
			t._fill(g, 3, 3, 2)
			return t._play(g, card) and h.location == 3 and t._civs(g, 3) == 1 and t._thugs(g, 3) == 0
		"rescue_civilians":
			t._fill(g, 0, 0, 2)
			return t._play(g, card) and t._civs(g, 0) == 1
	return false
