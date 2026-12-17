extends RefCounted
## Villain tab of the training room: change the villain, life and plot track,
## position, the next master plan, an immediate villain turn, BAM! and missions.

const Kit := preload("res://scripts/view/training/training_kit.gd")
const Overlay := preload("res://scripts/view/training/training_overlay.gd")
const PLAN := Vector2(128, 182)


static func build(room: TrainingRoom, body: VBoxContainer) -> void:
	_identity(room, body)
	_vitals(room, body)
	_position(room, body)
	_master_plan(room, body)
	_missions(room, body)


static func _identity(room: TrainingRoom, body: VBoxContainer) -> void:
	var g := room.game
	var v := g.villain
	var box := Kit.section(body, "SCHURKE")
	var r := Kit.row(box, 16)
	r.add_child(Kit.portrait(v.id, true, 96))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	r.add_child(info)
	info.add_child(Kit.label(v.name.to_upper(), 30, Color("#ffb6a2"), HudSkin.italic))
	var where: String = ("steht in " + g.locations[v.location].name) if v.in_play else "nicht auf dem Brett"
	info.add_child(Kit.label("LEBEN %d/%d" % [v.health, v.max_health], 18, Kit.GOLD))
	info.add_child(Kit.note("%s · %d Masterpläne im Deck" % [where[0].to_upper() + where.substr(1), v.deck.size()]))
	var swap := Kit.button("SCHURKE WECHSELN", "paper", 17)
	swap.tooltip_text = "Anderen Schurken an diesen Tisch holen. Orte, Marker, Helden und Hände bleiben."
	swap.pressed.connect(func(): _pick_villain(room))
	r.add_child(swap)


static func _pick_villain(room: TrainingRoom) -> void:
	var g := room.game
	var entries: Array = []
	var ids: Array = g.db.villains.keys().filter(func(id: String) -> bool: return not g.db.villains[id].get("campaign_only", false))
	ids.sort_custom(func(a: String, b: String) -> bool: return str(g.db.villains[a].name) < str(g.db.villains[b].name))
	for id in ids:
		var d: Dictionary = g.db.villains[id]
		var current: bool = id == g.villain.id
		entries.append({"id": id, "name": str(d.name), "image": TableStyle.selection_portrait_path(id),
			"state": "selected" if current else "", "badge": "AKTUELL" if current else "",
			"group": str(d.get("expansion", "")), "tooltip": str(d.get("description", d.name))})
	Overlay.picker(room.host(), "SCHURKE WECHSELN",
		"Der Tisch bleibt erhalten: Orte, Zivilisten, Handlanger, Helden und ihre Hände. Wo noch eine Bedrohung lag, liegt danach eine zufällige Bedrohung des neuen Schurken.",
		entries, Vector2(142, 182), func(id: String):
			if id != g.villain.id and not g.is_busy():
				room.villain_requested.emit(id))


static func _vitals(room: TrainingRoom, body: VBoxContainer) -> void:
	var g := room.game
	var v := g.villain
	var unlock := Kit.button("ANGREIFBAR MACHEN", "paper", 15)
	unlock.disabled = g.can_damage_villain() and g.villain_damageable
	unlock.tooltip_text = "Als wären zwei Missionen erfüllt: Der Schurke kann Schaden nehmen."
	unlock.pressed.connect(func(): room.send({"kind": "unlock_villain"}))
	var box := Kit.section(body, "LEBEN & LEISTEN", unlock)
	Kit.stepper(box, "Lebenspunkte", "%d/%d" % [v.health, v.max_health], HudSkin.art("life"),
		func(): room.send({"kind": "health_down"}), func(): room.send({"kind": "health_up"}), v.health > 1)
	if v.plot_max > 0:
		Kit.stepper(box, v.plot_name if not v.plot_name.is_empty() else "Schurkenleiste", "%d/%d" % [v.plot_value, v.plot_max],
			HudSkin.art("masterplan"), func(): room.send({"kind": "plot", "delta": -1}),
			func(): room.send({"kind": "plot", "delta": 1}), v.plot_value > 0, v.plot_value < v.plot_max - 1)
	var status := "Kann Schaden nehmen." if g.can_damage_villain() else "Kann noch keinen Schaden nehmen."
	box.add_child(Kit.note(status))


static func _position(room: TrainingRoom, body: VBoxContainer) -> void:
	var g := room.game
	var box := Kit.section(body, "POSITION")
	var chips := Kit.flow(box, 6)
	for loc in g.locations:
		var b := Kit.chip(loc.name, g.villain_at(loc.index))
		var target: int = loc.index
		b.pressed.connect(func(): room.send({"kind": "move_villain", "location": target}))
		chips.add_child(b)


static func _master_plan(room: TrainingRoom, body: VBoxContainer) -> void:
	var g := room.game
	var v := g.villain
	var box := Kit.section(body, "MASTERPLAN · NÄCHSTE KARTE WÄHLEN")
	box.add_child(Kit.note("Eine Karte anklicken: Sie liegt danach oben auf dem Masterplan-Deck (fehlt sie dort, kommt eine Kopie dazu)."))
	var grid := Kit.flow(box, 8)
	var defs: Array = []
	for entry in g.db.villains[v.id].get("master_plan", []):
		if not defs.any(func(e: Dictionary) -> bool: return e.get("id") == entry.get("id")):
			defs.append(entry)
	var top: String = v.deck.cards[0].id if not v.deck.is_empty() else ""
	for entry in defs:
		var id := str(entry.get("id"))
		var copies := v.deck.cards.filter(func(c: MasterPlanCard) -> bool: return c.id == id).size()
		var next := id == top
		var badge := "NÄCHSTE" if next else ("×%d" % copies if copies > 0 else "ABGELEGT")
		var t := Kit.tile(Kit.art_path(str(entry.get("art", ""))), "", PLAN, "selected" if next else "", badge)
		t.tooltip_text = MasterPlanCard.from_dict(entry).describe()
		t.pressed.connect(func(): room.send({"kind": "next_plan", "id": id}))
		grid.add_child(t)
	var r := Kit.row(box, 8)
	var turn := Kit.button("SCHURKENZUG JETZT", "primary", 17)
	turn.tooltip_text = "Der Schurke spielt sofort die oberste Masterplan-Karte. Danach geht der Heldenzug weiter."
	turn.disabled = v.deck.is_empty()
	turn.pressed.connect(func(): room.send({"kind": "villain_turn"}))
	r.add_child(turn)
	var bam := Kit.button("BAM! AUSLÖSEN", "paper", 17)
	bam.pressed.connect(func(): room.send({"kind": "bam"}))
	r.add_child(bam)


static func _missions(room: TrainingRoom, body: VBoxContainer) -> void:
	var g := room.game
	if g.missions.is_empty():
		return
	var box := Kit.section(body, "MISSIONEN · %d ERFÜLLT" % g.missions_completed)
	for i in g.missions.size():
		var m: Dictionary = g.missions[i]
		var picture: Texture2D = HudDisplay.MISSION_ICONS.get(str(m.counter), null)
		var number := i
		var text := "%d/%d" % [m.progress, m.slots] if not m.complete else "ERFÜLLT"
		Kit.stepper(box, str(m.name), text, picture,
			func(): room.send({"kind": "mission", "mission": number, "delta": -1}),
			func(): room.send({"kind": "mission", "mission": number, "delta": 1}), int(m.progress) > 0, not m.complete)
	box.add_child(Kit.note("Die Belohnung einer Mission (z. B. Schurke angreifbar) gibt es wie im Spiel beim Erfüllen."))
