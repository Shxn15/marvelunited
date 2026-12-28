extends RefCounted
## Effect ops the spider heroes of Spider-Geddon share (data/heroes). Registered by
## HeroEffects.register_into.


static func register_into(library: EffectLibrary) -> void:
	library.register("free_move", HeroEffects.SharedOps.ongoing, true)
	library.register_hook("card_played", _free_move)
	library.register("spider_sense", HeroEffects.SharedOps.ongoing, true)
	library.register_hook("villain_ends_move", _sense)
	library.register_guard("sense_shield", "dodge", 5, _shield)
	library.register("great_deeds", _great_deeds)
	library.register_blocker("great_deeds", _no_deeds)
	library.register_hook("turn_end", _end_tokens)
	library.register("villain_turn_armor", HeroEffects.SharedOps.ongoing, true)
	library.register_guard("villain_turn_armor", "dodge", 14, _armor)
	library.register("choose_tokens", _choose_tokens)
	library.register_hook("villain_turn_end", _reset)


## Whatever counts once per villain turn is free again.
static func _reset(g: GameController) -> void:
	for h: HeroState in g.heroes:
		for used: String in ["sensed", "sense_shield", "armor_used", "decoy_used"]:
			h.guards.erase(used)


## Organic Webbing, Webbing Generation: no move at the bottom of the two latest hero cards.
static func _free_move(g: GameController, h: HeroState, _card: HeroCard) -> void:
	var effect := g.ongoing(h, "free_move")
	if effect.is_empty():
		return
	var index := g.storyline.find(g.turn.entry)
	if Sym.MOVE in GameController.story_symbols(g.turn.entry) or Sym.MOVE in GameController.story_symbols(g.previous_hero_entry(index)):
		return
	g.log_msg("  %s · 1 kostenlose Bewegung." % effect.title)
	HeroEffects._bonus_actions(g, {"tokens":{Sym.MOVE:1}}, {})


## Spider-Sense, Silk-Sense: step aside when a villain stops here.
static func _sense(g: GameController, destination: int) -> void:
	if not g.villain.resolving or g.has_threat_rule("no_villain_turn_moves"):
		return
	for h: HeroState in g.heroes_at(destination):
		if not h.ko and not h.eliminated and not h.has_guard("sensed") and not g.ongoing(h, "spider_sense").is_empty():
			g._add_steps([_offer_step.bind(g, h, destination)])


static func _offer_step(g: GameController, h: HeroState, from: int) -> void:
	var effect := g.ongoing(h, "spider_sense")
	if h.ko or h.location != from or effect.is_empty():
		return
	var options := [{"label":"Hier bleiben", "value":-1}]
	for i: int in g.neighbors(from):
		if i != g.villain.behaviour.blocked_location(g):
			options.append({"label":g.locations[i].name, "value":i, "location":i})
	var move := func(i: int) -> void:
		if i < 0:
			return
		h.guards["sensed"] = true
		if effect.get("shield", false):
			h.guards["sense_shield"] = true
		g.move_hero(h, i)
	g.ask("%s · Wohin weicht %s aus?" % [effect.title, h.name], options, move, h, "location", ChoiceSpots.move())


static func _shield(g: GameController, h: HeroState, amount: int) -> bool:
	if not h.has_guard("sense_shield") or not g.villain.resolving:
		return false
	h.guards.erase("sense_shield")
	g.log_msg("  Silk-Sense · %s ignoriert 1 Schaden." % h.name)
	HeroDamage.reduced(g, h, amount - 1, "sense_shield")
	return true


## Metal Armor, Black Suit: 1 damage less, once per villain turn.
static func _armor(g: GameController, h: HeroState, amount: int) -> bool:
	var effect := g.ongoing(h, "villain_turn_armor")
	if not g.villain.resolving or h.has_guard("armor_used") or effect.is_empty():
		return false
	if effect.get("threats_only", false) and g.effect_threat == null:
		return false
	if effect.get("alone", false) and g.heroes_at(h.location).any(func(o: HeroState) -> bool: return o != h and not o.ko and not o.eliminated):
		return false
	var choose := func(ignore: bool) -> void:
		if ignore:
			h.guards["armor_used"] = true
			g.log_msg("  %s · %s ignoriert 1 Schaden." % [effect.title, h.name])
		HeroDamage.reduced(g, h, amount - int(ignore), "villain_turn_armor")
	g.ask("%s · 1 Schaden ignorieren?" % effect.title, [{"label":"Ja", "value":true}, {"label":"Nein", "value":false}], choose, h)
	return true


## Great Power, Great Responsibility: what this effect defeats or rescues pays at the end of the turn.
static func _great_deeds(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var attack: bool = p.action == Sym.ATTACK
	var before := g.defeated_total if attack else g.rescued_total
	var act := HeroEffects._attack if attack else HeroEffects._heroic_at
	g._add_steps([act.bind(g, h, h.location, int(p.amount)), _count_deeds.bind(g, p, before)])


static func _count_deeds(g: GameController, p: Dictionary, before: int) -> void:
	var done := (g.defeated_total if p.action == Sym.ATTACK else g.rescued_total) - before
	if done <= 0 or g.turn.is_empty():
		return
	var due: Dictionary = g.turn.get("end_tokens", {})
	due[p.token] = int(due.get(p.token, 0)) + done
	g.turn["end_tokens"] = due
	g.log_msg("  %s · %d × %s am Ende des Zugs." % [p.title, done, Sym.label(p.token)])


static func _no_deeds(g: GameController, p: Dictionary, h: HeroState) -> String:
	if p.action == Sym.ATTACK:
		return "" if HeroEffects.can_redirect_attack(g, h) or not HeroEffects._targets(g, h.location, int(p.amount)).is_empty() else "Kein angreifbares Ziel an deinem Ort."
	return "" if not HeroEffects._heroic_targets(g, h, g.locations[h.location], int(p.amount)).is_empty() else "Hier gibt es nichts für eine Heldentat."


static func _end_tokens(g: GameController, h: HeroState, _played: bool) -> void:
	var due: Dictionary = g.turn.get("end_tokens", {})
	for symbol: String in due:
		h.tokens[symbol] += int(due[symbol])
	if not due.is_empty():
		g.log_msg("  %s erhält Aktionsmarker: %s" % [h.name, Sym.dict_text(due)])


## Channel Interdimensional Energy, Parker Industries: any mix of move, heroic and attack tokens;
## with `or_draw` the first answer may be 1 card instead.
static func _choose_tokens(g: GameController, p: Dictionary, ctx: Dictionary) -> void:
	_choose(g, ctx.hero, str(p.title), int(p.amount), p.get("or_draw", false))


static func _choose(g: GameController, h: HeroState, title: String, left: int, or_draw := false) -> void:
	if left <= 0:
		return
	or_draw = or_draw and not h.deck.is_empty()
	var options := []
	if or_draw:
		options.append({"label":"1 Karte ziehen", "value":ChoiceSpots.CARD})
	for symbol: String in Sym.ACTIONS:
		options.append({"label":Sym.label(symbol), "value":symbol})
	var take := func(choice: String) -> void:
		if choice == ChoiceSpots.CARD:
			h.draw_cards(1)
			g.log_msg("  %s zieht 1 Karte(n)." % h.name)
			return
		h.tokens[choice] += 1
		g.log_msg("  %s · %s-Marker für %s." % [title, Sym.label(choice), h.name])
		_choose(g, h, title, left - 1)
	var prompt := "1 Karte ziehen oder %d Marker nehmen?" % left if or_draw else "Noch %d Marker" % left
	g.ask("%s · %s" % [title, prompt], options, take, h, "token")
