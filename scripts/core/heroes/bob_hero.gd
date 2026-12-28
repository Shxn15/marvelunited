extends RefCounted


static func register_into(library: EffectLibrary) -> void:
	library.register("plan_z", _plan)
	library.register("run_away", _run)
	library.register("accidentally_heroic", _clear)
	library.register("join_aim", _aim)
	library.register("pool_pet", _pet)
	library.register("messing_up", _mess)
	library.register("clumsy_throw", _throw)
	library.register_hook("villain_arrived", _flee)
	library.register_guard("pool_pet", "discard", 10, _redirect)


static func _accelerate(g: GameController) -> void:
	g.villain_delay -= 1
	g.log_msg("  Der nächste Schurkenzug kommt 1 Karte früher.")


static func _plan(g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var choices := []
	for m: Dictionary in g.missions:
		if not m.complete:
			var n := 1 if m.counter == "threat" else 2
			choices.append({"label":"%s  +%d" % [m.name, mini(n, m.slots - m.progress)], "value":m.counter, "picture":Sym.MOVE if m.counter == "train_hope" else m.counter})
	var choose := func(counter: String) -> void:
		for i in (1 if counter == "threat" else 2):
			g._add_steps([g._mission_progress.bind(counter, ctx.hero.location, -1)])
		g._add_steps([_accelerate.bind(g)])
	g.ask("Plan Z · Welche Mission?", choices, choose, ctx.hero)


static func _run(_g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	ctx.hero.guards["run_away"] = true


static func _flee(g: GameController, destination: int) -> void:
	for h: HeroState in g.heroes_at(destination):
		if h.has_guard("run_away") and not h.ko:
			g._add_steps([g.move_hero.bind(h, (destination + 1) % g.locations.size(), " · Run Away!")])


static func _clear(g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var tile: LocationState = g.locations[h.location]
	if g.riders:
		var targets := []
		for t: ThreatCard in g.henchmen_at(tile):
			targets.append({"label":t.name,"value":t,"art":t.art})
		var remove := func(t: ThreatCard) -> void:
			g.riders.defeat(g, t)
			g._add_steps([_discard_all.bind(g, h)])
		g.ask("Welchen Reiter hier besiegen?", targets, remove, h, "option", ChoiceSpots.harm("Sofort besiegen"))
		return
	if not tile.has_active_threat() or tile.threat.needs(Sym.WILD) or g.villain.behaviour.protects_threats(g):
		return
	tile.threat.cleared = true
	g._threat_cleared(tile)
	g._add_steps([_discard_all.bind(g, h)])


static func _discard_all(g: GameController, h: HeroState) -> void:
	while not h.hand.is_empty():
		var card: HeroCard = h.hand.pop_front()
		h.deck.put_bottom(card)
		g.villain.behaviour.on_card_discarded(g, card)
	g.log_msg("  %s legt die ganze Hand unter das Deck." % h.name)
	if not h.ko:
		g._knock_out(h)


static func _aim(g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	ctx.hero.tokens[Sym.WILD] += 1
	for h: HeroState in g.heroes:
		if h != ctx.hero and not h.ko:
			g._add_steps([g.chaos.discard_token.bind(g, h)])


static func _pet(_g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	ctx.hero.guards["pool_pet"] = true


static func _redirect(g: GameController, h: HeroState, n: int) -> bool:
	if not h.has_guard("pool_pet") or g.solo_mode():
		return false
	for other: HeroState in g.heroes:
		if other.ko or other.hand.size() < n or not g.db.heroes[other.id].get("redirect_discards", false):
			continue
		var choose := func(target: HeroState) -> void:
			HeroDamage.discard_sequence(g, target, n)
		g.ask("Deadpool’s Pet · Wer wirft %d Karte(n) ab?" % n, [
			{"label":h.name,"value":h},{"label":other.name,"value":other}], choose, h)
		return true
	return false


static func _mess(g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	g.turn.pool[Sym.WILD] += 2
	var choices := [{"label":"Masterplan verdeckt anlegen", "value":false}]
	var definition: Dictionary = g.db.villains[g.villain.id]
	if not g.villain.hero_crisis_play.is_empty() or g.villain.crisis_limit > 0 or JSON.stringify(definition).contains("crisis") or JSON.stringify(definition).contains("Krisen"):
		choices.append({"label":"Jedem Helden 1 Krise geben", "value":true})
	var choose := func(crises: bool) -> void:
		if crises:
			for h: HeroState in g.heroes:
				if not h.eliminated:
					g._add_steps([g.add_crisis.bind(h)])
		else:
			g._add_steps([g.blind_plan])
	g.ask("Messing Up Stuff · Wähle die Nebenwirkung", choices, choose, ctx.hero)


static func _throw(g: GameController, _params: Dictionary, ctx: Dictionary) -> void:
	var options := []
	for h: HeroState in g.heroes_at(ctx.hero.location):
		if not h.ko and h != ctx.hero:
			options.append({"label":h.name, "value":h})
	var give := func(h: HeroState) -> void:
		h.tokens[Sym.ATTACK] += 2
		_accelerate(g)
	g.ask("Throw Clumsily · Wer erhält 2 Angriffsmarker?", options, give, ctx.hero, "hero")
