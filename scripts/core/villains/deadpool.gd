extends VillainBehaviour
## A score attack. Regeneration is immediate, before MissionRules checks for zero.
## Choices at the table are journaled like all other player decisions.
var reader := -1
var fallen: Array = []


func setup(g: GameController, _threats: Array, _start: int) -> void:
	g.villain_interval = 2
	g.villain_damageable = true
	g.score = {"clears":0, "jackpots":0, "eliminated":0, "heals":0}


func choose_move(g: GameController, card: MasterPlanCard) -> bool:
	if card.movement not in ["survey", "fewest"]:
		return false
	var options := []
	var minimum := 999
	for h: HeroState in g.heroes:
		if not h.eliminated:
			minimum = mini(minimum, h.hand.size())
	for h: HeroState in g.heroes:
		if h.eliminated or (card.movement == "fewest" and h.hand.size() != minimum):
			continue
		options.append({"value":h, "label":h.name + " · " + g.locations[h.location].name, "hero_id":h.id})
	var choose := func(h: HeroState) -> void:
		reader = h.index
		g.log_msg("  %s → %s" % [card.movement_text, h.name])
		g._arrive(h.location, posmod(h.location - g.villain.location, g.locations.size()), 1, h.name)
	if options.is_empty():
		g._arrive(g.villain.location, 0, 1, "Keine Helden im Spiel")
	else:
		g.ask(card.movement_text, options, choose, null, "hero", ChoiceSpots.harm("%s kommt hierher" % g.villain.name))
	return true


func bam_targets(g: GameController) -> Array:
	return g.VillainRules.present(g, g.villain.location)


func effect(g: GameController, key: String, _ctx: Dictionary) -> void:
	if key == "reader":
		if reader < 0:
			return
		var h: HeroState = g.heroes[reader]
		h.tokens[Sym.MOVE] += 1
		var left: HeroState = g.heroes[(reader + 1) % g.heroes.size()]
		g.log_msg("  %s erhält 1 Bewegungsmarker." % h.name)
		g._add_steps([g.damage_hero.bind(left, 1)])
		reader = -1
	elif key == "bam":
		for h: HeroState in g.VillainRules.present(g, g.villain.location):
			g._add_steps([_ouch.bind(g, h)])


func _ouch(g: GameController, h: HeroState) -> void:
	if h.ko:
		return
	var respond := func(damage: int) -> void:
		g.log_msg("  %s · %s" % [h.name, "AUA!" if damage == 2 else "Kein Mucks."])
		g._add_steps([g.damage_hero.bind(h, damage)])
	g.ask("%s · Hast du „Aua!“ gerufen?" % h.name,
		[{"label":"AUA!   ·   2 Schaden", "value":2}, {"label":"Kein Ton   ·   3 Schaden", "value":3}], respond, h, "ouch")


func on_villain_damaged(g: GameController, _amount: int) -> void:
	if g.villain.health > 0:
		return
	g.villain.health = g.villain.max_health
	g.villain_delay += 1
	g.score.heals += 1
	g.log_msg("  Deadpool regeneriert sich vollständig. Sein nächster Zug kommt 1 Karte später.")
	g.cue({"kind":"regenerate", "location":g.villain.location, "count":g.score.heals})


func on_knock_out(g: GameController, h: HeroState) -> bool:
	if not h.eliminated:
		h.eliminated = true
		fallen.append(h.id)
		g.score.eliminated += 1
		g.crisis_tokens.erase(h)
		g.log_msg("  %s scheidet aus. −10 Punkte." % h.name)
	return true


## A new character takes the same seat. The retired hero remains the owner of
## their historical cards, not the new recruit.
func replace_eliminated(g: GameController, old: HeroState) -> bool:
	var options := []
	for id: String in g.db.heroes:
		if id in fallen or g.heroes.any(func(h): return h.id == id):
			continue
		options.append({"value":id, "label":g.db.heroes[id].name, "hero_id":id})
	options.sort_custom(func(a, b): return a.label.naturalnocasecmp_to(b.label) < 0)
	if options.is_empty():
		g.finish_score("Keine Ersatzhelden mehr verfügbar.")
		return true
	var recruit := func(id: String) -> void:
		var h := HeroState.from_dict(g.db.heroes[id], old.index)
		g.challenges.prepare_deck(h)
		h.deck.shuffle(g.rng)
		h.starting_hand_on_top()
		h.draw_cards(int(g.scenario.get("starting_hand", 3)))
		h.location = old.location
		g.heroes[h.index] = h
		for tile in g.challenges.links:
			if g.challenges.links[tile] == old:
				g.challenges.links[tile] = h
		g.log_msg("  %s springt für %s ein." % [h.name, old.name])
		g._add_steps([g._start_hero_turn])
	g.ask("Wer springt für %s ein?" % old.name, options, recruit, null, "reinforce")
	return true


func reward_override(_g: GameController, number: int) -> String:
	if number == 1:
		return "Deadpool steht bereits unter Druck."
	if number == 2:
		return "Deadpool ist schon verwundbar."
	return ""
