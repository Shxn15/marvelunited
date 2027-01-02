extends RefCounted
## Black Panther (Shuri): special abilities (effect ops in data/heroes/black_panther_shuri.json).
## Lab Genius is a shared op, her equipment lives in Equipment.


static func register_into(library: EffectLibrary) -> void:
	library.register("gifted_strategist", _strategist)
	library.register("shielding", _shielding)


## The two top plans: back in either order, or one of them under the deck. Infinity Stone markers
## keep their places.
static func _strategist(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var deck: Deck = g.villain.deck
	var slots := range(deck.size()).filter(func(i: int) -> bool: return not g.gauntlet.marker(deck.cards[i]))
	if slots.is_empty():
		g.log_msg("  Keine Masterplan-Karte im Deck.")
		return
	var top: Array = slots.slice(0, 2).map(func(i: int) -> MasterPlanCard: return deck.cards[i])
	var options := []
	for i in top.size():
		options.append({"label":"Oben lassen: " + top[i].describe(), "value":["keep", i], "art":top[i].art})
	for i in top.size():
		options.append({"label":"Unter das Deck: " + top[i].describe(), "value":["under", i], "art":top[i].art})
	var order := func(choice: Array) -> void:
		var chosen: MasterPlanCard = top[choice[1]]
		var cards: Array = slots.map(func(i: int) -> MasterPlanCard: return deck.cards[i])
		cards.erase(chosen)
		if choice[0] == "keep":
			cards.push_front(chosen)
		else:
			cards.append(chosen)
		for i in slots.size():
			deck.cards[slots[i]] = cards[i]
		g.log_msg("  Gifted Strategist · „%s“ liegt %s." % [chosen.name, "ganz oben" if choice[0] == "keep" else "unter dem Deck"])
	g.ask("Gifted Strategist · Welche Karte kommt wohin?", options, order, ctx.hero, "masterplan")


## Draw, or the heroic symbol of this card turns wild and the shield comes back at the end of the turn.
static func _shielding(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var charge := not Equipment.used(h, "hard_light_shield").is_empty()
	var options := []
	if not h.deck.is_empty():
		options.append({"label":"1 Karte ziehen", "value":"draw", "picture":ChoiceSpots.CARD})
	options.append({"label":"Heldentat als Joker" + (" und Hard Light Shield aufladen" if charge else ""), "value":"shield", "picture":Sym.WILD})
	var choose := func(what: String) -> void:
		if what == "draw":
			g.log_msg("  %s zieht %d Karte(n)." % [h.name, h.draw_cards(1)])
			return
		if int(g.turn.pool.get(Sym.HEROIC, 0)) > 0:
			g.turn.pool[Sym.HEROIC] -= 1
			g.turn.pool[Sym.WILD] = int(g.turn.pool.get(Sym.WILD, 0)) + 1
			g.log_msg("  Shielding · 1 Heldentat gilt als Joker.")
		if charge:
			Equipment.charge_later(g, "hard_light_shield")
	g.ask("Shielding · Karte ziehen oder Heldentat als Joker?", options, choose, h, "option")
