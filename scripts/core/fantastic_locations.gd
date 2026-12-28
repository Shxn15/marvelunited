extends RefCounted
## Baxter Building, Mount Wundagore, 4 Yancy Street and Latveria.


static func register_into(library: EffectLibrary) -> void:
	library.register("baxter_building", _baxter)
	library.register("redraw_here", _redraw)
	library.register("extra_person_slot", _extra_slot)
	library.register("damage_per_thug", _damage)


static func _baxter(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var options := []
	if not h.deck.is_empty():
		options.append({"label":"1 Karte ziehen", "value":"", "picture":ChoiceSpots.CARD})
	var hero: Dictionary = g.db.heroes[h.id]
	if "Fantastic Four" in hero.get("teams", []) or h.id in p.get("alumni", []):
		for s: String in Sym.ACTIONS:
			options.append({"label":Sym.label(s) + "-Marker nehmen", "value":s})
	var choose := func(s: String) -> void:
		if s.is_empty():
			h.draw_cards(1)
		else:
			h.tokens[s] += 1
	g.ask("Baxter Building · Karte oder Marker?", options, choose, h, "option")


static func _redraw(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	for h: HeroState in g.heroes_at(ctx.location):
		if h.ko or h.eliminated:
			continue
		var amount := h.hand.size()
		while not h.hand.is_empty():
			var card: HeroCard = h.hand.pop_front()
			h.deck.put_bottom(card)
			g.villain.behaviour.on_card_discarded(g, card)
		h.draw_cards(amount)
		g.log_msg("  %s tauscht %d Handkarten aus." % [h.name, amount])
		if g.solo_mode():
			break


static func _extra_slot(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var tile: LocationState = g.locations[ctx.location]
	tile.slots += 1
	tile.extra_slots += 1
	g.log_msg("  %s hat jetzt %d Plätze." % [tile.name, tile.slots])


static func _damage(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	g.damage_hero(ctx.hero, g.locations[ctx.location].count(Sym.THUG))
