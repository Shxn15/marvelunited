extends RefCounted
## End-of-turn effects and the permanent effect of the Spider-Geddon locations
## (data/locations/spider_geddon.json). Registered by LocationEffects.


static func register_into(library: EffectLibrary) -> void:
	library.register("thugs_for_token", _thugs_for_token)
	library.register("guess_plan", _guess)
	library.register("sims_tokens", _sims)
	library.register("thug_damage", _thug_damage)
	library.register_guard("shelter", "dodge", 90, _shelter)


static func available(g: GameController, loc: LocationState, h: HeroState, effect: Dictionary) -> bool:
	match str(effect.get("op", "")):
		"thugs_for_token":
			return loc.free_slots() >= int(effect.amount)
		"guess_plan":
			return g._has_normal_plans() and g.revealed_top_plan() == null and not g.villain.protected_plan_deck
		"share_equipment":
			return Equipment.can_share(g, h)
		"thug_damage":
			return loc.count(Sym.THUG) > 0
	return true


## Japan: two thugs come here for one token.
static func _thugs_for_token(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var steps := []
	for n in int(p.amount):
		steps.append(g.place_token.bind(ctx.location, Sym.THUG))
	steps.append(func() -> void:
		var options := Sym.ACTIONS.map(func(s: String) -> Dictionary: return {"label":Sym.label(s), "value":s})
		var take := func(symbol: String) -> void:
			h.tokens[symbol] += 1
			g.log_msg("  %s erhält 1 %s-Marker." % [h.name, Sym.label(symbol)])
		g.ask("Japan · Welchen Marker nimmst du?", options, take, h, "token"))
	g._add_steps(steps)


## Las Vegas: does the next plan bring more thugs or more civilians? As many of both is neither.
static func _guess(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var index := g.villain.deck.cards.find_custom(func(c: MasterPlanCard) -> bool: return not g.gauntlet.marker(c))
	if index < 0:
		return
	var plan: MasterPlanCard = g.villain.deck.cards[index]
	var people: Array = plan.spawn.values().reduce(func(all: Array, part: Array) -> Array: return all + part, [])
	var lead := people.count(Sym.THUG) + people.count(Sym.DOOMBOT) - people.count(Sym.CIVILIAN)
	var tell := func(guess: String) -> void:
		var right := lead > 0 if guess == Sym.THUG else lead < 0
		g.log_msg("  Las Vegas · %s tippt auf mehr %s: %s" % [h.name, "Handlanger" if guess == Sym.THUG else "Zivilisten", "richtig!" if right else "falsch."])
		g.cue({"kind":"effect", "title":"Las Vegas", "location":h.location, "message":plan.describe(), "art":plan.art, "trigger":"special"})
		if right:
			h.tokens[Sym.WILD] += 1
			g.open_plan = plan
			g.log_msg("  %s erhält 1 Joker-Marker. Der oberste Masterplan bleibt offen." % h.name)
			return
		# Infinity Stone markers keep their places (Gauntlet).
		var dest := index
		for i in range(index + 1, g.villain.deck.size()):
			if not g.gauntlet.marker(g.villain.deck.cards[i]):
				g.villain.deck.cards[dest] = g.villain.deck.cards[i]
				dest = i
		g.villain.deck.cards[dest] = plan
		g.log_msg("  „%s“ kommt unter das Deck." % plan.name)
	g.ask("Las Vegas · Was bringt der oberste Masterplan mehr?", [
		{"label":"Handlanger", "value":Sym.THUG}, {"label":"Zivilisten", "value":Sym.CIVILIAN}], tell, h, "option")


## Sims Tower: take a heroic token from here or add one.
static func _sims(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var loc: LocationState = g.locations[ctx.location]
	var options := [{"label":"1 Heldentatmarker hierher legen", "value":1}]
	if loc.shelter > 0:
		options.push_front({"label":"1 Heldentatmarker von hier nehmen", "value":-1})
	var move := func(change: int) -> void:
		loc.shelter += change
		if change < 0:
			h.tokens[Sym.HEROIC] += 1
		g.log_msg("  Sims Tower · %d Heldentatmarker liegen hier." % loc.shelter)
	g.ask("Sims Tower · %d Marker liegen hier" % loc.shelter, options, move, h, "option")


static func _shelter(g: GameController, h: HeroState, amount: int) -> bool:
	var loc: LocationState = g.locations[h.location]
	if loc.shelter <= 0:
		return false
	var options := []
	for n in range(mini(amount, loc.shelter), -1, -1):
		options.append({"label":"Keinen Marker" if n == 0 else "%d Heldentatmarker" % n, "value":n, "picture":Sym.HEROIC})
	var pay := func(n: int) -> void:
		loc.shelter -= n
		if n > 0:
			g.log_msg("  %s · %s ignoriert %d Schaden." % [loc.name, h.name, n])
		HeroDamage.reduced(g, h, amount - n, "shelter")
	g.ask("%s · Wie viel von %d Schaden ignoriert %s?" % [loc.name, amount, h.name], options, pay, h, "option")
	return true


## Spider-Island: the thugs there hit whoever ends the turn beside them.
static func _thug_damage(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	g.damage_hero(ctx.hero, 1)
