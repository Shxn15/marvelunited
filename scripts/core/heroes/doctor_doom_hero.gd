extends RefCounted


static func register_into(library: EffectLibrary) -> void:
	library.register("pain_is_for_lesser_men", HeroEffects.SharedOps.ongoing, true)
	library.register_hook("damaged", _reward)
	library.register("mine_is_the_power", _power, true)
	library.register_hook("turn_end", _flip)


static func _reward(g: GameController, h: HeroState, amount: int) -> void:
	if g.villain.resolving and not g.ongoing(h, "pain_is_for_lesser_men").is_empty():
		for i in amount:
			g._add_steps([_take.bind(g, h)])


static func _take(g: GameController, h: HeroState) -> void:
	var options := []
	for s: String in Sym.ACTIONS:
		options.append({"label":Sym.label(s), "value":s})
	options.append({"label":"Keinen Marker nehmen", "value":""})
	var choose := func(s: String) -> void:
		if s in Sym.ACTIONS:
			h.tokens[s] += 1
	g.ask("Pain Is for Lesser Men · Aktionsmarker wählen", options, choose, h, "token")


static func _power(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	var previous := []
	for i in range(g.storyline.size() - 2, -1, -1):
		var entry: Dictionary = g.storyline[i]
		if entry.type != "hero":
			continue
		# The normal play has already shared the immediate predecessor.
		if not previous.is_empty() and not g.turn.no_sharing:
			for s: String in GameController.story_symbols(entry):
				g.turn.pool[s] += 1
		previous.append(entry)
		if previous.size() == 3:
			break
	g.turn["power_cards"] = previous


static func _flip(g: GameController, _h: HeroState, _played: bool) -> void:
	if g.turn.has("power_cards"):
		for entry: Dictionary in g.turn.power_cards:
			entry.facedown = true
			g.villain.behaviour.on_card_turned(g, entry.card)
			entry.erase("covered")
		g.villain.behaviour.on_storyline_flipped(g)
