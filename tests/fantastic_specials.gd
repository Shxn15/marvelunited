extends RefCounted
## Each special is played in the same fixture as the original hero decks.


static func check(t: SceneTree, g: GameController, h: HeroState, other: HeroState, card: HeroCard, p: Dictionary) -> bool:
	match p.op:
		"teamwork":
			g.team_cards.fantastic_four.append(Sym.HEROIC)
			return t._play(g, card) and g.team_cards.fantastic_four == [Sym.HEROIC, p.token] \
				and g.remaining(Sym.HEROIC) == card.symbols.count(Sym.HEROIC) + 1
		"extended_reach":
			var index := 1 if int(p.range) == 1 else 2
			t._fill(g, index, 2)
			t._story(g, other, [Sym.ATTACK, Sym.ATTACK])
			return t._play(g, card) and t._do(g, "remote_action", {"symbol":Sym.ATTACK}) \
				and t._thugs(g, index) == 1 and not t._do(g, "remote_action", {"symbol":Sym.ATTACK})
		"rock_like_skin", "pain_is_for_lesser_men":
			if not t._play(g, card):
				return false
			var before := h.hand.size()
			g.villain.resolving = true
			g.damage_hero(h, 1)
			t._settle(g)
			g.damage_hero(h, 1)
			t._settle(g)
			if p.op == "rock_like_skin":
				return h.hand.size() == before - 1
			return h.hand.size() == before - 2 and h.total_tokens() == 2
		"invisibility":
			if not t._play(g, card):
				return false
			for handler: Callable in g.effects.hooks("plan_revealed"):
				handler.call(g)
			t._settle(g)
			return h.invulnerable and g.challenges.concealed.has(h)
		"clobbering_time":
			t._fill(g, 0, 3)
			return t._play(g, card) and t._thugs(g, 0) == 1
		"pyrogenesis":
			t._story(g, other, [Sym.HEROIC])
			return t._play(g, card) and t._do(g, "ignite") and g.remaining(Sym.ATTACK) == 1 + card.symbols.count(Sym.ATTACK)
		"nova_flame":
			t._fill(g, 0, 2, 2)
			var before := other.hand.size()
			return t._play(g, card) and t._thugs(g, 0) == 0 and t._civs(g, 0) == 0 and other.hand.size() == before - 2
		"near_immortality":
			if not t._play(g, card):
				return false
			var before := h.hand.size()
			g.turn = {}
			g._draw_for_turn()
			t._settle(g)
			return h.hand.size() == before + 2
		"dimensional_travel":
			g.villain_start = g.locations[3]
			var old: String = g.locations[0].id
			t._fill(g, 0, 1)
			return t._play(g, card) and g.locations[0].id != old and t._thugs(g, 0) == 1
		"mine_is_the_power":
			for s: String in Sym.ACTIONS:
				t._story(g, other, [s])
			if not t._play(g, card):
				return false
			for s: String in Sym.ACTIONS:
				if g.remaining(s) != 1 + card.symbols.count(s):
					return false
			for handler: Callable in g.effects.hooks("turn_end"):
				handler.call(g, h, true)
			return g.storyline.slice(0, 3).all(func(e: Dictionary) -> bool: return e.get("facedown", false))
	return false
