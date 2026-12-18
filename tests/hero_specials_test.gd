extends SceneTree
## Every hero special, checked against the text of its printed card: a small
## table is staged for each special (thugs, civilians, villain, storyline), the
## card is played, the special used and the outcome compared with the print.
## Copies with the same special are checked once per distinct effect.
## Choices pick the option whose label contains a preferred word, else the first.

var db := ContentDB.new()
var original: Dictionary
var checked := 0
var failures: Array = []
var _prefer: Array = []


func _init() -> void:
	db.load_all()
	original = db.scenario.duplicate(true)
	var seen := {}
	var ids: Array = db.heroes.keys()
	ids.sort()
	for id in ids:
		for card: HeroCard in HeroState.from_dict(db.heroes[id], 0).deck.cards:
			if not card.has_special():
				continue
			var key: String = id + "|" + card.name + "|" + JSON.stringify(card.special_effects)
			if seen.has(key):
				continue
			seen[key] = true
			_check_card(id, card)
	for f in failures:
		printerr("FEHLER ", f)
	print("Spezialfähigkeiten geprüft: %d, Abweichungen: %d" % [checked, failures.size()])
	if failures.is_empty():
		print("HERO_SPECIALS_OK")
	quit(0 if failures.is_empty() else 1)


# ---------------------------------------------------------------- fixture

func _fresh(id: String) -> GameController:
	db.scenario = original.duplicate(true)
	var others: Array = ["hulk", "thor", "black_widow"].filter(func(o: String) -> bool: return o != id)
	db.scenario.merge({"villain": "ultron", "training": true, "heroes": [id, others[0], others[1]],
		"location_pool": ["shield_hq", "stark_labs", "central_park", "avengers_mansion", "times_square", "avengers_tower"]}, true)
	var g := GameController.new()
	g.setup(db, 16)
	_settle(g)
	for loc: LocationState in g.locations:
		loc.tokens.clear()
		loc.slots = 8
		if loc.threat != null:
			loc.threat.cleared = true
		loc.hidden_threat = null
	for h: HeroState in g.heroes:
		h.location = 0
		for k in h.tokens:
			h.tokens[k] = 0
		h.invulnerable = false
	g.villain.location = 3
	g.villain.in_play = true
	g.villain_damageable = true
	g.villain.health = 8
	g.villain.max_health = 8
	g.crisis_tokens.clear()
	g.storyline.clear()
	g.current_hero = 0
	g.turn = {}
	g.phase = GameController.Phase.HERO_PLAY
	return g


## Resolves choices with the preferred words until the match is idle.
func _settle(g: GameController) -> void:
	for i in 300:
		if g.game_over:
			return
		if g.waiting:
			g.resume_presentation()
		elif not g.pending.is_empty():
			g.resolve_choice(_pick(g.pending.options))
		elif not g._queue.is_empty():
			g.process()
		else:
			return


func _pick(options: Array) -> int:
	if OS.get_environment("SPECIAL_DEBUG") != "":
		print("  WAHL ", options.map(func(o): return o.get("label", "")))
	for word in _prefer:
		for i in options.size():
			if str(options[i].get("label", "")).to_lower().contains(str(word).to_lower()):
				return i
	return 0


## Puts `card` into the hand, plays it and uses its special.
func _play(g: GameController, card: HeroCard) -> bool:
	var h := g.active_hero()
	h.hand.insert(0, card)
	g.perform({"kind": "play", "index": 0})
	_settle(g)
	if g.turn.get("card") != card:
		return false
	if not g.turn.special_used:
		if not g.special_unavailable_reason().is_empty():
			return false
		g.perform({"kind": "special"})
		_settle(g)
	return true


func _do(g: GameController, kind: String, extra := {}) -> bool:
	for a in g.get_actions():
		if a.kind == kind and extra.keys().all(func(k: String) -> bool: return a.get(k) == extra[k]):
			g.perform(a)
			_settle(g)
			return true
	return false


func _thugs(g: GameController, i: int) -> int:
	return g.locations[i].count(Sym.THUG)


func _civs(g: GameController, i: int) -> int:
	return g.locations[i].count(Sym.CIVILIAN)


