extends RefCounted

const Rules := preload("res://scripts/core/villain_rules.gd")
## Ops several villains share. An op only one villain uses lives in its own rule file
## (scripts/core/villains/<id>.gd) and uses the helpers below.
const OPS := [
	"blind_plan", "crisis_here", "discard_people", "discard_to_one", "hit_active", "hit_any", "hit_near", "hit_one", "hit_one_twice", "location_crisis", "printed_bam",
]


static func register_into(library: EffectLibrary) -> void:
	for op in OPS:
		library.register(op, execute.bind(op))


static func choose(g: GameController, targets: Array, amount: int, crisis := false) -> void:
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
	g.ask(prompt, choices, apply, null, "hero", ChoiceSpots.harm().merged({"crisis":amount} if crisis else {}))


## 1 hero at each location next to `index`, and at `index` itself unless `own` is false.
static func hit_near(g: GameController, index: int, amount: int, own := true) -> void:
	for i: int in ([index] if own else []) + g.neighbors(index):
		g._add_steps([func() -> void: choose(g, Rules.present(g, i), amount)])


static func damage(g: GameController, targets: Array, amount: int) -> void:
	var steps := []
	for h in targets:
		steps.append(g.damage_hero.bind(h, amount))
	g._add_steps(steps)


static func discard(g: GameController, loc: LocationState, token: String, all := false) -> int:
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


## Discards `amount` civilians at `loc` (< 0 = all) unless a hero protects them
## (EffectLibrary guards, stage "civilian"); the protection resolves the discard itself.
static func discard_civilians(g: GameController, loc: LocationState, amount: int) -> void:
	if loc.count(Sym.CIVILIAN) == 0 or amount == 0:
		return
	for guard: Dictionary in g.effects.guards("civilian"):
		if guard.handler.call(g, loc, amount):
			return
	if amount < 0:
		discard(g, loc, Sym.CIVILIAN, true)
	else:
		for i in amount:
			discard(g, loc, Sym.CIVILIAN)


## The hero puts hand cards under the deck until one is left.
static func discard_to_one(h: HeroState, g: GameController) -> void:
	if h.ko or h.hand.size() <= 1:
		return
	var drop := func(i: int) -> void:
		g._discard_card(i, h)
		discard_to_one(h, g)
	g.ask("%s legt %d Handkarte(n) unter das Deck" % [h.name, h.hand.size() - 1], hand_options(h), drop, h)


static func hand_options(h: HeroState) -> Array:
	var options := []
	for i in h.hand.size():
		options.append({"label": h.hand[i].name + " · " + Sym.list_text(h.hand[i].symbols), "value": i, "card_index": i, "card": h.hand[i]})
	return options


static func place_threat(g: GameController, origin: int, passive := "") -> void:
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


static func replace_person(g: GameController, loc: LocationState, free_first := false) -> void:
	if free_first and loc.free_slots() > 0:
		g.add_crisis(loc)
	elif not loc.tokens.is_empty() and loc.remove_token(loc.tokens.front(), 0):
		g.add_crisis(loc)


static func story_count(g: GameController, op: String, before_current: bool) -> int:
	var count := 0
	for i in g.storyline.size() - int(before_current):
		var entry: Dictionary = g.storyline[i]
		if entry.type == "villain" and not entry.get("facedown", false):
			for effect in entry.card.special_effects:
				if effect.op == op:
					count += 1
	return count


static func execute(g: GameController, params: Dictionary, ctx: Dictionary, op: String) -> void:
	var i := index(g, ctx)
	var loc: LocationState = g.locations[i]
	var here := Rules.present(g, i)
	match op:
		"hit_one": choose(g, here, 1)
		"hit_one_twice": choose(g, here, 2)
		"hit_near": hit_near(g, i, int(params.amount), params.get("here", true))
		"hit_any": choose(g, g.heroes, 1)
		"hit_active": g.damage_hero(ctx.hero, 1)
		"crisis_here": choose(g, here, 1, true)
		"location_crisis": g.add_crisis(loc)
		"discard_to_one": discard_to_one(ctx.hero, g)
		"printed_bam": g.trigger_bam(true)
		"blind_plan": g.blind_plan()
		"discard_people":
			discard(g, loc, Sym.CIVILIAN, true)
			discard(g, loc, Sym.THUG, true)


## The location an effect works at: its own, or the villain's.
static func index(g: GameController, ctx: Dictionary) -> int:
	return int(ctx.get("location", g.villain.location))


static func location(g: GameController, ctx: Dictionary) -> LocationState:
	return g.locations[index(g, ctx)]


## Heroes (not K.O.) at the effect's location.
static func here(g: GameController, ctx: Dictionary) -> Array:
	return Rules.present(g, index(g, ctx))
