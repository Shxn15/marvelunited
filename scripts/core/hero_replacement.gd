class_name HeroReplacement
extends RefCounted
## A hero leaves the game for good and another one takes the seat at the start of the player's next
## turn (HeroTurn.start): Final Understanding, Morlun. HeroState.successor says who may come.

## Another Spider-Man (data: "spider_man"), at any location.
const SPIDER_MAN := "spider_man"
## Any hero, at the location where the heroes started.
const ANYONE := "anyone"


static func remove(g: GameController, h: HeroState, successor: String) -> void:
	h.eliminated = true
	h.ko = true
	h.successor = successor
	g.removed_heroes.append(h.id)
	g.crisis_tokens.erase(h)
	g.log_msg("  %s verlässt das Spiel." % h.name)


static func candidates(g: GameController, successor: String) -> Array:
	var foe: Array = g.db.villains[g.villain.id].get("hero_ids", [])
	var options := []
	for id: String in g.db.heroes:
		if id in g.removed_heroes or (g.commander != null and g.commander.helpers.has(id)) or id in foe or g.heroes.any(func(h: HeroState) -> bool: return h.id == id):
			continue
		if successor == SPIDER_MAN and not g.db.heroes[id].get("spider_man", false):
			continue
		options.append({"value":id, "label":g.db.heroes[id].name, "hero_id":id})
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.label.naturalnocasecmp_to(b.label) < 0)
	return options


## True when the seat of `old` is filled first; the turn starts again afterwards.
static func fill(g: GameController, old: HeroState) -> bool:
	if not old.eliminated or old.successor.is_empty():
		return false
	var options := candidates(g, old.successor)
	if options.is_empty():
		return false
	g.ask("Wer kommt für %s?" % old.name, options, _enter.bind(g, old), null, "reinforce")
	return true


static func _enter(id: String, g: GameController, old: HeroState) -> void:
	var h := HeroState.from_dict(g.db.heroes[id], old.index)
	g.challenges.prepare_deck(h)
	h.deck.shuffle(g.rng)
	h.starting_hand_on_top()
	h.tokens = old.tokens
	h.location = g.villain.hero_start
	h.ko = true  # Lies down; the ordinary recovery draws the opening hand.
	g.heroes[h.index] = h
	for tile: Variant in g.challenges.links:
		if g.challenges.links[tile] == old:
			g.challenges.links[tile] = h
	g.log_msg("  %s kommt für %s ins Spiel." % [h.name, old.name])
	if old.successor == SPIDER_MAN:
		var options := []
		for loc: LocationState in g.locations:
			if loc.index != g.villain.behaviour.blocked_location(g):
				options.append({"label":loc.name, "value":loc.index})
		var place := func(i: int) -> void:
			h.location = i
			g._add_steps([g._start_hero_turn])
		g.ask("Wo kommt %s ins Spiel?" % h.name, options, place, h, "location", ChoiceSpots.move())
	else:
		g._add_steps([g._start_hero_turn])
