extends RefCounted
## End-of-turn effects and the permanent rules of the Multiverse locations
## (data/locations/multiverse.json). Registered by LocationEffects. A location with "hero_starts"
## binds whoever starts the turn there, even while a threat covers its end-of-turn effect.

const Places := preload("res://scripts/core/expansion_location_effects.gd")


static func register_into(library: EffectLibrary) -> void:
	library.register("draw_or_discard", _draw_or_discard)
	library.register("fetch_henchman", _fetch)
	library.register("cover_latest", _cover)
	library.register("relocate_civilian", _relocate)
	library.register_hook("turn_start", _starts)


static func available(g: GameController, loc: LocationState, h: HeroState, effect: Dictionary) -> bool:
	match str(effect.get("op", "")):
		"draw_or_discard":
			return not h.hand.is_empty()
		"fetch_henchman":
			return not _far_henchmen(g, loc.index).is_empty()
		"cover_latest":
			return not GameController.story_symbols(_latest(g)).is_empty()
		"relocate_civilian":
			return not _civilians(g).is_empty()
	return true


# ---------------------------------------------------------------- permanent rules

## Niffleheim, Muspelheim. In the solo mode nobody has a turn of his own before the draw.
static func _starts(g: GameController, h: HeroState) -> void:
	if g.solo_mode() or h.away:
		return
	match binds(g.locations[h.location], h):
		"ignore_symbol":
			g.turn["ignore_symbol_here"] = g.locations[h.location].name
		"skip_draw":
			g.turn["skip_draw"] = g.locations[h.location].name


## What the location does to a hero who starts the turn there, "" for nothing.
static func binds(loc: LocationState, h: HeroState) -> String:
	if loc.hero_starts.is_empty() or h.hand.size() < int(loc.hero_starts.get("hand", 0)):
		return ""
	return str(loc.hero_starts.rule)


# ---------------------------------------------------------------- end of turn

## K'un-Lun: draw with 1 or 2 cards in hand, or 1 card for a wild token.
static func _draw_or_discard(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var options := []
	if h.hand.size() in [1, 2] and not h.deck.is_empty():
		options.append({"label":"1 Karte ziehen", "value":"draw", "picture":ChoiceSpots.CARD})
	options.append({"label":"1 Handkarte ablegen: 1 Joker-Marker", "value":"discard", "picture":Sym.WILD})
	options.append({"label":"Nicht nutzen", "value":""})
	var choose := func(what: String) -> void:
		if what == "draw":
			h.draw_cards(1)
			g.log_msg("  %s zieht 1 Karte." % h.name)
		elif what == "discard":
			Places._pay_cards(g, h, 1, func() -> void: Places._gain(g, h, Sym.WILD))
	g.ask("K’un-Lun · Karte ziehen oder Handkarte ablegen?", options, choose, h, "option")


static func _far_henchmen(g: GameController, here: int) -> Array:
	if g.villain.behaviour.protects_threats(g):
		return []
	return Places._henchmen(g).filter(func(o: Dictionary) -> bool: return int(o.location) != here)


## Project P.E.G.A.S.U.S.: the card (or a horseman's pawn) comes here and takes 1 damage.
static func _fetch(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var here: LocationState = g.locations[ctx.location]
	var fetch := func(who: Variant) -> void:
		if who is ThreatCard:
			g.riders.pawns[who.id] = here.index
			g.log_msg("  %s kommt nach %s." % [who.name, here.name])
			g._add_steps([g.riders.hit.bind(g, who.id, here.index, 1)])
			return
		var from: LocationState = g.locations[who]
		here.threat = from.threat
		from.threat = null
		g.log_msg("  %s kommt nach %s." % [here.threat.name, here.name])
		g.cue({"kind":"notice", "title":here.threat.name, "message":"Versetzt nach " + here.name})
		g._add_steps([HeroEffects._hit.bind(g, here.index, "henchman", 1)])
	g.ask("Welchen Schergen hierher holen?", _far_henchmen(g, here.index), fetch, ctx.hero, "location", ChoiceSpots.harm("Kommt her, 1 Schaden"))


static func _latest(g: GameController) -> Dictionary:
	return g.previous_hero_entry(g.storyline.size())


## Alchemax: a crisis token on one symbol of the latest hero card pays 1 wild token.
static func _cover(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var entry := _latest(g)
	var options := []
	for symbol: String in Sym.ALL:
		if symbol in GameController.story_symbols(entry):
			options.append({"label":"%s · %s" % [entry.card.name, Sym.label(symbol)], "value":symbol, "picture":symbol})
	var cover := func(symbol: String) -> void:
		cover_symbol(g, entry, symbol)
		Places._gain(g, ctx.hero, Sym.WILD)
	g.ask("Alchemax · Welches Symbol abdecken?", options, cover, ctx.hero, "option")


static func cover_symbol(g: GameController, entry: Dictionary, symbol: String) -> void:
	var covered: Array = entry.get("covered", [])
	covered.append(symbol)
	entry["covered"] = covered
	g.log_msg("  Krisenmarker auf %s von „%s“." % [Sym.label(symbol), entry.card.name])


## Places with a civilian for whom there is room somewhere else.
static func _civilians(g: GameController) -> Array:
	return g.locations.filter(func(l: LocationState) -> bool: return l.count(Sym.CIVILIAN) > 0 and not _rooms(g, l).is_empty()).map(
		func(l: LocationState) -> Dictionary: return {"label":l.name, "value":l.index, "location":l.index, "target":Sym.CIVILIAN})


static func _rooms(g: GameController, from: LocationState) -> Array:
	return Places._places(g, from.index, true)


## United Nations Headquarters.
static func _relocate(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var from := func(i: int) -> void:
		var origin: LocationState = g.locations[i]
		var to := func(k: int) -> void:
			var slot := origin.tokens.find(Sym.CIVILIAN)
			var marked := slot in origin.marked_slots
			var dest: LocationState = g.locations[k]
			if slot < 0 or dest.free_slots() <= 0 or not origin.remove_token(Sym.CIVILIAN, slot):
				return
			dest.add_token(Sym.CIVILIAN)
			if marked:
				dest.marked_slots.append(dest.tokens.size() - 1)
			g.log_msg("  1 Zivilist zieht von %s nach %s." % [origin.name, dest.name])
		g.ask("Wohin mit dem Zivilisten?", _rooms(g, origin), to, ctx.hero, "location", ChoiceSpots.help("+1 Zivilist"))
	g.ask("Von wo 1 Zivilisten versetzen?", _civilians(g), from, ctx.hero, "location", ChoiceSpots.help("−1 Zivilist"))
