extends RefCounted
## Checks for the X-Men First Class specials against their printed text. Part of
## hero_specials_test.gd (through x_men_specials.gd), which passes itself as `t`.


static func check(t: SceneTree, g: GameController, h: HeroState, other: HeroState, card: HeroCard, p: Dictionary) -> String:
	match str(p.op):
		"attack_from_above":
			t._fill(g, 2, 3)
			t._prefer = [g.locations[2].name]
			if not t._play(g, card) or h.location != 2 or t._thugs(g, 2) != 1:
				return "Ort %d, Handlanger %d" % [h.location, t._thugs(g, 2)]
		"gain_token_choice":
			t._prefer = ["heldentat"]
			if not t._play(g, card) or h.tokens[Sym.HEROIC] != 1 or h.total_tokens() != 1:
				return "Marker %s" % str(h.tokens)
		"optic_blasts_all":
			t._fill(g, 0, 2, 2)
			g.villain.location = 0
			var health := g.villain.health
			var hand := other.hand.size()
			if not t._play(g, card) or t._thugs(g, 0) != 0 or t._civs(g, 0) != 0:
				return "Handlanger %d, Zivilisten %d" % [t._thugs(g, 0), t._civs(g, 0)]
			if g.villain.health != health - 1 or other.hand.size() != hand - 1 or h.hand.size() < 1:
				return "Schurke %d/%d, anderer Held %d/%d Karten" % [g.villain.health, health - 1, other.hand.size(), hand - 1]
		"ice_slide":
			if not t._play(g, card):
				return "nicht gespielt"
			g.turn.pool[Sym.MOVE] = 0
			g.turn.pool[Sym.WILD] = 0
			t._prefer = [g.locations[1].name]
			if not t._do(g, "ice_slide_exit") or h.location != 1:
				return "Ort ohne Bewegung nicht verlassen (Ort %d)" % h.location
			g.current_hero = other.index
			g.turn = {}
			g._start_hero_turn()
			t._settle(g)
			if g.phase == GameController.Phase.HERO_PLAY:
				t._play(g, other.hand[0])
			g.turn.pool[Sym.MOVE] = 0
			g.turn.pool[Sym.WILD] = 0
			if other.location == 0 and not t._do(g, "ice_slide_exit"):
				return "anderer Held rutscht nicht"
			g.current_hero = h.index
			g.turn = {}
			g._start_hero_turn()
			t._settle(g)
			if h.has_guard("ice_slide"):
				return "Eis-Marker bleibt nach Beginn des nächsten Zuges"
		"freeze_villain":
			g.villain.location = 0
			if not t._play(g, card) or not g.skip_villain_move:
				return "Schurke nicht vereist"
		"telekinesis":
			t._fill(g, 1, 1)
			t._prefer = ["angriff", g.locations[1].name]
			if not t._play(g, card) or t._thugs(g, 1) != 0:
				return "Angriff am Nachbarort fehlt (%d Handlanger)" % t._thugs(g, 1)
		_:
			return preload("res://tests/x_force_specials.gd").check(t, g, h, other, card, p)
	return ""
