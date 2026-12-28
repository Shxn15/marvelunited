class_name TrainingTools
extends RefCounted
## Training room commands: set up board situations on demand during a training match.
## Every command is a plain dictionary in the journal, so undo and saved setups
## replay it. Commands that change the board's cast set GameState.training_rebuild.

const TrainingTable := preload("res://scripts/core/training_table.gd")
const LABELS := {
	"hero": "Held ist am Zug", "card": "Karte direkt ausgespielt", "move_hero": "Held versetzt nach",
	"move_villain": "Schurke versetzt nach", "add_thug": "Handlanger + in", "add_civilian": "Zivilist + in",
	"remove_thug": "Handlanger − in", "remove_civilian": "Zivilist − in", "wild": "Joker-Marker +",
	"clear_tokens": "Aktionsmarker gelöscht", "health_up": "Schurken-LP +", "health_down": "Schurken-LP −",
	"threat": "Bedrohung gesetzt in", "clear_threat": "Bedrohung entfernt in", "unlock_villain": "Schurke angreifbar",
	"repeat_special": "Spezialfähigkeit erneut frei", "bam": "BAM! ausgelöst", "draw": "Karte gezogen",
	"ko": "K.O. umgeschaltet", "plot": "Schurkenleiste geändert",
}


static func training_command(g: GameController, command: Dictionary) -> void:
	if not g.training_mode() or g.is_busy():
		return
	g.interrupted.emit()
	g.journal.append({"training": command.duplicate(true)})
	# Only the latest command decides whether the board needs a rebuild.
	g.training_rebuild = false
	# In-turn undo snapshots do not know about table edits.
	g.undo_stack.clear()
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
		"swap_hero":
			TrainingTable.swap_hero(g, idx, str(command.get("id", "")))
			return
		"set_hand":
			TrainingTable.set_hand(g, hero, command.get("cards", []))
			return
		"set_location":
			TrainingTable.set_location(g, pos, str(command.get("id", "")))
			return
		"restore_table":
			TrainingTable.restore(g, command.get("table", {}))
			return
		"next_plan":
			TrainingTable.next_plan(g, str(command.get("id", "")))
			return
		"villain_turn":
			g.log_msg("[color=#9edbff]Training: Schurkenzug ausgelöst.[/color]")
			TrainingTable.villain_turn(g)
			return
		"mission":
			TrainingTable.set_mission(g, int(command.get("mission", -1)), int(command.get("delta", 0)))
			return
		"token":
			TrainingTable.set_tokens(hero, str(command.get("symbol", "")), int(command.get("delta", 0)))
			return
		"villain_turns":
			g.training_villain_turns = bool(command.get("on", false))
			g.hero_cards_since_villain = 0
			g.log_msg("[color=#9edbff]Training: Schurkenzüge %s.[/color]" % ("aktiv" if g.training_villain_turns else "deaktiviert"))
			return
		"loop":
			g.training_loop_hero = idx if bool(command.get("on", false)) else -1
			g.log_msg("[color=#9edbff]Training: %s[/color]" % (("Nur noch %s ist am Zug." % hero.name) if g.training_loop_hero >= 0 else "Normale Zugreihenfolge."))
			return
		"draw":
			hero.draw_cards(1)
		"ko":
			if hero.ko:
				hero.ko = false
				hero.away = false
				if hero.hand.is_empty():
					hero.draw_cards(4)
			else:
				for card in hero.hand:
					hero.deck.put_bottom(card)
				hero.hand.clear()
				g._knock_out(hero)
		"plot":
			var v := g.villain
			v.plot_value = clampi(v.plot_value + int(command.get("delta", 0)), 0, maxi(v.plot_max, 0))
		"hero":
			g.current_hero = idx
			hero.ko = false
			hero.away = false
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
			hero.away = false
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
			g.villain.health += 1
			g.villain.max_health = maxi(g.villain.max_health, g.villain.health)
		"health_down":
			g.villain.health = maxi(g.villain.health - 1, 1)
		"threat":
			var definitions: Array = g.db.villains[g.villain.id].get("threats", [])
			var n := int(command.get("threat", -1))
			if n >= 0 and n < definitions.size():
				if loc.threat != null:
					g.crisis_tokens.erase(loc.threat)
				loc.hidden_threat = null
				loc.threat = ThreatCard.from_dict(definitions[n], g.heroes.size())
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
	var place := " " + loc.name if str(LABELS.get(kind, "")).ends_with(" in") or str(LABELS.get(kind, "")).ends_with(" nach") else ""
	g.log_msg("[color=#9edbff]Training: %s%s[/color]" % [LABELS.get(kind, kind), place])


static func _training_card_index(g: GameController, cards: Array, id: String) -> int:
	for i in cards.size():
		if cards[i].id == id:
			return i
	return -1
