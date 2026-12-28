extends VillainBehaviour
## Anti-Venom feeds on lost special effects: each hero card with one that is discarded or turned face
## down raises his track (data: plot). Symbiote Mutation brings cleared threats back.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")

## Ids of his cleared threats.
var cleared: Array = []


func on_card_discarded(g: GameController, card: HeroCard) -> void:
	if card.has_special():
		g.advance_plot(1)


func on_card_turned(g: GameController, card: HeroCard) -> void:
	if card.has_special():
		g.advance_plot(1)


func on_threat_cleared(_g: GameController, threat: ThreatCard) -> void:
	cleared.append(threat.id)


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	match key:
		"bam", "overflow":
			var steps := []
			for h: HeroState in Rules.present(g, int(ctx.get("location", g.villain.location))):
				steps.append(_purge.bind(g, h))
			g._add_steps(steps)
		"cleansing":
			var options := []
			for h: HeroState in Rules.present(g, g.villain.location):
				if not _specials(h).is_empty():
					options.append({"label":h.name, "value":h})
			g.ask("Cleansing · Wer legt 1 Karte mit Spezialeffekt ab?", options, _give_up.bind(g), null, "hero", ChoiceSpots.harm())
		"mutation":
			_mutate(g)


static func _specials(h: HeroState) -> Array:
	return Kit.hand_options(h).filter(func(o: Dictionary) -> bool: return o.card.has_special())


## A hand card with a special effect; without one 1 damage and one in the storyline.
static func _purge(g: GameController, h: HeroState) -> void:
	if h.ko or Rules.bam_shielded(g, h):
		return
	if _specials(h).is_empty():
		g._add_steps([g.damage_hero.bind(h, 1), _turn_down.bind(g, h)])
	else:
		_give_up(h, g)


static func _give_up(h: HeroState, g: GameController) -> void:
	g.ask("%s legt 1 Karte mit Spezialeffekt ab" % h.name, _specials(h), g._discard_card.bind(h), h, "discard")


static func _turn_down(g: GameController, h: HeroState) -> void:
	var options := []
	for i in g.storyline.size():
		var entry: Dictionary = g.storyline[i]
		if entry.get("hero") == h and not entry.get("facedown", false) and entry.card.has_special():
			options.append({"label":"#%d · %s" % [i + 1, entry.card.name], "value":i, "card":entry.card, "details":entry.card.describe()})
	var turn := func(i: int) -> void:
		var entry: Dictionary = g.storyline[i]
		entry.facedown = true
		entry.erase("covered")
		g.log_msg("  %s dreht „%s“ um." % [h.name, entry.card.name])
		g.villain.behaviour.on_card_turned(g, entry.card)
		g.villain.behaviour.on_storyline_flipped(g)
	g.ask("%s dreht 1 Karte mit Spezialeffekt um" % h.name, options, turn, h, "storyline")


func _mutate(g: GameController) -> void:
	if cleared.is_empty():
		g.log_msg("  Noch keine Bedrohung ist beseitigt.")
		return
	for step in g.locations.size():
		var loc: LocationState = g.locations[(g.villain.location + step) % g.locations.size()]
		if loc.has_active_threat() or loc.hidden_threat != null:
			continue
		var id: String = cleared.pop_at(g.rng.randi_range(0, cleared.size() - 1))
		for data: Dictionary in g.db.villains[g.villain.id].threats:
			if data.id == id:
				loc.threat = ThreatCard.from_dict(data, g.heroes.size())
		g.log_msg("  Symbiote Mutation · %s ist zurück in %s." % [loc.threat.name, loc.name])
		g.cue({"kind":"notice", "title":loc.threat.name, "location":loc.index, "message":"Zurück in " + loc.name})
		return
