extends RefCounted

const Rules := preload("res://scripts/core/villain_rules.gd")
const OPS := [
	"accelerate", "beetle", "blind_plan", "bullseye_henchman", "carnage_overflow",
	"chameleon", "crisis_any", "crisis_here", "discard_civilian", "discard_people",
	"discord", "draw_threat", "flip_hero", "glaive", "goblin_bam", "goblin_formula",
	"hela_overflow", "hit_active", "hit_any", "hit_one", "hit_one_twice", "infect_all",
	"infect_one", "kang_bam", "kidnap", "kraven_henchman", "location_crisis", "loki_heal",
	"lose_overflow", "modok_bam", "nearest_crisis", "necro_hit", "overthrow", "peril",
	"printed_bam", "replace_person", "revive_fenris", "rhino_bam", "ritual", "smuggling",
	"sorcery", "split_two", "spot", "technopathy", "transferral", "venom_bam"
]


static func register_into(library: EffectLibrary) -> void:
	for op in OPS:
		library.register(op, execute.bind(op))


static func _choose(g: GameController, targets: Array, amount: int, crisis := false) -> void:
	if amount <= 0:
		return
	var prompt := "Wer erhält eine Krise?" if crisis else "Wer erleidet %d Schaden?" % amount
	var choices := []
	for h in targets:
		if not h.ko:
			choices.append({"label":h.name, "value":h})
	var apply := func(h: HeroState):
		if crisis:
			g.add_crisis(h, amount)
		else:
			g.damage_hero(h, amount)
	g.ask(prompt, choices, apply, null, "hero")


static func _nearest_crisis(g: GameController, index: int) -> void:
	for i in g.locations.size():
		var targets := Rules.present(g, (index + i) % g.locations.size())
		if not targets.is_empty():
			_choose(g, targets, 1, true)
			return


static func _damage(g: GameController, targets: Array, amount: int) -> void:
	var steps := []
	for h in targets:
		steps.append(g.damage_hero.bind(h, amount))
	g._add_steps(steps)


static func _split_two(g: GameController, targets: Array) -> void:
	var choices := []
	for i in targets.size():
		for j in range(i, targets.size()):
			var label := "%s ×2" % targets[i].name if i == j else "%s + %s" % [targets[i].name, targets[j].name]
			choices.append({"label":label, "value":[targets[i], targets[j]]})
	var split := func(pair: Array):
		if pair[0] == pair[1]:
			g.damage_hero(pair[0], 2)
		else:
			_damage(g, pair, 1)
	g.ask("Lizard · 2 Schaden verteilen", choices, split)


static func _discard(g: GameController, loc: LocationState, token: String, all := false) -> int:
	var n := 0
	while loc.remove_token(token):
		n += 1
		if not all:
			break
	if n > 0:
		var message := "%d × %s abgelegt" % [n, Sym.label(token)]
		g.log_msg("  %s · %s." % [loc.name, message])
		g.cue({"kind":"discard_tokens","location":loc.index,"message":message})
	return n


static func _rhino(g: GameController, targets: Array) -> void:
	var distance: int = g.villain.steps_moved
	if distance == 0:
		return
	var steps := []
	for h in targets:
		steps.append(g.damage_hero.bind(h, distance))
	for h in targets:
		steps.append(_push_if_damaged.bind(g, h, h.hand.size()))
	g._add_steps(steps)


static func _push_if_damaged(g: GameController, h: HeroState, before: int) -> void:
	if h.hand.size() < before:
		g.move_hero(h, (h.location + 1) % g.locations.size())


static func _venom(g: GameController, targets: Array) -> void:
	var steps := []
	for h in targets:
		steps.append(g.damage_hero.bind(h, 2 if g.crisis_tokens.has(h) else 1))
	for h in targets:
		steps.append(_give_if_present.bind(g, h))
	g._add_steps(steps)


static func _give_if_present(g: GameController, h: HeroState) -> void:
	if not h.ko:
		g.add_crisis(h)


static func _kang(g: GameController) -> void:
	if not g.villain.in_play:
		g.queue_effects([{"op":"spawn", "where":"all"}], {})
	else:
		g.queue_effects([{"op":"damage_heroes", "amount":2}, {"op":"damage_heroes", "where":"adjacent"}],
			{"location":g.villain.location})


