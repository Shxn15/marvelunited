extends RefCounted
## Training room dialog: pick hero, location, card and threat, then run a
## GameController.training_command. Undo is requested through Hud.training_undo_requested.


static func open(hud: Hud) -> void:
	var game: GameController = hud.game
	if not game.training_mode():
		return
	var dialog := AcceptDialog.new()
	dialog.title = "TRAININGSRAUM"
	hud.add_child(dialog)
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(590, 0)
	dialog.add_child(root)
	var status := Label.new()
	status.text = "Laufende Effekte und Entscheidungen zuerst abschließen." if game.is_busy() else "Karte und Ziel frei auswählen. Alle Regeln bleiben aktiv."
	root.add_child(status)
	var hero := OptionButton.new()
	for h in game.heroes:
		hero.add_item(h.name)
	hero.select(game.current_hero)
	root.add_child(hero)
	var loc := OptionButton.new()
	for l in game.locations:
		loc.add_item(l.name)
	loc.select(game.active_hero().location)
	root.add_child(loc)
	var card := OptionButton.new()
	root.add_child(card)
	var fill_cards := func(index: int):
		card.clear()
		var h: HeroState = game.heroes[index]
		var fresh := HeroState.from_dict(game.db.heroes[h.id], index)
		for c in fresh.deck.cards:
			card.add_item(c.name + (" · Spezialfähigkeit" if c.has_special() else ""))
		card.select(0)
	hero.item_selected.connect(fill_cards)
	fill_cards.call(game.current_hero)
	var threat := OptionButton.new()
	for t in game.db.villains[game.villain.id].get("threats", []):
		threat.add_item(str(t.name))
	root.add_child(threat)
	var buttons := GridContainer.new()
	buttons.columns = 2
	root.add_child(buttons)
	var actions := [
		["Held aktivieren", "hero"], ["Karte direkt ausspielen", "card"],
		["Held versetzen", "move_hero"], ["Schurke versetzen", "move_villain"],
		["Handlanger +", "add_thug"], ["Handlanger −", "remove_thug"],
		["Zivilist +", "add_civilian"], ["Zivilist −", "remove_civilian"],
		["Joker-Marker +", "wild"], ["Aktionsmarker löschen", "clear_tokens"],
		["Schurken-LP +", "health_up"], ["Schurken-LP −", "health_down"],
		["Bedrohung platzieren", "threat"], ["Bedrohung entfernen", "clear_threat"],
		["Schurke angreifbar", "unlock_villain"], ["Spezial erneut freigeben", "repeat_special"],
		["BAM! auslösen", "bam"]
	]
	for entry in actions:
		var b := Button.new()
		b.text = entry[0]
		TableStyle.button_skin(b, "ice", 16)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = game.is_busy()
		buttons.add_child(b)
		var kind: String = entry[1]
		b.pressed.connect(func():
			game.training_command({"kind": kind, "hero": hero.selected, "location": loc.selected, "card": card.selected, "threat": threat.selected})
			dialog.queue_free())
	var undo := Button.new()
	undo.text = "Letzten Schritt rückgängig"
	undo.disabled = game.waiting or game.journal.is_empty()
	root.add_child(undo)
	undo.pressed.connect(func():
		dialog.queue_free()
		hud.training_undo_requested.emit())
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
