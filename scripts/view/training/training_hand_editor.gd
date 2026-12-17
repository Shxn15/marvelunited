extends RefCounted
## Hand editor of the training room. Top: every card of the hero. Bottom: the hand.
## Pick a hand card, then a card above replaces it; without a pick the card is
## added. Copies are allowed (e.g. five times the same card).

const Kit := preload("res://scripts/view/training/training_kit.gd")
const Overlay := preload("res://scripts/view/training/training_overlay.gd")
const TrainingTable := preload("res://scripts/core/training_table.gd")
const CATALOG := Vector2(150, 212)
const HAND := Vector2(118, 167)
const MAX_HAND := 12


static func open(room: TrainingRoom, hero_index: int, selected: int) -> void:
	var g := room.game
	var h: HeroState = g.heroes[hero_index]
	var w := Overlay.window(room.host(), "KARTENHAND · " + h.name.to_upper(), Vector2(1260, 900))
	var editor := Editor.new()
	editor.room = room
	editor.hero_index = hero_index
	editor.selected = selected
	editor.body = w.body
	editor.catalog = TrainingTable.card_catalog(g, h.id)
	w.root.set_meta("editor", editor)
	w.root.tree_exited.connect(func(): editor.body = null)
	editor.render()


class Editor extends RefCounted:
	var room: TrainingRoom
	var hero_index := 0
	var selected := -1
	var body: VBoxContainer
	var catalog: Array = []
	var _cards: Dictionary = {}

	func hero() -> HeroState:
		return room.game.heroes[hero_index]

	func ids() -> Array:
		return hero().hand.map(func(c: HeroCard) -> String: return c.id)

	func render() -> void:
		if body == null or not is_instance_valid(body):
			return
		for child in body.get_children():
			body.remove_child(child)
			child.queue_free()
		var h := hero()
		if selected >= h.hand.size():
			selected = -1
		var hint := "Unten eine Handkarte wählen, dann oben eine Karte anklicken: sie wird ersetzt. Ohne Auswahl wird die Karte hinzugefügt. Doppelte Karten sind erlaubt."
		body.add_child(Kit.note(hint, 16))
		var top := Kit.section(body, "ALLE KARTEN VON " + h.name.to_upper())
		top.size_flags_vertical = Control.SIZE_EXPAND_FILL
		(top.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
		var scroll := Kit.scroll(top)
		var grid := HFlowContainer.new()
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(grid)
		var hand_ids := ids()
		for entry in catalog:
			var id := str(entry.get("id"))
			var copies := hand_ids.count(id)
			var t := Kit.tile(_front(entry), "", CATALOG, "", "×%d" % copies if copies > 0 else "")
			t.tooltip_text = _describe(entry) + ("\n\nErsetzt die gewählte Handkarte." if selected >= 0 else "\n\nWird der Hand hinzugefügt.")
			t.pressed.connect(func(): pick(id))
			grid.add_child(t)
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 8)
		var minus := Kit.square("−")
		minus.disabled = h.hand.is_empty()
		minus.tooltip_text = "Gewählte (sonst letzte) Handkarte entfernen"
		minus.pressed.connect(remove)
		actions.add_child(minus)
		var count := Kit.label(str(h.hand.size()), 26, Kit.PAPER, HudSkin.count_font)
		count.custom_minimum_size.x = 44
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		actions.add_child(count)
		var plus := Kit.square("+")
		plus.disabled = h.hand.size() >= MAX_HAND
		plus.tooltip_text = "Eine Karte hinzufügen (oberste Karte des Decks)"
		plus.pressed.connect(add)
		actions.add_child(plus)
		var bottom := Kit.section(body, "HAND · %d KARTEN" % h.hand.size(), actions)
		var row := Kit.flow(bottom, 8)
		row.custom_minimum_size.y = HAND.y
		for i in h.hand.size():
			var card: HeroCard = h.hand[i]
			var t := Kit.tile(ActionArt.front(card), "", HAND, "selected" if i == selected else "", "GEWÄHLT" if i == selected else "")
			t.tooltip_text = card.describe() + "\n\nKlicken zum Auswählen, nochmal klicken zum Abwählen."
			var slot := i
			t.pressed.connect(func(): choose(slot))
			row.add_child(t)
		if h.hand.is_empty():
			bottom.add_child(Kit.note("Die Hand ist leer. Oben eine Karte anklicken oder + drücken."))

	func _front(entry: Dictionary) -> Texture2D:
		if not _cards.has(entry.id):
			_cards[entry.id] = ActionArt.front(HeroCard.from_dict(entry, hero().id))
		return _cards[entry.id]

	func _describe(entry: Dictionary) -> String:
		return HeroCard.from_dict(entry, hero().id).describe()

	func choose(slot: int) -> void:
		selected = -1 if selected == slot else slot
		render()

	func pick(id: String) -> void:
		var list := ids()
		if selected >= 0 and selected < list.size():
			list[selected] = id
			# Next slot, so a whole hand fills with a few clicks.
			selected = selected + 1 if selected + 1 < list.size() else -1
		elif list.size() < MAX_HAND:
			list.append(id)
		else:
			return
		apply(list)

	func add() -> void:
		var list := ids()
		var h := hero()
		list.append(str(h.deck.cards[0].id) if not h.deck.is_empty() else str(catalog[0].get("id")))
		selected = -1
		apply(list)

	func remove() -> void:
		var list := ids()
		if list.is_empty():
			return
		list.remove_at(selected if selected >= 0 else list.size() - 1)
		selected = -1
		apply(list)

	func apply(list: Array) -> void:
		room.send({"kind": "set_hand", "hero": hero_index, "cards": list})
		render()