func _fill(g: GameController, i: int, thugs: int, civs := 0) -> void:
	for n in thugs:
		g.locations[i].add_token(Sym.THUG)
	for n in civs:
		g.locations[i].add_token(Sym.CIVILIAN)


## A face-up hero card of `who` in the storyline before the play.
func _story(g: GameController, who: HeroState, symbols: Array, special := false) -> HeroCard:
	var data := {"id": "fixture_%d" % g.storyline.size(), "name": "Fixture", "symbols": symbols}
	if special:
		data.special = {"text": "Fixture", "effects": [{"op": "log", "text": "fixture"}]}
	var c := HeroCard.from_dict(data, who.id)
	g.storyline.append({"type": "hero", "card": c, "hero": who})
	return c


# ---------------------------------------------------------------- checks

func _check_card(id: String, card: HeroCard) -> void:
	checked += 1
	var op := str(card.special_effects[0].op)
	var p: Dictionary = card.special_effects[0]
	_prefer = []
	var g := _fresh(id)
	var h := g.active_hero()
	var other: HeroState = g.heroes[1]
	var ok := true
	var why := ""
	match op:
		"bonus_actions":
			var hand_before := h.hand.size()
			var before := {}
			for s in p.tokens:
				before[s] = 0
			ok = _play(g, card)
			for s in p.tokens:
				var own := card.symbols.count(s)
				if g.remaining(s) != own + int(p.tokens[s]):
					ok = false
					why = "%s: %d statt %d" % [s, g.remaining(s), own + int(p.tokens[s])]
			if card.special_effects.size() > 1 and card.special_effects[1].op == "draw":
				ok = ok and h.hand.size() == hand_before + 1
		"gain_tokens":
			var target := other if str(p.get("target", "self")) == "choose_hero" else h
			if target == other:
				_prefer = [other.name]
			ok = _play(g, card)
			var expect := 0
			for e in card.special_effects:
				for s in e.tokens:
					expect += int(e.tokens[s])
			ok = ok and target.total_tokens() == expect
			why = "Marker %d statt %d" % [target.total_tokens(), expect]
		"draw":
			var hand := h.hand.size()
			var others := other.hand.size()
			_prefer = [other.name]
			ok = _play(g, card)
			var mine := 0
			var theirs := 0
			for e in card.special_effects:
				if e.op == "draw":
					if str(e.get("target", "")) == "choose_other":
						theirs += int(e.get("amount", 1))
					else:
						mine += int(e.get("amount", 1))
			ok = ok and h.hand.size() == hand + mine and other.hand.size() == others + theirs
			why = "Hand %d/%d, anderer %d/%d" % [h.hand.size(), hand + mine, other.hand.size(), others + theirs]
			if card.special_effects.any(func(e: Dictionary) -> bool: return e.op == "invulnerable"):
				ok = ok and h.invulnerable
		"invulnerable", "enhanced_senses":
			ok = _play(g, card)
			var hand := h.hand.size()
			g.damage_hero(h, 2)
			_settle(g)
			ok = ok and h.hand.size() == hand
			why = "Schaden trotz Schutz"
		"draw_to_hand_size":
			_prefer = ["2 Karte"]
			h.hand = [h.deck.draw()]
			ok = _play(g, card) and h.hand.size() == int(p.limit)
			why = "Hand %d statt %d" % [h.hand.size(), p.limit]
		"defeat_all_thugs":
			_fill(g, 0, 3, 1)
			ok = _play(g, card) and _thugs(g, 0) == 0 and _civs(g, 0) == 1
		"defeat_thugs":
			_fill(g, 0, 3)
			ok = _play(g, card) and _thugs(g, 0) == 3 - int(p.amount)
		"attack_each_thug":
			_fill(g, 0, 3)
			ok = _play(g, card) and _thugs(g, 0) == 0
		"local_attack":
			g.villain.location = 0
			_prefer = [g.villain.name]
			ok = _play(g, card) and g.villain.health == 8 - int(p.amount)
			why = "Schurke %d" % g.villain.health
		"remote_attack":
			g.villain.location = 1
			_prefer = [g.villain.name, g.locations[1].name]
			var amount := int(p.amount)
			ok = _play(g, card)
			# Single target: the villain takes all of it; otherwise spread is allowed.
			ok = ok and g.villain.health <= 8 - (amount if p.get("single", false) else 1)
			why = "Schurke %d" % g.villain.health
		"anywhere_attack":
			_fill(g, 4, 3)
			_prefer = [g.locations[4].name]
			ok = _play(g, card) and _thugs(g, 4) == 3 - int(p.amount)
			why = "Handlanger %d" % _thugs(g, 4)
		"move_hero":
			_prefer = [g.locations[4].name]
			ok = _play(g, card) and h.location == 4
		"give_other_wild":
			_prefer = [other.name]
			ok = _play(g, card) and other.tokens[Sym.WILD] == 1 and h.total_tokens() == 0
		"give_other_token":
			_prefer = [other.name, "angriff"]
			ok = _play(g, card) and other.total_tokens() == 1 and other.tokens[Sym.WILD] == 0
		"split_nearby_attack":
			_fill(g, 0, 1)
			_fill(g, 1, 1)
			_fill(g, 5, 1)
			ok = _play(g, card) and _thugs(g, 0) + _thugs(g, 1) + _thugs(g, 5) == 3 - int(p.amount)
			why = "übrig %d" % (_thugs(g, 0) + _thugs(g, 1) + _thugs(g, 5))
		"sai", "electroshock_batons":
			_fill(g, 1, 2)
			_fill(g, 5, 2)
			ok = _play(g, card) and _thugs(g, 1) == 1 and _thugs(g, 5) == 1
		"kronan_fighter":
			_fill(g, 1, 2)
			_fill(g, 5, 2)
			_prefer = ["beiden", "nachbar"]
			ok = _play(g, card) and _thugs(g, 1) == 1 and _thugs(g, 5) == 1
		"heavy_firepower":
			_fill(g, 2, 3)
			_fill(g, 1, 1)
			_fill(g, 3, 1)
			g.villain.location = 4
			_prefer = [g.locations[2].name]
			ok = _play(g, card) and _thugs(g, 2) == 1 and _thugs(g, 1) == 0 and _thugs(g, 3) == 0
			why = "%d/%d/%d" % [_thugs(g, 1), _thugs(g, 2), _thugs(g, 3)]
		"longshot":
			_fill(g, 3, 3)
			g.villain.location = 1
			ok = _play(g, card) and _thugs(g, 3) == 1
		"adjacent_heroic":
			_fill(g, 1, 0, 3)
			_prefer = [g.locations[1].name]
			ok = _play(g, card) and _civs(g, 1) == 1
		"lyla_assistance":
			_fill(g, 4, 0, 2)
			_prefer = [g.locations[4].name]
			ok = _play(g, card) and _civs(g, 4) == 1
		"squirrel_army":
			for i in 6:
				_fill(g, i, 2)
			g.villain.location = 5
			_prefer = ["handlanger"]
			ok = _play(g, card)
			var left := 0
			for i in 6:
				left += _thugs(g, i)
			ok = ok and left == 6
			why = "übrig %d" % left
		"nice_duck":
			_fill(g, 0, 2)
			g.villain.location = 0
			ok = _play(g, card) and _thugs(g, 0) == 0 and g.villain.health == 6
			why = "Handlanger %d, Schurke %d" % [_thugs(g, 0), g.villain.health]
		"hulk_smash":
			_fill(g, 0, 2, 2)
			g.villain.location = 0
			var others_hand := other.hand.size()
			ok = _play(g, card) and _thugs(g, 0) == 0 and _civs(g, 0) == 0 and g.villain.health == 7
			# "EVERYTHING else": the other heroes there are hit as well.
			ok = ok and other.hand.size() == others_hand - 1
			why = "Handlanger %d, Zivilisten %d, Schurke %d, Held %d/%d" % [_thugs(g, 0), _civs(g, 0), g.villain.health, other.hand.size(), others_hand - 1]
		"neutron_disintegrator":
			g.villain.location = 0
			ok = _play(g, card) and g.villain.health == 1 and g.remaining(Sym.ATTACK) == 0
			why = "Schurke %d" % g.villain.health
		"precision_shot", "claws_2099":
			g.villain.location = 0
			_prefer = [g.villain.name]
			ok = _play(g, card) and g.villain.health == 8 - (4 if op == "precision_shot" else 2)
			why = "Schurke %d" % g.villain.health
		"grow_attack":
			g.villain.location = 1
			_prefer = [g.locations[1].name, g.villain.name]
			ok = _play(g, card) and h.location == 1 and g.villain.health == 5
			why = "Ort %d, Schurke %d" % [h.location, g.villain.health]
		"revenge":
			_fill(g, 2, 1)
			ok = _play(g, card) and h.location == 2 and _thugs(g, 2) == 0
		"energy_projection":
			_fill(g, 4, 2)
			_prefer = [g.locations[4].name]
			ok = _play(g, card) and h.location == 4 and _thugs(g, 4) == 1
		"special_ops_training":
			_fill(g, 4, 3)
			_prefer = [g.locations[4].name]
			ok = _play(g, card) and h.location == 4 and _thugs(g, 4) == 1
		"strafing_run":
			_fill(g, 0, 2)
			_prefer = [g.locations[1].name]
			ok = _play(g, card) and _thugs(g, 0) == 0 and h.location == 1
			why = "Handlanger %d, Ort %d" % [_thugs(g, 0), h.location]
		"cloak_levitation":
			_fill(g, 1, 1)
			_prefer = ["angriff"]
			ok = _play(g, card) and _thugs(g, 1) == 0
		"supernatural_awareness":
			_fill(g, 0, 1, 1)
			var hand := h.hand.size()
			ok = _play(g, card) and _thugs(g, 0) == 0 and _civs(g, 0) == 0 and h.hand.size() == hand + 1
		"great_power":
			_fill(g, 0, 2)
			ok = _play(g, card) and _thugs(g, 0) == 0 and h.tokens[Sym.HEROIC] == 2
		"great_responsibility":
			_fill(g, 0, 0, 3)
			_prefer = ["3 Zivilist"]
			ok = _play(g, card) and _civs(g, 0) == 0 and h.tokens[Sym.ATTACK] == 3
		"joint_attack":
			_fill(g, 0, 2)
			_prefer = [other.name]
			ok = _play(g, card) and _thugs(g, 0) == 0
		"turncoat":
			_fill(g, 0, 1, 2)
			_prefer = ["ja", "tauschen"]
			ok = _play(g, card) and _thugs(g, 0) == 2 and _civs(g, 0) == 1
		"yaka_whirlwind":
			_fill(g, 0, 1)
			_fill(g, 1, 2)
			_fill(g, 3, 1)
			ok = _play(g, card) and _thugs(g, 0) == 0 and _thugs(g, 1) == 1 and _thugs(g, 3) == 1
			why = "%d/%d/%d" % [_thugs(g, 0), _thugs(g, 1), _thugs(g, 3)]
		"move_other_adjacent":
			_prefer = [other.name, g.locations[1].name]
			ok = _play(g, card) and other.location in [1, 5] and h.location == 0
		"wings":
			_prefer = [g.locations[3].name, "alle", other.name]
			ok = _play(g, card) and h.location == 3
		"director_of_shield":
			_prefer = [other.name, g.locations[1].name]
			var sym := str(p.symbol)
			if sym == Sym.ATTACK:
				_fill(g, 0, 3)
			elif sym == Sym.HEROIC:
				_fill(g, 0, 0, 3)
			ok = _play(g, card)
			match sym:
				Sym.ATTACK: ok = ok and _thugs(g, 0) == 1
				Sym.HEROIC: ok = ok and _civs(g, 0) == 1
				Sym.MOVE: ok = ok and other.location != 0
		"young_genius":
			_prefer = [other.name, "2 Karte"]
			other.hand = [other.deck.draw()]
			ok = _play(g, card) and other.tokens[Sym.WILD] == 1 and other.hand.size() == 3
		"cat_instincts":
			ok = _play(g, card) and h.total_tokens() == 2 and h.tokens[Sym.WILD] == 0
		"rocket_tinker", "rocket_senses":
			_prefer = ["joker"]
			ok = _play(g, card) and h.tokens[Sym.WILD] == 1
		"interrogate", "night_vision":
			var top: MasterPlanCard = g.villain.deck.cards[0]
			_prefer = ["unter", "bottom"]
			ok = _play(g, card) and g.villain.deck.cards.back() == top
		"quantum_magic":
			var top3: Array = g.villain.deck.cards.slice(0, 3)
			var size := g.villain.deck.size()
			ok = _play(g, card) and g.villain.deck.size() == size
			ok = ok and g.villain.deck.cards.slice(0, 3).all(func(c: MasterPlanCard) -> bool: return c in top3)
		"book_vishanti":
			var size := g.villain.deck.size()
			_prefer = ["masterplan", "entfern"]
			ok = _play(g, card) and g.villain.deck.size() == size - 1
			why = "Deck %d statt %d" % [g.villain.deck.size(), size - 1]
		"image_projection":
			var size := g.villain.deck.size()
			ok = _play(g, card) and g.villain.deck.size() == size - 1
		"expert_detective":
			var top: MasterPlanCard = g.villain.deck.cards[0]
			ok = _play(g, card) and h.tokens[Sym.WILD] == top.move
			why = "Joker %d statt %d" % [h.tokens[Sym.WILD], top.move]
		"private_investigator":
			_prefer = [g.locations[4].name]
			ok = _play(g, card) and h.location == 4
		"eye_agamotto":
			var plan: MasterPlanCard = g.villain.deck.draw()
			g.storyline.append({"type": "villain", "card": plan})
			var size := g.villain.deck.size()
			_prefer = [plan.name]
			ok = _play(g, card) and g.villain.deck.size() == size + 1 and plan in g.villain.deck.cards
		"swap_threats":
			for i in [1, 2]:
				g.locations[i].threat = ThreatCard.from_dict({"id": "t%d" % i, "name": "T%d" % i, "requirements": {Sym.HEROIC: 3}})
			var a: ThreatCard = g.locations[1].threat
			ok = _play(g, card) and g.locations[2].threat == a
		"ninja_training", "poison_blast":
			_prefer = ["angriff", "zwei"]
			ok = _play(g, card) and g.remaining(Sym.ATTACK) == card.symbols.count(Sym.ATTACK) + 2
			why = "Angriffe %d" % g.remaining(Sym.ATTACK)
		"double_previous_attack":
			_story(g, other, [Sym.ATTACK, Sym.ATTACK])
			ok = _play(g, card) and g.remaining(Sym.ATTACK) == 1 + 4
			why = "Angriffe %d" % g.remaining(Sym.ATTACK)
		"transformation":
			var twin: HeroCard = HeroState.from_dict(db.heroes[id], 0).deck.cards.filter(func(c: HeroCard) -> bool: return c.name == card.name)[1]
			g.storyline.append({"type": "hero", "card": twin, "hero": h})
			g.storyline.append({"type": "hero", "card": _story(g, other, [Sym.HEROIC]), "hero": other})
			g.storyline.pop_back()
			ok = _play(g, card) and g.remaining(Sym.ATTACK) == 3
			why = "Angriffe %d" % g.remaining(Sym.ATTACK)
		"khonshu_power":
			_story(g, h, [Sym.MOVE], true)
			_story(g, other, [Sym.MOVE])
			ok = _play(g, card) and g.remaining(Sym.WILD) == 2
			why = "Joker %d" % g.remaining(Sym.WILD)
		"solar_gem_blast":
			g.villain.location = 0
			_story(g, other, [Sym.ATTACK, Sym.ATTACK])
			_story(g, h, [Sym.ATTACK])
			_prefer = [g.villain.name]
			ok = _play(g, card) and g.villain.health == 5
			why = "Schurke %d" % g.villain.health
		"common_sense":
			g.villain.health = 1
			_story(g, h, [Sym.MOVE], true)
			ok = _play(g, card) and g.game_over and g.won
		"hand_strength":
			ok = _play(g, card) and g.remaining(Sym.ATTACK) == card.symbols.count(Sym.ATTACK) + h.hand.size()
			why = "Angriffe %d, Hand %d" % [g.remaining(Sym.ATTACK), h.hand.size()]
		"evolving_intellect":
			for i in [1, 2]:
				while g.locations[i].free_slots() > 0:
					g.locations[i].add_token(Sym.THUG)
			ok = _play(g, card) and h.tokens[Sym.WILD] == 2
			why = "Joker %d" % h.tokens[Sym.WILD]
		"reshuffle_hand":
			ok = _play(g, card) and h.hand.size() == 3
		"peek_own_deck":
			var top: HeroCard = h.deck.cards[0]
			_prefer = ["unter"]
			ok = _play(g, card) and h.deck.cards.back() == top
		"delay_villain":
			g.villain.location = 0
			ok = _play(g, card) and g.villain_delay == 1
		"turn_ability":
			ok = _turn_ability(g, h, card, str(p.flag))
		"hunter_skills":
			_fill(g, 0, 0)
			g.villain.location = 0
			_prefer = [g.villain.name]
			ok = _play(g, card)
			_do(g, "attack_villain")
			ok = ok and g.villain.health == 6
			why = "Schurke %d" % g.villain.health
		"elongation":
			_fill(g, 1, 1)
			ok = _play(g, card) and (_do(g, "remote_action", {"symbol": Sym.ATTACK}) or _do(g, "attack_thug"))
			ok = ok and _thugs(g, 1) == 0
		"appearance_alteration":
			ok = _play(g, card) and g.remaining(Sym.WILD) >= card.symbols.size()
			why = "Joker %d" % g.remaining(Sym.WILD)
		"astral_projection":
			_fill(g, 2, 0, 1)
			_prefer = [g.locations[2].name]
			ok = _play(g, card) and _story(g, other, []) != null
			g.storyline.pop_back()
			ok = ok and (_do(g, "remote_action", {"symbol": Sym.HEROIC}) or _do(g, "rescue"))
			ok = ok and _civs(g, 2) == 0
		"master_marksman":
			_story(g, other, [Sym.MOVE])
			_fill(g, 0, 2)
			ok = _play(g, card) and _do(g, "marksman_convert")
			ok = ok and g.remaining(Sym.ATTACK) >= 2
		"gamora_token_bonus":
			# The spent attack token returns as an extra attack action.
			h.tokens[Sym.ATTACK] = 1
			_fill(g, 0, 6)
			ok = _play(g, card)
			var defeated := 0
			while defeated < 6 and _do(g, "attack_thug"):
				defeated += 1
			ok = ok and defeated == card.symbols.count(Sym.ATTACK) + 2
			why = "%d Handlanger besiegt statt %d" % [defeated, card.symbols.count(Sym.ATTACK) + 2]
		"psionic_field", "empathic_manipulation", "avatar_of_life", "cat_luck", "spymaster", "orb_agamotto", "immortality", "toony_essence", "toony_web", "martial_artist", "moon_knight_suit", "dora_milaje", "quantum_leap", "morphogenetics", "chaos_magic":
			ok = _lasting(g, h, other, card, op)
		_:
			ok = false
			why = "keine Prüfung für " + op
	if not ok:
		failures.append("%s · %s (%s) %s\n    %s" % [id, card.name, op, why, "\n    ".join(g.log_lines.slice(-7))])
	g.abandon()


