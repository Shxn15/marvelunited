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
		"denying":
			# The next plan is face down, the one after it leaves the game, the card flips.
			if not t._play(g, card) or not g.skip_next_plan:
				return "nächster Masterplan nicht gesperrt"
			var plans := g.villain.deck.size()
			g._add_steps([g._play_plan])
			g.process()
			t._settle(g)
			var own: Array = g.storyline.filter(func(e: Dictionary) -> bool: return e.card == card)
			if g.villain.deck.size() != plans - 2 or not own[0].get("facedown", false) or not g.storyline.back().get("facedown", false):
				return "Masterpläne %d statt %d, Karte verdeckt: %s" % [g.villain.deck.size(), plans - 2, own[0].get("facedown", false)]
		"embracing_destiny":
			# Two hand cards for the first copy in the storyline, one with another copy.
			for copies in [1, 2]:
				var loc: LocationState = g.locations[h.location]
				loc.threat = ThreatCard.from_dict({"id": "x", "name": "X", "requirements": {"attack": 3}})
				while h.hand.size() < 4:
					h.hand.append(h.deck.draw())
				if copies == 1 and not t._play(g, card):
					return "nicht gespielt"
				if copies == 2:
					t._story(g, h, [Sym.MOVE])
					g.storyline.back().card = card
					g.turn.special_used = false
					if not t._do(g, "special"):
						return "zweite Karte ohne Effekt"
				var expected := 4 - (2 if copies == 1 else 1)
				if loc.has_active_threat() or h.hand.size() != expected:
					return "Karte %d: Bedrohung aktiv %s, Hand %d statt %d" % [copies, loc.has_active_threat(), h.hand.size(), expected]
		_:
			return "keine Prüfung für " + str(p.op)
	return ""
