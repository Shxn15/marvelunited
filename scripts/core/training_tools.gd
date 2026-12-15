class_name TrainingTools
extends RefCounted
## Training room commands: set up board situations on demand during a training match.


static func training_command(g: GameController, command: Dictionary) -> void:
	if not g.training_mode() or g.is_busy():
		return
	g.journal.append({"training": command.duplicate(true)})
	g._exec_step(g._do_training.bind(command))
	g.process()


static func _do_training(g: GameController, command: Dictionary) -> void:
	var idx := clampi(int(command.get("hero", g.current_hero)), 0, g.heroes.size() - 1)
	var pos := clampi(int(command.get("location", 0)), 0, g.locations.size() - 1)
	var hero: HeroState = g.heroes[idx]
	var loc: LocationState = g.locations[pos]
	var kind := str(command.get("kind", ""))
	if g.six and kind in ["move_villain", "health_up", "health_down", "unlock_villain", "bam"]:
		var options := []
		for m in g.six.members.values():
			if m.health > 0:
				options.append({"label":m.name, "value":m.id})
		var select := func(id: String):
			var m: SixEncounter.Member = g.six.members[id]
			match kind:
				"move_villain":
					m.location = pos
					g.six.update_locations(g)
				"health_up": m.health += 1
				"health_down": m.health = maxi(1, m.health-1)
				"unlock_villain": m.covered.fill(true)
				"bam": g.six._bam(g, m, {})
		g.ask("Training · Schurken wählen", options, select)
		return
	match kind:
		"hero":
			g.current_hero = idx
			hero.ko = false
			g.turn = {}
			g.phase = GameController.Phase.HERO_PLAY
			if hero.hand.is_empty():
				var fresh := HeroState.from_dict(g.db.heroes[hero.id], idx)
				hero.deck = fresh.deck
				hero.draw_cards(3)
			g.turn_started.emit(hero.id, hero.name)
		"card":
			var fresh := HeroState.from_dict(g.db.heroes[hero.id], idx)
			var card_index := int(command.get("card", -1))
			if card_index < 0 or card_index >= fresh.deck.size():
				return
			var card: HeroCard = fresh.deck.cards[card_index]
			var hand_idx := _training_card_index(g, hero.hand, card.id)
			if hand_idx < 0:
				var deck_idx := _training_card_index(g, hero.deck.cards, card.id)
				hero.hand.append(hero.deck.cards.pop_at(deck_idx) if deck_idx >= 0 else card)
				hand_idx = hero.hand.size() - 1
			g.current_hero = idx
			hero.ko = false
			g.turn = {}
			g.phase = GameController.Phase.HERO_PLAY
			g._play_card(hand_idx)
		"move_hero":
			hero.location = pos
		"move_villain":
			g.villain.in_play = true
			g.villain.location = pos
		"add_thug":
			loc.add_token(Sym.THUG)
		"add_civilian":
			loc.add_token(Sym.CIVILIAN)
		"remove_thug":
			loc.remove_token(Sym.THUG)
		"remove_civilian":
			loc.remove_token(Sym.CIVILIAN)
		"wild":
			hero.tokens[Sym.WILD] = int(hero.tokens.get(Sym.WILD, 0)) + 1
		"clear_tokens":
			for key in hero.tokens:
				hero.tokens[key] = 0
		"health_up":
			g.villain.health = mini(g.villain.health + 1, g.villain.max_health)
		"health_down":
			g.villain.health = maxi(g.villain.health - 1, 1)
		"threat":
			var definitions: Array = g.db.villains[g.villain.id].get("threats", [])
			var n := int(command.get("threat", -1))
			if n >= 0 and n < definitions.size():
				if loc.threat != null:
					g.crisis_tokens.erase(loc.threat)
				loc.hidden_threat = null
				loc.threat = ThreatCard.from_dict(definitions[n])
		"clear_threat":
			loc.hidden_threat = null
			if loc.threat != null:
				g.crisis_tokens.erase(loc.threat)
				loc.threat.cleared = true
		"unlock_villain":
			g.villain_damageable = true
		"repeat_special":
			if g.phase == GameController.Phase.HERO_ACTIONS and not g.turn.is_empty() and g.turn.card.has_special():
				g.turn.special_used = false
		"bam":
			if g.villain.in_play or not g.villain.behaviour.bam_while_absent(g):
				g.trigger_bam(true)
	g.log_msg("[color=#9edbff]Training: %s · %s[/color]" % [kind, loc.name])


static func _training_card_index(g: GameController, cards: Array, id: String) -> int:
	for i in cards.size():
		if cards[i].id == id:
			return i
	return -1
