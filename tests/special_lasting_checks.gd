extends RefCounted
## Checks for hero specials whose effect shows later in the turn or after it (turn
## abilities, lasting protections, next-plan effects). Part of hero_specials_test.gd,
## which passes itself as `t` for its table helpers.


## Turn abilities: the bonus follows the later action in the same turn.
static func turn_ability(t: SceneTree, g: GameController, h: HeroState, card: HeroCard, flag: String) -> bool:
	match flag:
		"radar_sense":
			t._prefer = ["heldentat"]
			if not t._play(g, card) or not t._do(g, "move"):
				return false
			return h.tokens[Sym.HEROIC] + h.tokens[Sym.ATTACK] == 1
		"rescue_move_reward":
			t._fill(g, 0, 0, 1)
			return t._play(g, card) and t._do(g, "rescue") and h.tokens[Sym.MOVE] == 1
		"thug_move_reward":
			t._fill(g, 0, 1)
			return t._play(g, card) and t._do(g, "attack_thug") and h.tokens[Sym.MOVE] == 1
		"speed_rescue":
			t._fill(g, 1, 0, 1)
			t._prefer = ["retten", "ja"]
			return t._play(g, card) and t._do(g, "move", {"to": 1}) and t._civs(g, 1) == 0
		"speed_fight":
			t._fill(g, 1, 1)
			t._prefer = ["besiegen", "ja"]
			return t._play(g, card) and t._do(g, "move", {"to": 1}) and t._thugs(g, 1) == 0
		"speed_passengers":
			t._prefer = [g.heroes[1].name, "mitnehmen", "ja"]
			return t._play(g, card) and t._do(g, "move", {"to": 1}) and g.heroes[1].location == 1
	return false


## Effects that last beyond the play: checked at the moment they matter.
static func lasting(t: SceneTree, g: GameController, h: HeroState, other: HeroState, card: HeroCard, op: String) -> bool:
	match op:
		"immortality", "toony_essence":
			h.hand = []
			if not t._play(g, card):
				return false
			h.hand = [h.deck.draw()]
			g.damage_hero(h, 1)
			t._settle(g)
			return h.hand.size() == 1
		"martial_artist":
			t._fill(g, 0, 2)
			t._prefer = ["handlanger"]
			if not t._play(g, card):
				return false
			var hand := h.hand.size()
			g.damage_hero(h, 1)
			t._settle(g)
			return h.hand.size() == hand and t._thugs(g, 0) == 1
		"moon_knight_suit":
			t._prefer = [g.locations[4].name]
			if not t._play(g, card):
				return false
			var hand := h.hand.size()
			g.damage_hero(h, 1)
			t._settle(g)
			return h.hand.size() == hand and h.location == 4
		"dora_milaje":
			t._prefer = ["übernimmt"]
			if not t._play(g, card):
				return false
			var mine := h.hand.size()
			var theirs := other.hand.size()
			g.damage_hero(other, 1)
			t._settle(g)
			return other.hand.size() == theirs and h.hand.size() == mine - 1
		"psionic_field":
			if not t._play(g, card):
				return false
			return g.next_psionic_field
		"empathic_manipulation":
			return t._play(g, card) and g.next_bam_cancel
		"avatar_of_life":
			var size := g.storyline.size()
			if not t._play(g, card):
				return false
			g._add_steps([g._villain_turn])
			t._settle(g)
			var plan: Dictionary = g.storyline.back()
			return plan.type == "villain" and plan.get("facedown", false)
		"cat_luck":
			t._prefer = ["unter", "andere", "ja"]
			if not t._play(g, card):
				return false
			var first: MasterPlanCard = g.villain.deck.cards[0]
			g._add_steps([g._villain_turn])
			t._settle(g)
			return g.villain.deck.cards.back() == first
		"spymaster":
			if not t._play(g, card):
				return false
			g.villain.location = 0
			var spawn := MasterPlanCard.from_dict({"id": "fixture_spawn", "name": "Fixture", "move": 0, "spawn": {"center": [Sym.THUG, Sym.CIVILIAN]}})
			g.villain.deck.cards.push_front(spawn)
			g._add_steps([g._villain_turn])
			t._settle(g)
			return g.locations[0].tokens.is_empty()
		"orb_agamotto":
			return t._play(g, card) and g.revealed_top_plan() != null
		"toony_web":
			g.villain.location = 0
			if not t._play(g, card):
				return false
			g.perform({"kind": "end_turn", "use_location": false})
			t._settle(g)
			return g.skip_villain_move
		"quantum_leap":
			var old: HeroCard = t._story(g, h, [Sym.ATTACK, Sym.ATTACK])
			t._prefer = [old.name]
			if not t._play(g, card):
				return false
			return g.turn.card == old and h.hand.has(card) == false and g.remaining(Sym.ATTACK) == 2
		"morphogenetics", "chaos_magic":
			var target := h if op == "morphogenetics" else other
			var old: HeroCard = t._story(g, target, [Sym.WILD, Sym.WILD])
			t._prefer = [target.name, old.name, "tauschen", "ja", " · "]
			if not t._play(g, card):
				return false
			return target.hand.has(old)
	return false
