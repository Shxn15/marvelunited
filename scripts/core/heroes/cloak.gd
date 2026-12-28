extends RefCounted
## Cloak: special abilities (effect ops in data/heroes/cloak.json). Bond is a shared op.

const TITLE := "Darkforce Channelling"
const DAMAGE := 2


static func register_into(library: EffectLibrary) -> void:
	library.register("teleport_moves", HeroEffects.SharedOps.ongoing, true)
	library.register("darkforce_channelling", _vanish)
	library.register_blocker("darkforce_channelling", func(g: GameController, _p: Dictionary, h: HeroState) -> String:
		return "An deinem Ort ist kein Scherge." if _henchmen(g, h).is_empty() else "")
	library.register_hook("hero_moved", _company)
	library.register_hook("before_draw", _due)


## Darkforce Teleportation: HeroActions.move_targets offers every location; whoever the card
## names stands beside him and may come along.
static func _company(g: GameController, h: HeroState, origin: int, destination: int) -> void:
	if g.phase != GameController.Phase.HERO_ACTIONS or h != g.active_hero() or origin == destination:
		return
	var card := g.ongoing(h, "teleport_moves")
	for other: HeroState in g.heroes_at(origin):
		if not card.is_empty() and other.id == card.partner and not other.ko and not other.eliminated:
			var come := func(yes: bool) -> void:
				if yes:
					g.move_hero(other, destination)
			g._add_steps([g.ask.bind("Darkforce Teleportation · %s mitnehmen?" % other.name,
				[{"label":"Mitnehmen", "value":true}, {"label":"Hier lassen", "value":false}], come, h, "option")])


# ---------------------------------------------------------------- Darkforce Channelling

static func _henchmen(g: GameController, h: HeroState) -> Array:
	return g.henchmen_at(g.locations[h.location])


static func _vanish(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var h: HeroState = ctx.hero
	var options := []
	for t: ThreatCard in _henchmen(g, h):
		options.append({"label":"%s · %d LP" % [t.name, t.remaining_health()], "value":t})
	g.ask("%s · Welchen Schergen nimmt %s mit?" % [TITLE, h.name], options, _take.bind(g, h), h, "option",
		ChoiceSpots.harm("Verschwindet mit %s" % h.name))


## Out of play both are nowhere: HeroState.away skips him in every rule, his turn ends, and the
## henchman's location is free until they come back.
static func _take(t: ThreatCard, g: GameController, h: HeroState) -> void:
	h.away = true
	h.ko = true
	h.away_with = t
	if g.riders:
		g.riders.pawns[t.id] = -1
	else:
		g.locations[h.location].threat = null
	g.log_msg("  %s · %s und %s verlassen das Spiel." % [TITLE, h.name, t.name])
	g.cue({"kind":"notice", "title":TITLE, "location":h.location, "message":"%s und %s verschwinden." % [h.name, t.name]})


static func _due(g: GameController, h: HeroState) -> Array:
	return [_return.bind(g, h)] if h.away or h.away_with != null else []


static func _return(g: GameController, h: HeroState) -> void:
	var places := g.locations.filter(func(loc: LocationState) -> bool:
		return not loc.has_active_threat() and loc.hidden_threat == null and loc.index != g.villain.behaviour.blocked_location(g))
	# Every location under threat: he comes back alone, the henchman at the next chance.
	var alone := places.is_empty()
	if alone:
		if not h.away:
			return
		places = g.locations.filter(func(loc: LocationState) -> bool: return loc.index != g.villain.behaviour.blocked_location(g))
	var options := []
	for loc: LocationState in places:
		options.append({"label":loc.name, "value":loc.index})
	var who := h.name if alone else h.away_with.name if not h.away else "%s und %s" % [h.name, h.away_with.name]
	g.ask("%s · Wohin kehren sie zurück? %s" % [TITLE, who], options, _land.bind(g, h, alone), h, "location",
		{"deed":ChoiceSpots.MOVE, "effect":"Rückkehr" if alone else "Rückkehr, %d Schaden" % DAMAGE})


static func _land(i: int, g: GameController, h: HeroState, alone: bool) -> void:
	var loc: LocationState = g.locations[i]
	if h.away:
		h.away = false
		# A knock-out on his last card counts from now on; otherwise he simply stands there again.
		h.ko = h.hand.is_empty()
		h.location = i
		g.log_msg("  %s · %s kehrt in %s zurück." % [TITLE, h.name, loc.name])
	if alone:
		g.cue({"kind":"notice", "title":TITLE, "location":i, "message":"%s kehrt in %s zurück." % [h.name, loc.name]})
		return
	var t := h.away_with
	h.away_with = null
	if g.riders:
		g.riders.pawns[t.id] = i
	else:
		loc.threat = t
		loc.convert_civilians()
	g.log_msg("  %s · %s erscheint in %s." % [TITLE, t.name, loc.name])
	g.cue({"kind":"notice", "title":TITLE, "location":i, "message":"%s und %s kehren in %s zurück." % [h.name, t.name, loc.name]})
	if g.villain.all_threatened_loss and g.locations.all(func(l: LocationState) -> bool: return l.has_active_threat()):
		g._lose("%s bedroht alle Orte." % g.villain.name)
		return
	g._add_steps([HeroEffects._hit.bind(g, i, "rider/" + t.id if g.riders else "henchman", DAMAGE)])
