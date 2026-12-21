extends PhoenixVillain
## Magik (Phoenix Five): a K.O.'d hero is banished and a new one takes the seat, lying
## down at the same location; the fourth K.O. loses the match (data: ko_limit). Demons
## Rise returns every cleared Limbo Demons to the next locations without a threat.

const DEMONS := "Limbo Demons"

## Hero ids banished in this match.
var banished: Array = []
## Card ids of the cleared Limbo Demons.
var cleared: Array = []


func on_knock_out(g: GameController, h: HeroState) -> bool:
	h.eliminated = true
	banished.append(h.id)
	g.crisis_tokens.erase(h)
	for s: String in h.tokens:
		h.tokens[s] = 0
	g.log_msg("  %s wird nach Limbo verbannt." % h.name)
	return super(g, h)


func replace_eliminated(g: GameController, old: HeroState) -> bool:
	var banned := PhoenixCampaign.banned(g.db, g.scenario.phoenix) if PhoenixCampaign.active(g) else []
	var options := []
	for id: String in g.db.heroes:
		if id in banished or id in banned or g.heroes.any(func(h: HeroState) -> bool: return h.id == id):
			continue
		options.append({"value": id, "label": g.db.heroes[id].name, "hero_id": id})
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.label.naturalnocasecmp_to(b.label) < 0)
	if options.is_empty():
		g._lose("Es ist kein Ersatzheld mehr verfügbar.")
		return true
	var recruit := func(id: String) -> void:
		var h := HeroState.from_dict(g.db.heroes[id], old.index)
		g.challenges.prepare_deck(h)
		h.deck.shuffle(g.rng)
		h.starting_hand_on_top()
		h.location = old.location
		h.ko = true  # Lies down; the ordinary recovery draws the opening hand.
		g.heroes[h.index] = h
		for tile: Variant in g.challenges.links:
			if g.challenges.links[tile] == old:
				g.challenges.links[tile] = h
		g.log_msg("  %s kommt für %s ins Spiel." % [h.name, old.name])
		g._add_steps([g._start_hero_turn])
	g.ask("Limbo · Wer kommt für %s?" % old.name, options, recruit, null, "reinforce")
	return true


func on_threat_cleared(_g: GameController, threat: ThreatCard) -> void:
	if threat.name == DEMONS:
		cleared.append(threat.id)


func effect(g: GameController, key: String, _ctx: Dictionary) -> void:
	match key:
		"playground":
			for h: HeroState in g.heroes:
				if not h.ko and not h.eliminated and g.locations[h.location].has_active_threat():
					g._add_steps([_discard_one.bind(g, h)])
		"demons_rise":
			var at := g.villain.location
			for id: String in cleared.duplicate():
				var distance := Rules.next_location(g, at, func(l: LocationState) -> bool: return not l.has_active_threat())
				if distance == 0:
					return
				at = (at + distance) % g.locations.size()
				cleared.erase(id)
				_raise(g, id, g.locations[at])


func _raise(g: GameController, id: String, loc: LocationState) -> void:
	for data: Dictionary in g.db.villains[g.villain.id].threats:
		if data.id == id:
			loc.threat = ThreatCard.from_dict(data, g.heroes.size())
			g.log_msg("  %s kehren in %s zurück." % [DEMONS, loc.name])
			g.cue({"kind": "notice", "title": DEMONS, "message": "Rückkehr in " + loc.name})


static func _discard_one(g: GameController, h: HeroState) -> void:
	if not h.ko and not h.hand.is_empty():
		g.ask("Limbo Is My Playground · %s legt 1 Handkarte unter das Deck" % h.name, Kit.hand_options(h), g._discard_card.bind(h), h)
