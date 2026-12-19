extends RefCounted
## Checks for the X-Men specials (Season 2) against their printed text. Part of
## hero_specials_test.gd, which passes itself as `t` for its table helpers.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const OPS := ["treat_as_wild", "adjacent_attacks", "major_telekinesis", "swap_previous_story", "double_agent",
	"protect_weaklings", "charge", "spymaster_nearby", "metamorph", "mind_alteration", "give_other_tokens",
	"telepathic_swap", "relocate_heroes", "healing_factor"]


static func check(t: SceneTree, g: GameController, h: HeroState, other: HeroState, card: HeroCard, p: Dictionary) -> String:
	match str(p.op):
		"treat_as_wild":
			if not t._play(g, card):
				return "nicht gespielt"
			var kind := str(p.symbol)
			var expect: int = card.symbols.size() if kind == "all" else card.symbols.count(kind) + card.symbols.count(Sym.WILD)
			if g.remaining(Sym.WILD) != expect or (kind != "all" and g.remaining(kind) != 0):
				return "Joker %d statt %d" % [g.remaining(Sym.WILD), expect]
		"adjacent_attacks":
			t._fill(g, 1, 1)
			t._fill(g, 5, 1)
			if not t._play(g, card) or t._thugs(g, 1) + t._thugs(g, 5) != 0:
				return "Nachbarorte nicht getroffen"
		"major_telekinesis":
			t._fill(g, 1, 0, 1)
			t._fill(g, 5, 1)
			t._prefer = [g.locations[1].name, "zivilist"]
			if not t._play(g, card) or t._civs(g, 1) != 0 or t._thugs(g, 5) != 0:
				return "Zivilisten %d, Handlanger %d" % [t._civs(g, 1), t._thugs(g, 5)]
		"swap_previous_story":
			t._story(g, other, [Sym.MOVE])
			t._story(g, other, [Sym.ATTACK])
			if not t._play(g, card) or g.remaining(Sym.ATTACK) != 0 or g.remaining(Sym.MOVE) != 1:
				return "Bewegung %d, Angriff %d" % [g.remaining(Sym.MOVE), g.remaining(Sym.ATTACK)]
		"double_agent":
			g.locations[1].threat = ThreatCard.from_dict({"id": "fixture", "name": "Fixture", "henchman": true, "health": 3})
			if not t._play(g, card) or not t._do(g, "move", {"to": 1}):
				return "nicht bewegt"
			if not g.log_lines.any(func(line: String) -> bool: return line.contains("Double Agent Juggernaut ·")):
				return "Masterplan nicht aufgedeckt"
		"protect_weaklings":
			if not t._play(g, card):
				return "nicht gespielt"
			t._fill(g, 0, 0, 2)
			t._prefer = ["schützen"]
			Kit.discard_civilians(g, g.locations[0], -1)
			t._settle(g)
			if t._civs(g, 0) != 2:
				return "%d Zivilisten geschützt" % t._civs(g, 0)
		"charge":
			t._fill(g, 1, 1)
			t._prefer = [g.locations[1].name]
			if not t._play(g, card) or h.location != 1 or t._thugs(g, 1) != 0:
				return "Ort %d, Handlanger %d" % [h.location, t._thugs(g, 1)]
		"spymaster_nearby":
			t._prefer = [g.locations[1].name]
			if not t._play(g, card) or g.next_spawn_block != 1:
				return "Schutz an %d" % g.next_spawn_block
		"metamorph":
			if not t._play(g, card):
				return "nicht gespielt"
			t._fill(g, 0, 2)
			var hand := h.hand.size()
			g.phase = GameController.Phase.VILLAIN
			t._prefer = ["handlanger"]
			g.damage_hero(h, 1)
			t._settle(g)
			if t._thugs(g, 0) != 1 or h.hand.size() != hand:
				return "Handlanger %d, Hand %d/%d" % [t._thugs(g, 0), h.hand.size(), hand]
		"mind_alteration":
			t._fill(g, 0, 3)
			if not t._play(g, card) or t._thugs(g, 0) != 1 or t._civs(g, 0) != 2:
				return "Handlanger %d, Zivilisten %d" % [t._thugs(g, 0), t._civs(g, 0)]
		"give_other_tokens":
			t._prefer = [other.name]
			if not t._play(g, card):
				return "nicht gespielt"
			for s in p.tokens:
				if int(other.tokens[s]) != int(p.tokens[s]):
					return "%s erhält %d %s" % [other.name, other.tokens[s], s]
		"telepathic_swap":
			var fixture: HeroCard = t._story(g, other, [Sym.MOVE])
			t._prefer = [other.name, "#1", "·"]
			if not t._play(g, card) or g.storyline[0].card == fixture or fixture not in other.hand:
				return "nicht getauscht"
		"relocate_heroes":
			t._prefer = [other.name, g.locations[2].name, "fertig"]
			if not t._play(g, card) or other.location != 2:
				return "%s an Ort %d" % [other.name, other.location]
		"healing_factor":
			if not t._play(g, card):
				return "nicht gespielt"
			h.hand = [h.deck.draw()]
			t._prefer = ["1 karte"]
			g._villain_turn_end()
			t._settle(g)
			if h.hand.size() != 2:
				return "Hand %d" % h.hand.size()
		_:
			return "keine Prüfung für " + str(p.op)
	return ""