static func _place_threat(g: GameController, origin: int, passive := "") -> void:
	var v: VillainState = g.villain
	var distance := Rules.next_location(g, origin, func(l): return not l.has_active_threat())
	if distance == 0:
		return
	var loc: LocationState = g.locations[(origin + distance) % g.locations.size()]
	for t in v.threat_deck:
		if not passive.is_empty() and not t.passives.has(passive):
			continue
		v.threat_deck.erase(t)
		loc.threat = t
		g.log_msg("  %s erscheint in %s." % [t.name, loc.name])
		if v.all_threatened_loss and g.locations.all(func(l): return l.has_active_threat()):
			g._lose("%s bedroht alle Orte." % v.name)
		elif t.trigger == "placed":
			g._add_steps([g._trigger_threat.bind(loc)])
		else:
			g.cue({"kind":"notice", "title":t.name, "message":"Neue Gefahr in " + loc.name})
		return


static func _hela_overflow(g: GameController, index: int) -> void:
	for loc in g.locations:
		if loc.has_passive("fenris"):
			loc.threat.requirements[Sym.ATTACK] += 1
			g.log_msg("  Fenris Wolf erhält 1 Leben.")
			return
	_place_threat(g, index, "necroswords")


static func _kraven(g: GameController, loc: LocationState) -> void:
	var candidate := func(l): return not l.has_active_threat() and not Rules.present(g, l.index).is_empty()
	var distance := Rules.next_location(g, loc.index, candidate)
	var dest: LocationState = g.locations[(loc.index + distance) % g.locations.size()]
	if distance > 0:
		dest.threat = loc.threat
		loc.threat = null
		g.log_msg("  Kraven zieht nach %s." % dest.name)
	_damage(g, Rules.present(g, dest.index), 1)


static func _infect(loc: LocationState, all: bool) -> void:
	for i in loc.tokens.size():
		if loc.tokens[i] == Sym.CIVILIAN and i not in loc.marked_slots:
			loc.marked_slots.append(i)
			if not all:
				break


static func _carnage_overflow(g: GameController, origin: int) -> void:
	var maximum := Rules.most_civilians(g)
	if maximum == 0:
		return
	var distance := Rules.next_location(g, origin, func(l): return l.count(Sym.CIVILIAN) == maximum)
	var loc: LocationState = g.locations[(origin + distance) % g.locations.size()]
	var count := loc.marked_slots.size()
	while not loc.marked_slots.is_empty():
		loc.remove_token(Sym.CIVILIAN, loc.marked_slots[0])
	g.log_msg("  %s · %d markierte Zivilisten abgelegt." % [loc.name, count])
	g.advance_plot(count)


static func _replace(g: GameController, loc: LocationState, free_first := false) -> void:
	if free_first and loc.free_slots() > 0:
		g.add_crisis(loc)
	elif not loc.tokens.is_empty() and loc.remove_token(loc.tokens.front(), 0):
		g.add_crisis(loc)


static func _story_count(g: GameController, op: String, before_current: bool) -> int:
	var count := 0
	for i in g.storyline.size() - int(before_current):
		var entry: Dictionary = g.storyline[i]
		if entry.type == "villain" and not entry.get("facedown", false):
			for effect in entry.card.special_effects:
				if effect.op == op:
					count += 1
	return count


static func _symbols(g: GameController, symbol: String) -> int:
	var index: int = g.storyline.size()
	var count := 0
	for i in 2:
		var entry: Dictionary = g.previous_hero_entry(index)
		if entry.is_empty():
			break
		index = g.storyline.rfind(entry, index - 1)
		count += g.story_symbols(entry).count(symbol)
	return count


static func _technopathy(g: GameController) -> void:
	if not g.heroes.any(func(h): return not h.ko and h.total_tokens() > 0):
		Rules.flip_heroes(g, 2)
		return
	var decide := func(flip: bool):
		if flip:
			Rules.flip_heroes(g, 2)
		else:
			for h in g.heroes:
				if not h.ko:
					for s in h.tokens:
						h.tokens[s] = 0
	g.ask("Technopathy", [{"label":"Alle Aktionsmarker ablegen","value":false},
		{"label":"2 Heldenkarten umdrehen","value":true}], decide)


