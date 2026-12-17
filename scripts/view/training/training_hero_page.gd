extends RefCounted
## Hero tab of the training room: swap the hero, edit the hand, move, set markers,
## take the turn and switch K.O.

const Kit := preload("res://scripts/view/training/training_kit.gd")
const Overlay := preload("res://scripts/view/training/training_overlay.gd")
const HandEditor := preload("res://scripts/view/training/training_hand_editor.gd")
const CARD := Vector2(96, 136)


static func build(room: TrainingRoom, body: VBoxContainer, index: int) -> void:
	var g := room.game
	var h: HeroState = g.heroes[index]
	_identity(room, body, h)
	_hand(room, body, h)
	_position(room, body, h)
	_markers(room, body, h)
	_state(room, body, h)


static func _identity(room: TrainingRoom, body: VBoxContainer, h: HeroState) -> void:
	var g := room.game
	var box := Kit.section(body, "HELD")
	var r := Kit.row(box, 16)
	r.add_child(Kit.portrait(h.id, h.warm_frame, 96))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	r.add_child(info)
	info.add_child(Kit.label(h.name.to_upper(), 30, Kit.PAPER, HudSkin.italic))
	var active := h.index == g.current_hero
	var status := "AM ZUG" if active else "WARTET"
	if h.ko:
		status += " · K.O."
	info.add_child(Kit.label(status, 18, Kit.GOLD if active else Kit.DIM))
	info.add_child(Kit.note("Steht in %s · %d Karten im Deck" % [g.locations[h.location].name, h.deck.size()]))
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	r.add_child(buttons)
	var swap := Kit.button("HELD WECHSELN", "paper", 17)
	swap.tooltip_text = "Anderen Helden auf diesen Platz setzen. Position, Marker und Kartenzahl bleiben."
	swap.pressed.connect(func(): _pick_hero(room, h))
	buttons.add_child(swap)
	var turn := Kit.button("JETZT AM ZUG" if not active else "IST AM ZUG", "primary", 17)
	turn.disabled = active and g.phase == GameController.Phase.HERO_PLAY
	turn.tooltip_text = "Diesen Helden sofort an die Reihe nehmen (neuer Zug, Karte wählen)."
	turn.pressed.connect(func(): room.send({"kind": "hero", "hero": h.index}))
	buttons.add_child(turn)
	var loop := Kit.check("Loop: nur dieser Held ist am Zug", g.training_loop_hero == h.index,
		func(on: bool): room.send({"kind": "loop", "hero": h.index, "on": on}), 17)
	loop.tooltip_text = "Nach jedem Zug ist wieder dieser Held dran. Ausschalten stellt die normale Reihenfolge wieder her."
	box.add_child(loop)


static func _pick_hero(room: TrainingRoom, h: HeroState) -> void:
	var g := room.game
	var team: Array = g.heroes.map(func(x: HeroState) -> String: return x.id)
	var entries: Array = []
	var ids: Array = g.db.heroes.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return str(g.db.heroes[a].name) < str(g.db.heroes[b].name))
	for id in ids:
		var d: Dictionary = g.db.heroes[id]
		var state := "selected" if id == h.id else ("locked" if team.has(id) else "")
		entries.append({"id": id, "name": str(d.name), "image": TableStyle.selection_portrait_path(id),
			"state": state, "badge": "AKTUELL" if id == h.id else ("IM TEAM" if team.has(id) else ""),
			"group": str(d.get("expansion", "")), "tooltip": str(d.get("description", d.name))})
	Overlay.picker(room.host(), "HELD WECHSELN · " + h.name.to_upper(),
		"Der neue Held übernimmt Platz, Position und Aktionsmarker. Die Hand behält ihre Kartenzahl und wird aus dem neuen Deck gezogen.",
		entries, Vector2(142, 182), func(id: String):
			if id != h.id:
				room.send({"kind": "swap_hero", "hero": h.index, "id": id}))


static func _hand(room: TrainingRoom, body: VBoxContainer, h: HeroState) -> void:
	var edit := Kit.button("HAND BEARBEITEN", "primary", 16)
	edit.pressed.connect(func(): HandEditor.open(room, h.index, -1))
	var box := Kit.section(body, "KARTENHAND · %d" % h.hand.size(), edit)
	var cards := Kit.flow(box, 8)
	for i in h.hand.size():
		var card: HeroCard = h.hand[i]
		var t := Kit.tile(ActionArt.front(card), "", CARD)
		t.tooltip_text = card.describe() + "\n\nKlicken, um diese Karte zu ersetzen."
		var slot := i
		t.pressed.connect(func(): HandEditor.open(room, h.index, slot))
		cards.add_child(t)
	if h.hand.is_empty():
		box.add_child(Kit.note("Keine Handkarten. Mit HAND BEARBEITEN beliebige Karten geben."))
	var r := Kit.row(box, 8)
	var draw := Kit.button("+ KARTE ZIEHEN", "paper", 16)
	draw.disabled = h.deck.is_empty()
	draw.tooltip_text = "Oberste Karte des Decks auf die Hand nehmen."
	draw.pressed.connect(func(): room.send({"kind": "draw", "hero": h.index}))
	r.add_child(draw)
	r.add_child(Kit.note("Karte anklicken, um sie gezielt zu ersetzen."))


static func _position(room: TrainingRoom, body: VBoxContainer, h: HeroState) -> void:
	var box := Kit.section(body, "POSITION")
	var chips := Kit.flow(box, 6)
	for loc in room.game.locations:
		var b := Kit.chip(loc.name, loc.index == h.location)
		var target: int = loc.index
		b.pressed.connect(func(): room.send({"kind": "move_hero", "hero": h.index, "location": target}))
		chips.add_child(b)


static func _markers(room: TrainingRoom, body: VBoxContainer, h: HeroState) -> void:
	var box := Kit.section(body, "AKTIONSMARKER")
	for symbol in [Sym.MOVE, Sym.ATTACK, Sym.HEROIC, Sym.WILD]:
		var count := int(h.tokens.get(symbol, 0))
		var s: String = symbol
		Kit.stepper(box, Kit.SYMBOL_NAMES[symbol], str(count), HudSkin.art(Kit.STICKERS[symbol]),
			func(): room.send({"kind": "token", "hero": h.index, "symbol": s, "delta": -1}),
			func(): room.send({"kind": "token", "hero": h.index, "symbol": s, "delta": 1}), count > 0)


static func _state(room: TrainingRoom, body: VBoxContainer, h: HeroState) -> void:
	var g := room.game
	var box := Kit.section(body, "ZUSTAND")
	var r := Kit.flow(box, 8)
	var ko := Kit.button("WIEDERBELEBEN" if h.ko else "K.O. SETZEN", "paper", 16)
	ko.tooltip_text = "K.O. wirkt wie im Spiel (Hand unter das Deck, Schurken-Reaktion). Wiederbeleben zieht bei leerer Hand 4 Karten."
	ko.pressed.connect(func(): room.send({"kind": "ko", "hero": h.index}))
	r.add_child(ko)
	var special := Kit.button("SPEZIAL ERNEUT NUTZBAR", "paper", 16)
	special.disabled = not (h.index == g.current_hero and g.phase == GameController.Phase.HERO_ACTIONS \
		and not g.turn.is_empty() and g.turn.card.has_special() and bool(g.turn.get("special_used", false)))
	special.tooltip_text = "Die Spezialfähigkeit der gerade gespielten Karte noch einmal freigeben."
	special.pressed.connect(func(): room.send({"kind": "repeat_special", "hero": h.index}))
	r.add_child(special)
