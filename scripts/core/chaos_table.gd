extends RefCounted
## Table questions use the same choice journal as hand cards. No microphone,
## personal profile, timer or random substitute for an answer is required.
const YES := [{"label":"Ja","value":true},{"label":"Nein","value":false}]


static func play(g: GameController, key: String, who: HeroState) -> void:
	var players: Array = g.chaos.heroes(g)
	match key:
		"dice":
			_roll(g, players)
		"party", "comedy":
			var event := "auf einer Poolparty" if key == "party" else "bei einer Comedyshow"
			var present := []
			for h: HeroState in players:
				g._add_steps([_attended.bind(g, h, event, present)])
			g._add_steps([_last.bind(g, event, present)])
		"comic":
			g.ask("Wer hat zuletzt einen Comic gelesen?", _options(players),
				func(h: HeroState): _comic(g, h), who, "hero")
		"pets":
			for h: HeroState in players:
				g._add_steps([_pet.bind(g, h, [])])
		"parents", "alumni":
			for h: HeroState in players:
				g._add_steps([_question.bind(g, h, key)])
		"lady":
			for actor in players + g.chaos.foes(g):
				g._add_steps([_cast.bind(g, actor)])
		"zombies":
			var novices := []
			for h: HeroState in players:
				g._add_steps([_zombie.bind(g, h, novices)])
			g._add_steps([_all_played.bind(g, novices)])
		"flick":
			choose_hit(g, who, true)
		"catch":
			var players_left := players.filter(func(h): return h != who)
			g.ask("Wem wirfst du den Joker zu?", _options(players_left),
				func(h: HeroState): _catch(g, h), who, "hero")
		_:
			push_error("Unbekannte Chaoskarte: " + key)


static func _options(players: Array) -> Array:
	var choices := []
	for h: HeroState in players:
		choices.append({"label":h.name, "value":h, "hero_id":h.id})
	return choices


static func _roll(g: GameController, players: Array) -> void:
	if players.is_empty():
		return
	var rolls := []
	var labels := PackedStringArray()
	for h: HeroState in players:
		var result := g.rng.randi_range(1, 6)
		rolls.append(result)
		labels.append("%s  %d" % [h.name, result])
	var high := []
	var low := []
	for i in rolls.size():
		if rolls[i] == rolls.max():
			high.append(players[i])
		if rolls[i] == rolls.min():
			low.append(players[i])
	var text := "   ·   ".join(labels)
	g.log_msg("  Saving Throw · " + text)
	g.cue({"kind":"notice", "title":"Saving Throw", "message":text})
	g._add_steps([_winner.bind(g, high), _loser.bind(g, low)])


static func _winner(g: GameController, players: Array) -> void:
	g.ask("Gleichstand beim höchsten Wurf · Wer zieht 1 Karte?", _options(players),
		func(h: HeroState): h.draw_cards(1), null, "hero")


static func _loser(g: GameController, players: Array) -> void:
	g.ask("Gleichstand beim niedrigsten Wurf · Wer erleidet 1 Schaden?", _options(players),
		func(h: HeroState): g.damage_hero(h, 1), null, "hero", ChoiceSpots.harm())


static func _attended(g: GameController, h: HeroState, event: String, present: Array) -> void:
	var check := func(yes: bool) -> void:
		if yes:
			present.append(h)
		else:
			g.damage_hero(h, 1)
	g.ask("%s · Warst du schon mal %s?" % [h.name, event], YES, check, h)


static func _last(g: GameController, event: String, present: Array) -> void:
	g.ask("Wer war zuletzt %s?" % event, _options(present),
		func(h: HeroState): h.draw_cards(1), null, "hero")


static func _comic(g: GameController, h: HeroState) -> void:
	var check := func(yes: bool) -> void:
		if yes:
			h.draw_cards(2)
		else:
			g.damage_hero(h, 1)
	g.ask("%s · War das ein Deadpool-Comic?" % h.name, YES, check, h)


static func _pet(g: GameController, h: HeroState, owned: Array) -> void:
	var choices := []
	for pair in [["Hund · Angriff",Sym.ATTACK],["Katze · Heldentat",Sym.HEROIC],["Pferd · Bewegung",Sym.MOVE],["Anderes Tier · 1 Karte","draw"]]:
		if pair[1] not in owned:
			choices.append({"label":pair[0],"value":pair[1],"picture":ChoiceSpots.CARD if pair[1] == "draw" else pair[1]})
	choices.append({"label":"Kein Haustier · 1 Schaden" if owned.is_empty() else "Fertig", "value":""})
	var pick := func(s: String) -> void:
		if s.is_empty():
			if owned.is_empty():
				g.damage_hero(h, 1)
			return
		owned.append(s)
		if s == "draw":
			h.draw_cards(1)
		else:
			h.tokens[s] += 1
		g._add_steps([_pet.bind(g, h, owned)])
	g.ask("%s · Welche Tiere hast du? Wähle alle passenden." % h.name, choices, pick, h)


