extends VillainBehaviour
## Keep Wanda's two roles independent. Set-aside cards are the actual cards
## removed before the opening draw, including duplicates of a printed power.
var reserve := {}
var blocked_at := -1


func prepare_hand(g: GameController, h: HeroState, count: int) -> void:
	reserve[h] = []
	var powers := h.deck.cards.filter(func(c: HeroCard) -> bool: return c.has_special())
	powers.sort_custom(func(a: HeroCard, b: HeroCard) -> bool: return a.id < b.id)
	if powers.size() <= 3:
		for card in powers:
			reserve[h].append(card)
			h.deck.cards.erase(card)
		h.draw_cards(count)
	else:
		g._add_steps([_select.bind(g, h, powers, count)])


func _select(g: GameController, h: HeroState, choices: Array, count: int) -> void:
	if reserve[h].size() == 3:
		h.draw_cards(count)
		return
	var options := []
	for c: HeroCard in choices:
		options.append({"value":c, "label":c.name + " · " + Sym.list_text(c.symbols), "details":c.special_text})
	var pick := func(c: HeroCard) -> void:
		reserve[h].append(c)
		h.deck.cards.erase(c)
		choices.erase(c)
		_select(g, h, choices, count)
	g.ask("%s · Spezialkarte beiseitelegen (%d/3)" % [h.name, reserve[h].size()+1], options, pick, h)


func on_mission(g: GameController) -> void:
	for h: HeroState in g.heroes:
		g._add_steps([_recover.bind(g, h)])


func _recover(g: GameController, h: HeroState) -> void:
	var options := []
	for c: HeroCard in reserve.get(h, []):
		options.append({"value":c, "label":c.name + " · " + Sym.list_text(c.symbols), "details":c.special_text})
	if options.is_empty():
		return
	options.append({"label":"Diesmal verzichten", "value":null})
	var pick := func(c: HeroCard) -> void:
		if c:
			reserve[h].erase(c)
			h.deck.cards.push_front(c)
			g.log_msg("  %s legt %s auf sein Deck." % [h.name, c.name])
	g.ask("%s · Spezialkarte zurückholen?" % h.name, options, pick, h)


func heroic_damage() -> bool:
	return true


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	if not g.villain.deck.is_empty():
		g.villain.deck.draw()
		g.log_msg("  K.O. · Ein Masterplan wird aus dem Spiel entfernt.")
	return true


func protects_threats(g: GameController) -> bool:
	for entry in g.storyline:
		if entry.type == "villain" and not entry.get("facedown", false) and entry.card.id == g.villain.first_card:
			return true
	return false


func blocked_location(g: GameController) -> int:
	return blocked_at if blocked_at >= 0 and not g.villain.resolving else -1


func _heal(g: GameController, count: int) -> void:
	g.villain.health += count
	g.log_msg("  Scarlet Witch erhält %d Leben (%d LP)." % [count, g.villain.health])


func _crisis(g: GameController, tile: LocationState) -> void:
	if not tile.has_active_threat() or g.game_over:
		return
	var t := tile.threat
	var stamp := int(t.progress.crisis)
	var cleared := t.contribute("crisis")
	g.log_msg("  %s · Darkhold-Seite %d/3 Krisen." % [tile.name, stamp + 1])
	if g.comic_animations:
		g.cue({"kind":"heroic_drop", "location":tile.index, "stamp":stamp, "symbol":"crisis", "cleared":cleared})
	if cleared:
		_heal(g, 2)
		g._threat_cleared(tile)


func _discard(g: GameController, h: HeroState, heal: bool) -> void:
	if h.ko or h.hand.is_empty() or (h.hand.size() == 1 and g.protects_last_card(h)):
		return
	var options := []
	for i in h.hand.size():
		options.append({"label":h.hand[i].name, "value":i, "card_index":i})
	var discard := func(i: int) -> void:
		g._discard_card(i, h)
		if heal:
			_heal(g, 1)
	g.ask("%s · 1 Handkarte abwerfen" % h.name, options, discard, h, "hand")


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var area := [g.villain.location] + g.neighbors(g.villain.location)
	match key:
		"pages", "discard":
			if key == "pages":
				for i in area:
					g._add_steps([_crisis.bind(g, g.locations[i])])
			for h: HeroState in g.heroes:
				if h.location in area:
					g._add_steps([_discard.bind(g, h, key == "discard")])
		"overflow":
			for i in g.locations.size():
				var tile: LocationState = g.locations[(ctx.location + i) % g.locations.size()]
				if tile.has_active_threat():
					_crisis(g, tile)
					break
		"all", "thugs":
			for h: HeroState in g.heroes:
				if key == "all" or g.locations[h.location].count(Sym.THUG) > 0:
					g._add_steps([g.damage_hero.bind(h, 1)])
		"flip":
			for h: HeroState in g.heroes:
				for entry in g.storyline:
					if entry.get("hero") == h and not entry.get("facedown", false) and entry.card.has_special():
						entry.facedown = true
						break
		"block":
			blocked_at = g.villain.location
		"empty":
			for tile: LocationState in g.locations:
				if tile.has_active_threat() and tile.threat.progress.crisis == 0:
					g._add_steps([_crisis.bind(g, tile)])
		"possessed":
			pass # Checked against the live storyline in protects_threats.


func start_plan() -> void:
	blocked_at = -1


func on_clear(g: GameController) -> void:
	if not g.locations.any(func(l: LocationState) -> bool: return l.has_active_threat()):
		g._lose("Alle Darkhold-Seiten wurden beseitigt.")