## Turn abilities: the bonus follows the later action in the same turn.
func _turn_ability(g: GameController, h: HeroState, card: HeroCard, flag: String) -> bool:
	match flag:
		"radar_sense":
			_prefer = ["heldentat"]
			if not _play(g, card) or not _do(g, "move"):
				return false
			return h.tokens[Sym.HEROIC] + h.tokens[Sym.ATTACK] == 1
		"rescue_move_reward":
			_fill(g, 0, 0, 1)
			return _play(g, card) and _do(g, "rescue") and h.tokens[Sym.MOVE] == 1
		"thug_move_reward":
			_fill(g, 0, 1)
			return _play(g, card) and _do(g, "attack_thug") and h.tokens[Sym.MOVE] == 1
		"speed_rescue":
			_fill(g, 1, 0, 1)
			_prefer = ["retten", "ja"]
			return _play(g, card) and _do(g, "move", {"to": 1}) and _civs(g, 1) == 0
		"speed_fight":
			_fill(g, 1, 1)
			_prefer = ["besiegen", "ja"]
			return _play(g, card) and _do(g, "move", {"to": 1}) and _thugs(g, 1) == 0
		"speed_passengers":
			_prefer = [g.heroes[1].name, "mitnehmen", "ja"]
			return _play(g, card) and _do(g, "move", {"to": 1}) and g.heroes[1].location == 1
	return false