static func _question(g: GameController, h: HeroState, key: String) -> void:
	if key == "alumni":
		var member := func(yes: bool) -> void:
			if yes:
				h.draw_cards(1)
			else:
				g.damage_hero(h, 1)
		g.ask("War %s jemals Mitglied der X-Men?" % h.name, YES, member, h)
	else:
		var choices := [{"label":"Nein","value":""}]
		for s in Sym.ACTIONS:
			choices.append({"label":"Ja · " + Sym.label(s),"value":s})
		var take := func(s: String) -> void:
			if not s.is_empty():
				h.tokens[s] += 1
		g.ask("%s · Hast du Kinder unter 10? Wähle ggf. 1 Marker." % h.name, choices, take, h)


static func _cast(g: GameController, actor: Variant) -> void:
	var is_hero := actor is HeroState
	var options := [{"label":"Weiblich · " + ("1 Joker" if is_hero else "1 Leben"),"value":0},
		{"label":"Männlich · 1 Schaden","value":1},{"label":"Andere · Ort wählen","value":2}]
	var select := func(choice: int) -> void:
		if choice == 0:
			if is_hero:
				actor.tokens[Sym.WILD] += 1
			else:
				actor.health += 1
		elif choice == 1:
			if is_hero:
				g.damage_hero(actor, 1)
			else:
				g.chaos.hit_foe(g, actor, 1)
		else:
			var move := func(i: int) -> void:
				if is_hero:
					g.move_hero(actor, i)
				else:
					g.chaos.move_foe(g, actor, i)
			g.VillainRules.choose_place(g, range(g.locations.size()), actor.name + " · Ziel oder aktuellen Ort wählen", move)
	g.ask("Lady Deadpool · Welche Regel gilt für die Figur %s?" % actor.name, options, select)


static func _zombie(g: GameController, h: HeroState, novices: Array) -> void:
	var check := func(yes: bool) -> void:
		if not yes:
			novices.append(h)
			if not h.hand.is_empty():
				for guard: Dictionary in g.effects.guards("discard"):
					if guard.handler.call(g, h, 1):
						return
				LocationEffects._choose_hand(g, h, "Headpool · 1 Karte abwerfen", g._discard_card.bind(h))
	g.ask("%s · Hast du schon mal ein Spiel mit Zombies gespielt?" % h.name, YES, check, h)


static func _all_played(g: GameController, novices: Array) -> void:
	if novices.is_empty():
		for v in g.chaos.foes(g):
			g.chaos.hit_foe(g, v, 1)


static func choose_hit(g: GameController, who: HeroState, flick: bool) -> void:
	var options := []
	if flick:
		options.append({"label":"Verfehlt · 1 Schaden für mich", "value":null})
		options.append_array(_options(g.chaos.heroes(g)))
	for loc: LocationState in g.locations:
		for t: ThreatCard in g.henchmen_at(loc):
			options.append({"label":t.name + " · " + loc.name, "value":t if g.riders else loc, "location":loc.index,
				"target":"rider/" + t.id if g.riders else ChoiceSpots.THREAT})
	for v in g.chaos.foes(g):
		options.append({"label":v.name, "value":v})
	var hit := func(target: Variant) -> void:
		if target == null:
			g.damage_hero(who, 1)
		elif target is HeroState:
			g.damage_hero(target, 2)
		elif target is ThreatCard:
			g.riders.hit(g, target.id, g.riders.pawns[target.id], 2)
		elif target is LocationState:
			HeroEffects._hit(g, target.index, "henchman", 2)
		else:
			g.chaos.hit_foe(g, target, 2)
	g.ask("Welche Figur hat der geschnippte Marker zuerst getroffen?" if flick else "Wer erleidet 2 Schaden?", options, hit, who, "flick" if flick else "option")


static func _catch(g: GameController, h: HeroState) -> void:
	var caught := func(yes: bool) -> void:
		if yes:
			h.tokens[Sym.WILD] += 1
		g.log_msg("  %s · %s" % [h.name, "Joker gefangen!" if yes else "Daneben!"])
	g.ask("%s · Joker in der Luft gefangen?" % h.name, YES, caught, h, "catch_token")
