extends RefCounted
## Checks for the X-Force specials against their printed text. Part of
## hero_specials_test.gd (through first_class_specials.gd), which passes itself as `t`.


static func check(t: SceneTree, g: GameController, h: HeroState, other: HeroState, card: HeroCard, p: Dictionary) -> String:
	match str(p.op):
		"psychic_mastery":
			var hands := g.heroes.map(func(x: HeroState) -> int: return x.hand.size())
			var decks := g.heroes.map(func(x: HeroState) -> int: return x.deck.size())
			if not t._play(g, card):
				return "nicht gespielt"
			for x: HeroState in g.heroes:
				var before: int = hands[x.index]
				if x.hand.size() != before or x.deck.size() != decks[x.index]:
					return "%s Hand %d statt %d" % [x.name, x.hand.size(), before]
		"technoactive_manipulation":
			var hand := h.hand.size()
			t._prefer = ["·"]
			if not t._play(g, card) or g.remaining(Sym.WILD) != card.symbols.count(Sym.WILD) + 2 or h.hand.size() != hand - 1:
				return "Joker %d, Hand %d/%d" % [g.remaining(Sym.WILD), h.hand.size(), hand - 1]
		"energy_field_propulsion":
			if not t._play(g, card):
				return "nicht gespielt"
			g.turn.pool[Sym.MOVE] = 2
			if not t._do(g, "move", {"to": 1}) or not t._do(g, "move", {"to": 2}) or h.tokens[Sym.ATTACK] != 2:
				return "%d Angriffsmarker nach zwei Bewegungen" % h.tokens[Sym.ATTACK]
		"probability_manipulation":
			if not t._play(g, card):
				return "nicht gespielt"
			g.perform({"kind": "end_turn", "use_location": false})
			t._settle(g)
			if not g.skip_villain_move or g.effect_titles.get("skip_villain_move") != "Probability Manipulation":
				return "nächste Schurkenbewegung nicht gesperrt"
			# A newer card of the same hero lifts it again after that hero's turn.
			g.current_hero = h.index
			g.turn = {}
			g.phase = GameController.Phase.HERO_PLAY
			t._story(g, h, [Sym.MOVE])
			for hook: Callable in g.effects.hooks("turn_end"):
				hook.call(g, h, true)
			if g.skip_villain_move:
				return "Sperre bleibt trotz neuerer Karte"
		"vibratory_shockwaves":
			t._fill(g, 0, 1)
			t._fill(g, 1, 1)
			t._fill(g, 5, 1)
			var hand := h.hand.size()
			t._prefer = ["·", "handlanger"]
			if not t._play(g, card) or t._thugs(g, 0) + t._thugs(g, 1) + t._thugs(g, 5) != 0 or h.hand.size() != hand - 1:
				return "Handlanger %d, Hand %d" % [t._thugs(g, 0) + t._thugs(g, 1) + t._thugs(g, 5), h.hand.size()]
		_:
			return "keine Prüfung für " + str(p.op)
	return ""
