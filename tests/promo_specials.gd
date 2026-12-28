extends RefCounted
## Specials of the X-Men Promos heroes, each played in the fixture of hero_specials_test.


static func check(t: SceneTree, g: GameController, h: HeroState, other: HeroState, card: HeroCard, p: Dictionary) -> bool:
	match p.op:
		"warp_portals":
			var third: HeroState = g.heroes[2]
			other.location = 2
			third.location = 5
			t._prefer = [g.locations[4].name, other.name, "fertig"]
			return t._play(g, card) and h.location == 4 and other.location == 4 and third.location == 5
		"time_bomb":
			t._prefer = [g.locations[1].name]
			t._fill(g, 1, 2, 2)
			other.location = 1
			g.villain.location = 1
			var hands := [h.hand.size(), other.hand.size()]
			if not t._play(g, card) or g.locations[1].bombs != 1 or t._thugs(g, 1) != 2:
				return false
			g._add_steps(g.effects.hooks("villain_turn_start")[0].call(g))
			g.process()
			t._settle(g)
			return g.locations[1].bombs == 0 and t._thugs(g, 1) == 0 and t._civs(g, 1) == 0 and g.rescued_total == 0 \
				and g.villain.health == 7 and other.hand.size() == hands[1] - 1 and h.hand.size() == hands[0]
		"channel_energy":
			var drawn := h.hand.size() + 1
			t._prefer = ["karte ziehen"]
			if not t._play(g, card) or h.hand.size() != drawn or h.total_tokens() != 0:
				return false
			g.turn.special_used = false
			t._prefer = [Sym.label(Sym.HEROIC)]
			g.perform({"kind":"special"})
			t._settle(g)
			return h.hand.size() == drawn and h.tokens[Sym.HEROIC] == 2 and h.total_tokens() == 2
		"darkforce_channelling":
			var foe := ThreatCard.from_dict({"id":"foe", "name":"Foe", "henchman":true, "health":5, "trigger":"bam"})
			g.locations[0].threat = foe
			return t._play(g, card) and h.away and h.away_with == foe and g.locations[0].threat == null and g.active_hero() == other
		"teleport_moves":
			var partner := _partner(g, p.partner)
			t._story(g, other, [Sym.MOVE])
			t._prefer = ["mitnehmen"]
			return t._play(g, card) and t._do(g, "move", {"to":3, "cost":1}) and h.location == 3 and partner.location == 3
		"bond":
			var partner := _partner(g, p.partner)
			partner.hand = [partner.deck.draw()]
			t._prefer = ["2 karte"]
			return t._play(g, card) and partner.hand.size() == 3
		"lightforce_daggers":
			t._fill(g, 0, 2)
			g.villain.location = 0
			t._prefer = [g.villain.name, "handlanger"]
			return t._play(g, card) and g.villain.health == 7 and t._thugs(g, 0) == 0
		"lightforce_generation":
			if not card.starting_hand or not t._play(g, card):
				return false
			t._fill(g, 0, 0, 2)
			t._do(g, "end_turn")
			g.current_hero = h.index
			t._prefer = ["zivilist"]
			var hand := h.hand.size()
			g._add_steps([g._start_hero_turn])
			g.process()
			t._settle(g)
			return hand >= 2 and t._civs(g, 0) == 1 and g.rescued_total == 1 and h.hand.size() == hand + 1
		"lightforce_purge":
			t._fill(g, 0, 3, 1)
			return t._play(g, card) and t._thugs(g, 0) == 1 and t._civs(g, 0) == 1 and g.rescued_total == 2 and g.defeated_total == 0
	return false


## The other half of the pair takes the place of the third hero.
static func _partner(g: GameController, id: String) -> HeroState:
	var partner := HeroState.from_dict(g.db.heroes[id], 2)
	partner.draw_cards(3)
	g.heroes[2] = partner
	return partner
