extends RefCounted
## Specials of the Spider-Geddon heroes, each played in the fixture of hero_specials_test.


static func check(t: SceneTree, g: GameController, h: HeroState, other: HeroState, card: HeroCard, p: Dictionary) -> bool:
	var home: LocationState = g.locations[0]
	match p.op:
		"free_move":
			return card.starting_hand and t._play(g, card) and g.remaining(Sym.MOVE) == 1
		"spider_sense":
			if not card.starting_hand or not t._play(g, card):
				return false
			t._prefer = [g.locations[1].name]
			g.villain.resolving = true
			g._add_steps([g._arrive.bind(0, 1, 1, "")])
			t._settle(g)
			var hand := h.hand.size()
			g.damage_hero(h, 1)
			t._settle(g)
			var blocked: bool = p.get("shield", false)
			g._add_steps([g._arrive.bind(1, 1, 1, "")])
			t._settle(g)
			return h.location == 1 and h.hand.size() == hand - int(not blocked)
		"great_deeds":
			t._fill(g, 0, 2, 2)
			t._prefer = ["handlanger", "zivilist"]
			if not t._play(g, card) or h.total_tokens() != 0:
				return false
			t._do(g, "end_turn")
			return h.tokens[p.token] == 2 and home.tokens.size() == 2
		"local_attack":
			g.villain.location = 0
			return t._play(g, card) and g.villain.health == 6 and h.random_next
		"villain_turn_armor":
			if not card.starting_hand or not t._play(g, card):
				return false
			var hand := h.hand.size()
			other.location = 2
			g.heroes[2].location = 2
			g.villain.resolving = true
			g.effect_threat = ThreatCard.from_dict({"id":"x"})
			t._prefer = ["ja"]
			for n in 2:
				g.damage_hero(h, 1)
				t._settle(g)
			if h.hand.size() != hand - 1:
				return false
			for handler: Callable in g.effects.hooks("villain_turn_end"):
				handler.call(g)
			g.effect_threat = null
			g.damage_hero(h, 1)
			t._settle(g)
			return h.hand.size() == hand - (2 if p.get("threats_only", false) else 1)
		"attach_target":
			g.villain.location = 1
			return t._play(g, card) and g.target_tokens == {g.villain:1}
		"strike_target":
			g.villain.location = 5
			g.target_tokens[g.villain] = 2
			return t._play(g, card) and g.villain.health == 6 and g.target_tokens[g.villain] == 1
		"safety_net":
			t._fill(g, 0, 0, 2)
			return t._play(g, card) and t._civs(g, 0) == 1 and g.rescued_total == 1
		"wild_shield":
			if not card.starting_hand or not t._play(g, card) or h.tokens[Sym.WILD] != 1:
				return false
			var hand := h.hand.size()
			t._prefer = ["1 joker"]
			g.damage_hero(h, 2)
			t._settle(g)
			return h.tokens[Sym.WILD] == 0 and h.hand.size() == hand - 1
		"cryokinesis":
			g.villain.location = 0
			return t._play(g, card) and g.villain in g.stunned
		"angry_heart":
			t._fill(g, 0, 4, 3)
			return t._play(g, card) and t._thugs(g, 0) == 1 and t._civs(g, 0) == 3
		"anarchy":
			for i in 4:
				t._fill(g, i, 1, 1)
			return t._play(g, card) and range(4).filter(func(i: int) -> bool: return g.locations[i].tokens.is_empty()).size() == 3 and g.rescued_total == 0
		"search_and_destroy":
			g.villain.location = 3
			return t._play(g, card) and h.location == 3 and g.villain.health == 7
		"choose_tokens":
			t._prefer = [Sym.label(Sym.ATTACK)]
			return t._play(g, card) and h.tokens[Sym.ATTACK] == 2
		"spider_bots":
			t._story(g, other, [Sym.ATTACK, Sym.ATTACK])
			t._fill(g, 2, 2)
			g.locations[2].spider_bots = 1
			return card.starting_hand and t._play(g, card) and t._do(g, "place_spider_bot") and home.spider_bots == 1 \
				and not t._do(g, "place_spider_bot") and t._do(g, "remote_action", {"symbol":Sym.ATTACK}) and t._thugs(g, 2) == 1 \
				and not t._do(g, "remote_action", {"symbol":Sym.ATTACK})
		"spider_bot_decoys":
			if not card.starting_hand or not t._play(g, card) or not t._do(g, "place_spider_bot"):
				return false
			var hand := h.hand.size()
			g.villain.resolving = true
			t._prefer = ["ablegen"]
			g.damage_hero(h, 2)
			t._settle(g)
			return home.spider_bots == 0 and h.hand.size() == hand - 1
		"tokens_as_wild":
			h.tokens[Sym.MOVE] = 2
			t._fill(g, 0, 3)
			if not t._play(g, card) or g.remaining(Sym.WILD) != 3 or g.remaining(Sym.MOVE) != 0:
				return false
			return t._do(g, "attack_thug") and t._do(g, "attack_thug") and t._do(g, "attack_thug") and h.total_tokens() == 0
		"final_understanding":
			if not card.bottom_of_deck or not t._play(g, card):
				return false
			t._prefer = ["ja, ein anderer", "Spider-Man Noir", g.locations[4].name]
			t._do(g, "end_turn")
			if not h.eliminated or g.active_hero() == h:
				return false
			g.current_hero = h.index
			g._add_steps([g._start_hero_turn])
			t._settle(g)
			var next: HeroState = g.heroes[h.index]
			return next.id == "spider_man_noir" and next.location == 4 and next.hand.size() == 4 and not next.ko
		"serum":
			t._fill(g, 0, 3, 3)
			t._prefer = ["2 handlanger"]
			return t._play(g, card) and t._thugs(g, 0) == 1 and t._civs(g, 0) == 3 and g.defeated_total == 2
		"body_cleansing":
			g.crisis_tokens[other] = 3
			var hand := h.hand.size()
			return t._play(g, card) and h.hand.size() == hand + 1 and not g.crisis_tokens.has(other)
	return false
