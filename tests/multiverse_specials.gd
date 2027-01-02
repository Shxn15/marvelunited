extends RefCounted
## Specials of the Multiverse heroes, each played in the fixture of hero_specials_test. The
## equipment is not in play there; multiverse_test.gd covers it.


static func check(t: SceneTree, g: GameController, h: HeroState, other: HeroState, card: HeroCard, p: Dictionary) -> bool:
	var home: LocationState = g.locations[0]
	match p.op:
		"gifted_strategist":
			var top: Array = g.villain.deck.cards.slice(0, 3)
			t._prefer = ["unter das deck: " + top[0].name]
			if not t._play(g, card) or g.villain.deck.cards[0] != top[1] or g.villain.deck.cards.back() != top[0]:
				return false
			return g.villain.deck.cards[1] == top[2]
		"give_wild_and_draw":
			other.hand.resize(1)
			var hand := other.hand.size()
			t._prefer = [other.name]
			return t._play(g, card) and other.tokens[Sym.WILD] == 1 and other.hand.size() == (int(p.up_to) if p.has("up_to") else hand + 1)
		"shielding":
			t._prefer = ["joker"]
			return t._play(g, card) and g.remaining(Sym.HEROIC) == 0 and g.remaining(Sym.WILD) == 1
		"act_or_recharge":
			if p.act == "heroic":
				return t._play(g, card) and g.remaining(Sym.HEROIC) == 1
			t._fill(g, 1, 1)
			return t._play(g, card) and t._thugs(g, 1) == 0 and g.defeated_total == 1
		"give_other_token":
			t._prefer = [other.name, "angriff"]
			return t._play(g, card) and other.tokens[Sym.ATTACK] == 1
		"defeat_all_thugs":
			t._fill(g, 0, 3)
			return t._play(g, card) and home.tokens.is_empty() and g.defeated_total == 3
		"local_attack":
			g.villain.location = 0
			return t._play(g, card) and g.villain.health == 8 - int(p.amount)
		"villain_punishment":
			for i: int in [0, 1, 2, 5]:
				t._fill(g, i, 2)
			return t._play(g, card) and [t._thugs(g, 0), t._thugs(g, 1), t._thugs(g, 5), t._thugs(g, 2)] == [1, 1, 1, 2]
		"remote_possession":
			var there: LocationState = g.locations[3]
			there.threat = null
			there.end_of_turn_effects = [{"op":"gain_tokens", "tokens":{Sym.MOVE:1}}]
			there.end_of_turn_text = "1 Bewegungsmarker"
			t._prefer = [there.name]
			if not t._play(g, card):
				return false
			var played := g.hero_cards_since_villain
			return t._do(g, "remote_possession") and h.tokens[Sym.MOVE] == 1 and h.location == 0 and g.hero_cards_since_villain == played + 1
		"gain_tokens":
			t._prefer = [other.name]
			return t._play(g, card) and other.tokens[Sym.MOVE] == 1 and other.tokens[Sym.ATTACK] == 1
		"tech_genius":
			t._prefer = ["gelten"]
			return t._play(g, card) and g.remaining(Sym.WILD) >= 1
		"maximum_firepower":
			h.tokens[Sym.MOVE] = 1
			g.villain.location = 1
			t._prefer = [g.locations[1].name, g.villain.name]
			return t._play(g, card) and h.tokens[Sym.MOVE] == 0 and g.villain.health == 6
		"misleading":
			if not t._play(g, card) or g.misleader != h:
				return false
			t._prefer = [g.locations[4].name]
			g._add_steps([g._villain_move.bind(g.villain.deck.cards[0])])
			t._settle(g)
			return g.villain.location == 4 and g.misleader == null
		"shapeshifting":
			if not t._play(g, card):
				return false
			var mine := h.hand.size()
			var theirs := other.hand.size()
			t._prefer = [other.name]
			g.damage_hero(h, 1)
			t._settle(g)
			g.locations[2].threat = ThreatCard.from_dict({"id":"x", "name":"Wache", "henchman":true, "health":3})
			t._prefer = ["wache"]
			g.damage_hero(h, 2)
			t._settle(g)
			return h.hand.size() == mine and other.hand.size() == theirs - 1 and g.locations[2].threat.remaining_health() == 1
		"energy_redirection":
			if not t._play(g, card):
				return false
			var theirs := other.hand.size()
			g.damage_hero(other, 1)
			t._settle(g)
			h.guards.clear()
			g.damage_hero(other, 1)
			t._settle(g)
			return other.hand.size() == theirs - 1
		"wings":
			t._prefer = [g.locations[4].name, "ja", "mitnehmen"]
			return t._play(g, card) and h.location == 4 and other.location == 4
		"cryokinesis":
			g.villain.location = 0
			return t._play(g, card) and g.villain in g.stunned
		"accelerated_vision":
			return t._play(g, card) and g.revealed_top_plan() == g.villain.deck.cards[0]
		"free_move":
			return card.starting_hand and t._play(g, card) and g.remaining(Sym.MOVE) == 1
	return false