static func execute(g: GameController, _params: Dictionary, ctx: Dictionary, op: String) -> void:
	var v: VillainState = g.villain
	var i := int(ctx.get("location", v.location))
	var loc: LocationState = g.locations[i]
	var here := Rules.present(g, i)
	match op:
		"hit_one": _choose(g, here, 1)
		"hit_one_twice": _choose(g, here, 2)
		"hit_any": _choose(g, g.heroes, 1)
		"hit_active": g.damage_hero(ctx.hero, 1)
		"crisis_any": _choose(g, g.heroes, 1, true)
		"crisis_here": _choose(g, here, 1, true)
		"nearest_crisis": _nearest_crisis(g, i)
		"location_crisis": g.add_crisis(loc)
		"printed_bam": g.trigger_bam(true)
		"blind_plan": g.blind_plan()
		"beetle": _discard(g, loc, Sym.THUG)
		"discard_civilian": _discard(g, loc, Sym.CIVILIAN)
		"discard_people":
			_discard(g, loc, Sym.CIVILIAN, true)
			_discard(g, loc, Sym.THUG, true)
		"lose_overflow": g._lose("Überlauf gegen Bullseye in %s." % loc.name)
		"infect_one", "infect_all": _infect(loc, op == "infect_all")
		"carnage_overflow": _carnage_overflow(g, i)
		"peril":
			if _discard(g, loc, Sym.CIVILIAN, true) > 0:
				g.request_plan()
		"glaive":
			if here.size() == 1:
				_damage(g, here, 2)
			elif not g.locations.any(func(l): return Rules.present(g, l.index).size() == 1):
				_damage(g, g.heroes, 1)
		"ritual": g.advance_plot(loc.tokens.size())
		"goblin_formula", "transferral":
			# Continuous text is read from the face-up storyline at BAM! time.
			g.log_msg("  " + str(g.storyline.back().card.name) + " bleibt aktiv.")
		"goblin_bam": _damage(g, here, 1 + _story_count(g, "goblin_formula", false))
		"kidnap":
			if _discard(g, loc, Sym.CIVILIAN) > 0:
				v.hostages += 1
				g.log_msg("  Green Goblin hält %d Zivilisten fest." % v.hostages)
		"draw_threat": _place_threat(g, i)
		"kraven_henchman": _kraven(g, loc)
		"split_two": _split_two(g, here)
		"necro_hit": _choose(g, here, 2 if loc.count(Sym.THUG) > 0 else 1)
		"revive_fenris":
			if not g.has_threat_rule("fenris"):
				_place_threat(g, v.location, "fenris")
		"hela_overflow": _hela_overflow(g, i)
		"kang_bam": _kang(g)
		"replace_person": _replace(g, g.locations[v.location])
		"smuggling": _replace(g, loc, true)
		"overthrow":
			var count := _discard(g, loc, Sym.CIVILIAN, true)
			if count > 0:
				g.add_crisis(loc, count)
		"bullseye_henchman":
			for index in [i] + g.neighbors(i):
				var targets := Rules.present(g, index)
				if targets.is_empty():
					_discard(g, g.locations[index], Sym.CIVILIAN)
				else:
					_damage(g, targets, 1)
		"loki_heal":
			v.health += 1
			g.log_msg("  Loki erhält 1 Leben.")
		"sorcery", "discord":
			var targets: Array = g.heroes.filter(func(h):
				return not h.ko and (Rules.present(g, h.location).size() == 1) == (op == "sorcery"))
			if targets.is_empty():
				g.blind_plan()
			else:
				_damage(g, targets, 1)
		"modok_bam":
			var bonus := _story_count(g, "transferral", true) if ctx.get("printed", false) else 0
			Rules.flip_heroes(g, 1 + bonus)
		"flip_hero": Rules.flip_heroes(g, 1)
		"technopathy": _technopathy(g)
		"accelerate": g.villain_delay -= 1
		"chameleon": _choose(g, here, _symbols(g, Sym.ATTACK))
		"spot": Rules.flip_heroes(g, _symbols(g, Sym.HEROIC))
		"rhino_bam": _rhino(g, here)
		"venom_bam": _venom(g, here)
