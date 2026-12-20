extends RefCounted
## Checks for the X-Men specials (Season 2) against their printed text. Part of
## hero_specials_test.gd, which passes itself as `t` for its table helpers.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const OPS := ["treat_as_wild", "adjacent_attacks", "major_telekinesis", "swap_previous_story", "double_agent",
	"protect_weaklings", "charge", "spymaster_nearby", "metamorph", "mind_alteration", "give_other_tokens",
	"telepathic_swap", "relocate_heroes", "healing_factor", "energy_absorption", "energy_resistance",
	"fastball_special", "organic_steel_body", "intuitive_genius", "spirit_sight", "cryokinesis",
	"master_thief", "molecular_acceleration", "explosive_light_blasts", "psionic_shields",
	"ability_absorption", "power_absorption", "master_geneticist", "secret_agenda", "master_manipulator"]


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
			var moves := card.symbols.count(Sym.MOVE) + 1
			if not t._play(g, card) or g.remaining(Sym.ATTACK) != card.symbols.count(Sym.ATTACK) or g.remaining(Sym.MOVE) != moves:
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
		"energy_absorption":
			if not t._play(g, card) or h.tokens[Sym.ATTACK] != 1:
				return "kein Angriffsmarker"
			var hand := h.hand.size()
			g.damage_hero(h, 1)
			t._settle(g)
			if h.hand.size() != hand:
				return "Schaden nicht ignoriert"
		"energy_resistance":
			if not t._play(g, card):
				return "nicht gespielt"
			var hand := h.hand.size()
			g.effect_location = g.neighbors(h.location)[0]
			g.damage_hero(h, 1)
			t._settle(g)
			if h.hand.size() != hand:
				return "Schaden vom Nachbarort nicht verhindert"
		"fastball_special":
			other.hand = [HeroCard.from_dict({"id": "a", "name": "A", "symbols": [Sym.ATTACK, Sym.ATTACK]}, other.id)]
			t._fill(g, 1, 2)
			t._prefer = [other.name, g.locations[1].name]
			if not t._play(g, card) or other.location != 1 or t._thugs(g, 1) != 0:
				return "%s an %d, Handlanger %d" % [other.name, other.location, t._thugs(g, 1)]
		"organic_steel_body":
			if not t._play(g, card):
				return "nicht gespielt"
			while h.hand.size() < 3:
				h.hand.append(h.deck.draw())
			var hand := h.hand.size()
			g.phase = GameController.Phase.VILLAIN
			g.damage_hero(h, 1)
			t._settle(g)
			g.damage_hero(h, 1)
			t._settle(g)
			if h.hand.size() != hand - 1:
				return "Hand %d statt %d" % [h.hand.size(), hand - 1]
		"intuitive_genius":
			g.locations[0].threat = ThreatCard.from_dict({"id": "fixture", "name": "Fixture"})
			if not t._play(g, card) or not t._do(g, "threat", {"symbol": Sym.HEROIC}):
				return "keine Heldentat auf die Bedrohung"
			if int(g.locations[0].threat.progress[Sym.HEROIC]) != 2:
				return "%d Heldentaten gelegt" % g.locations[0].threat.progress[Sym.HEROIC]
		"spirit_sight":
			t._fill(g, 2, 1)
			t._prefer = [g.locations[2].name]
			if not t._play(g, card) or not t._do(g, "remote_action", {"symbol": Sym.ATTACK}) or t._thugs(g, 2) != 0:
				return "Handlanger in %s: %d" % [g.locations[2].name, t._thugs(g, 2)]
		"cryokinesis":
			g.villain.location = h.location
			if not t._play(g, card) or g.villain not in g.stunned:
				return "Schurke nicht betäubt"
		"master_thief":
			other.tokens[Sym.MOVE] = 1
			if not t._play(g, card) or h.tokens[Sym.WILD] != 1 or h.tokens[Sym.MOVE] != 1 or other.tokens[Sym.MOVE] != 0:
				return "Marker %s" % h.tokens
		"molecular_acceleration":
			h.tokens[Sym.HEROIC] = 1
			t._fill(g, 1, 3)
			t._prefer = ["heldentat", g.locations[1].name]
			if not t._play(g, card) or h.tokens[Sym.HEROIC] != 0 or t._thugs(g, 1) != 0:
				return "Handlanger %d" % t._thugs(g, 1)
		"explosive_light_blasts":
			t._fill(g, 0, 3)
			g.villain.location = 0
			t._prefer = ["handlanger"]
			if not t._play(g, card) or t._thugs(g, 0) != 0:
				return "Handlanger %d" % t._thugs(g, 0)
		"psionic_shields":
			if not t._play(g, card) or h not in g.bam_shields:
				return "kein Schild"
			var hand := h.hand.size()
			g.villain.location = h.location
			g.phase = GameController.Phase.VILLAIN
			g.trigger_bam(false)
			t._settle(g)
			if h.hand.size() != hand or h in g.bam_shields:
				return "Hand %d/%d" % [h.hand.size(), hand]
		"ability_absorption":
			var source := HeroCard.from_dict({"id": "fx", "name": "Fixture", "symbols": [], "special": {"text": "x", "effects": [{"op": "gain_tokens", "tokens": {"wild": 1}}]}}, other.id)
			g.storyline.append({"type": "hero", "card": source, "hero": other})
			var entry: Dictionary = g.storyline.back()
			if not t._play(g, card) or h.tokens[Sym.WILD] != 1:
				return "Spezialeffekt nicht genutzt"
			g.perform({"kind": "end_turn", "use_location": false})
			t._settle(g)
			if not entry.get("facedown", false):
				return "Karte nicht umgedreht"
		"power_absorption":
			t._story(g, other, [Sym.HEROIC, Sym.HEROIC])
			t._story(g, other, [Sym.MOVE])
			t._prefer = ["#1"]
			if not t._play(g, card) or g.remaining(Sym.HEROIC) < 2:
				return "Heldentaten %d" % g.remaining(Sym.HEROIC)
		"master_geneticist":
			var target: HeroCard = t._story(g, other, [Sym.MOVE])
			other.location = h.location
			if not t._play(g, card):
				return "nicht gespielt"
			g.perform({"kind": "end_turn", "use_location": false})
			t._settle(g)
			if not g.storyline.any(func(e: Dictionary) -> bool: return e.card == target and e.get("dna", false)):
				return "kein DNA-Marker gelegt"
		"secret_agenda":
			var source := HeroCard.from_dict({"id": "fx", "name": "Fixture", "symbols": [], "special": {"text": "x", "effects": [{"op": "gain_tokens", "tokens": {"wild": 1}}]}}, other.id)
			g.storyline.append({"type": "hero", "card": source, "hero": other, "dna": true})
			var entry: Dictionary = g.storyline.back()
			if not t._play(g, card) or h.tokens[Sym.WILD] != 1 or not entry.get("facedown", false) or entry.has("dna"):
				return "Effekt %d, umgedreht %s" % [h.tokens[Sym.WILD], entry.get("facedown", false)]
		"master_manipulator":
			t._prefer = [other.name]
			if not t._play(g, card) or g.forced_pick.get(other) != h:
				return "kein Zugriff auf die nächste Karte"
		_:
			return preload("res://tests/first_class_specials.gd").check(t, g, h, other, card, p)
	return ""