## Effects that last beyond the play: checked at the moment they matter.
func _lasting(g: GameController, h: HeroState, other: HeroState, card: HeroCard, op: String) -> bool:
	match op:
		"immortality", "toony_essence":
			h.hand = []
			if not _play(g, card):
				return false
			h.hand = [h.deck.draw()]
			g.damage_hero(h, 1)
			_settle(g)
			return h.hand.size() == 1
		"martial_artist":
			_fill(g, 0, 2)
			_prefer = ["handlanger"]
			if not _play(g, card):
				return false
			var hand := h.hand.size()
			g.damage_hero(h, 1)
			_settle(g)
			return h.hand.size() == hand and _thugs(g, 0) == 1
		"moon_knight_suit":
			_prefer = [g.locations[4].name]
			if not _play(g, card):
				return false
			var hand := h.hand.size()
			g.damage_hero(h, 1)
			_settle(g)
			return h.hand.size() == hand and h.location == 4
		"dora_milaje":
			_prefer = ["übernimmt"]
			if not _play(g, card):
				return false
			var mine := h.hand.size()
			var theirs := other.hand.size()
			g.damage_hero(other, 1)
			_settle(g)
			return other.hand.size() == theirs and h.hand.size() == mine - 1
		"psionic_field":
			if not _play(g, card):
				return false
			return g.next_psionic_field
		"empathic_manipulation":
			return _play(g, card) and g.next_bam_cancel
		"avatar_of_life":
			var size := g.storyline.size()
			if not _play(g, card):
				return false
			g._add_steps([g._villain_turn])
			_settle(g)
			var plan: Dictionary = g.storyline.back()
			return plan.type == "villain" and plan.get("facedown", false)
		"cat_luck":
			_prefer = ["unter", "andere", "ja"]
			if not _play(g, card):
				return false
			var first: MasterPlanCard = g.villain.deck.cards[0]
			g._add_steps([g._villain_turn])
			_settle(g)
			return g.villain.deck.cards.back() == first
		"spymaster":
			if not _play(g, card):
				return false
			g.villain.location = 0
			var spawn := MasterPlanCard.from_dict({"id": "fixture_spawn", "name": "Fixture", "move": 0, "spawn": {"center": [Sym.THUG, Sym.CIVILIAN]}})
			g.villain.deck.cards.push_front(spawn)
			g._add_steps([g._villain_turn])
			_settle(g)
			return g.locations[0].tokens.is_empty()
		"orb_agamotto":
			return _play(g, card) and g.revealed_top_plan() != null
		"toony_web":
			g.villain.location = 0
			if not _play(g, card):
				return false
			g.perform({"kind": "end_turn", "use_location": false})
			_settle(g)
			return g.skip_villain_move
		"quantum_leap":
			var old := _story(g, h, [Sym.ATTACK, Sym.ATTACK])
			_prefer = [old.name]
			if not _play(g, card):
				return false
			return g.turn.card == old and h.hand.has(card) == false and g.remaining(Sym.ATTACK) == 2
		"morphogenetics", "chaos_magic":
			var target := h if op == "morphogenetics" else other
			var old := _story(g, target, [Sym.WILD, Sym.WILD])
			_prefer = [target.name, old.name, "tauschen", "ja", " · "]
			if not _play(g, card):
				return false
			return target.hand.has(old)
	return false
