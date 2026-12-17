extends RefCounted
## Board tab of the training room: a 2D map of the ring. A click on a slot opens
## its window: change the location, set or remove a threat, add or remove
## civilians and thugs and move figures there.

const Kit := preload("res://scripts/view/training/training_kit.gd")
const Overlay := preload("res://scripts/view/training/training_overlay.gd")
const SLOT := Vector2(204, 128)
const MAP := Vector2(620, 470)


static func build(room: TrainingRoom, body: VBoxContainer) -> void:
	var g := room.game
	var box := Kit.section(body, "SPIELBRETT · IM UHRZEIGERSINN")
	box.add_child(Kit.note("Einen Ort anklicken: Ort tauschen, Bedrohung wählen, Zivilisten und Handlanger ändern."))
	var map := Control.new()
	map.custom_minimum_size = MAP
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(map)
	var centre := Kit.label("↻", 64, Color(Kit.SKY, 0.35))
	centre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	centre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	map.add_child(centre)
	var slots: Array = []
	for loc in g.locations:
		var s := _slot(room, loc)
		map.add_child(s)
		slots.append(s)
	var place := func():
		var n := slots.size()
		var mid := map.size * 0.5
		var radius := Vector2(maxf(map.size.x * 0.5 - SLOT.x * 0.5 - 4, 120), MAP.y * 0.5 - SLOT.y * 0.5 - 6)
		centre.position = mid - Vector2(50, 50)
		centre.size = Vector2(100, 100)
		for i in n:
			var a := TAU * (float(i) + 0.5) / float(n)
			var p := mid + Vector2(sin(a), -cos(a)) * radius
			(slots[i] as Control).position = (p - SLOT * 0.5).floor()
	map.resized.connect(place)
	place.call_deferred()
	_summary(room, body)


## One location on the map: art, name, threat ribbon, markers and figures.
static func _slot(room: TrainingRoom, loc: LocationState) -> Button:
	var g := room.game
	var t := Kit.tile(Kit.location_art(g.db.locations.get(loc.id, {})), loc.name.to_upper(), SLOT)
	t.size = SLOT
	t.tooltip_text = "%s\nKlicken zum Bearbeiten" % loc.name
	var ribbon := PanelContainer.new()
	var threat := loc.has_active_threat()
	var hidden := loc.hidden_threat != null
	ribbon.add_theme_stylebox_override("panel", TableStyle.panel(Color("#9b1f2a" if threat else ("#5b3a8a" if hidden else "#1f6b45"), 0.92), 3, 4))
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.position = Vector2(6, 6)
	var text := loc.threat.name if threat else ("VERDECKT" if hidden else "FREI")
	ribbon.add_child(Kit.label(text.to_upper(), TableStyle.fit(text.to_upper(), HudSkin.heading, 14, SLOT.x - 24), Kit.PAPER))
	t.add_child(ribbon)
	var marks := HBoxContainer.new()
	marks.add_theme_constant_override("separation", 2)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.position = Vector2(6, SLOT.y - 58)
	for i in loc.slots:
		var token: String = loc.tokens[i] if i < loc.tokens.size() else ""
		var dot := Kit.icon(LocationView.TOKENS[token] if not token.is_empty() else HudSkin.art("check_off_normal"), 22)
		if token.is_empty():
			dot.modulate = Color(1, 1, 1, 0.45)
		marks.add_child(dot)
	t.add_child(marks)
	var figures := HBoxContainer.new()
	figures.add_theme_constant_override("separation", -8)
	figures.mouse_filter = Control.MOUSE_FILTER_IGNORE
	figures.position = Vector2(SLOT.x - 100, 32)
	figures.size = Vector2(94, 40)
	figures.alignment = BoxContainer.ALIGNMENT_END
	for h in g.heroes:
		if h.location == loc.index:
			figures.add_child(Kit.portrait(h.id, h.warm_frame, 40))
	if g.villain_at(loc.index):
		figures.add_child(Kit.portrait(g.villain.id, true, 40))
	t.add_child(figures)
	var slot: int = loc.index
	t.pressed.connect(func(): open_location(room, slot))
	return t


static func _summary(room: TrainingRoom, body: VBoxContainer) -> void:
	var g := room.game
	var civilians := 0
	var thugs := 0
	var threats := 0
	for loc in g.locations:
		civilians += loc.count(Sym.CIVILIAN)
		thugs += loc.count(Sym.THUG)
		threats += 1 if loc.has_active_threat() else 0
	var box := Kit.section(body, "ÜBERSICHT")
	var r := Kit.row(box, 18)
	for pair in [[LocationView.TOKENS[Sym.CIVILIAN], "%d Zivilisten" % civilians],
			[LocationView.TOKENS[Sym.THUG], "%d Handlanger" % thugs],
			[HudDisplay.MISSION_ICONS["threat"], "%d Bedrohungen" % threats]]:
		r.add_child(Kit.icon(pair[0], 30))
		r.add_child(Kit.label(pair[1], 18))


# ---------------------------------------------------------------- slot window

static func open_location(room: TrainingRoom, slot: int) -> void:
	var g := room.game
	if slot < 0 or slot >= g.locations.size():
		return
	room.overlay = {"kind": "location", "slot": slot}
	var loc: LocationState = g.locations[slot]
	var w := Overlay.window(room.host(), "ORT %d · %s" % [slot + 1, loc.name.to_upper()], Vector2(1300, 860))
	w.root.tree_exiting.connect(func():
		if room.overlay.get("slot", -1) == slot:
			room.overlay = {})
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 16)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	w.body.add_child(split)
	_gallery(room, split, loc)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 420
	side.add_theme_constant_override("separation", 10)
	split.add_child(side)
	var render := func(): _details(room, side, slot)
	render.call()
	g.changed.connect(render)
	w.root.tree_exiting.connect(func(): g.changed.disconnect(render))


static func _gallery(room: TrainingRoom, parent: Control, loc: LocationState) -> void:
	var g := room.game
	var box := Kit.section(parent, "ORT TAUSCHEN")
	(box.get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var search := Overlay.search_box(box, "Ort suchen …")
	box.add_child(Kit.note("Marker, Bedrohung und Figuren bleiben auf dem Platz. Das Brett wird danach neu aufgebaut."))
	var scroll := Kit.scroll(box)
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	var used: Array = g.locations.map(func(l: LocationState) -> String: return l.id)
	var ids: Array = g.db.locations.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return str(g.db.locations[a].get("name", a)) < str(g.db.locations[b].get("name", b)))
	var tiles: Array = []
	for id in ids:
		var entry: Dictionary = g.db.locations[id]
		var state := "selected" if id == loc.id else ("locked" if used.has(id) else "")
		var badge := "HIER" if id == loc.id else ("AUF DEM BRETT" if used.has(id) else "")
		var t := Kit.tile(Kit.location_art(entry), str(entry.get("name", id)), Vector2(176, 132), state, badge)
		t.tooltip_text = "%s · %d Plätze\n%s" % [entry.get("name", id), int(entry.get("slots", 4)), str(entry.get("end_of_turn", {}).get("text", ""))]
		var target: String = id
		if state.is_empty():
			t.pressed.connect(func(): room.send({"kind": "set_location", "location": loc.index, "id": target}))
		grid.add_child(t)
		tiles.append([t, (str(entry.get("name", id)) + " " + str(entry.get("expansion", "Grundspiel"))).to_lower()])
	search.text_changed.connect(func(text: String):
		var query := text.strip_edges().to_lower()
		for pair in tiles:
			(pair[0] as Control).visible = query.is_empty() or query in str(pair[1]))


static func _details(room: TrainingRoom, side: VBoxContainer, slot: int) -> void:
	if not is_instance_valid(side):
		return
	for child in side.get_children():
		side.remove_child(child)
		child.queue_free()
	var g := room.game
	var loc: LocationState = g.locations[slot]
	_threats(room, side, loc)
	var tokens := Kit.section(side, "MARKER · %d/%d PLÄTZE" % [loc.tokens.size(), loc.slots])
	var free := loc.free_slots() > 0
	Kit.stepper(tokens, "Zivilisten", str(loc.count(Sym.CIVILIAN)), LocationView.TOKENS[Sym.CIVILIAN],
		func(): room.send({"kind": "remove_civilian", "location": slot}),
		func(): room.send({"kind": "add_civilian", "location": slot}), loc.count(Sym.CIVILIAN) > 0, free)
	Kit.stepper(tokens, "Handlanger", str(loc.count(Sym.THUG)), LocationView.TOKENS[Sym.THUG],
		func(): room.send({"kind": "remove_thug", "location": slot}),
		func(): room.send({"kind": "add_thug", "location": slot}), loc.count(Sym.THUG) > 0, free)
	var figures := Kit.section(side, "FIGUREN HIERHER")
	var chips := Kit.flow(figures, 6)
	for h in g.heroes:
		var b := Kit.chip(h.name, h.location == slot)
		var hero_index: int = h.index
		b.pressed.connect(func(): room.send({"kind": "move_hero", "hero": hero_index, "location": slot}))
		chips.add_child(b)
	var v := Kit.chip(g.villain.name, g.villain_at(slot))
	v.pressed.connect(func(): room.send({"kind": "move_villain", "location": slot}))
	chips.add_child(v)


static func _threats(room: TrainingRoom, side: VBoxContainer, loc: LocationState) -> void:
	var g := room.game
	var clear := Kit.button("ENTFERNEN", "paper", 15)
	clear.disabled = not loc.has_active_threat() and loc.hidden_threat == null
	clear.pressed.connect(func(): room.send({"kind": "clear_threat", "location": loc.index}))
	var box := Kit.section(side, "BEDROHUNG", clear)
	if loc.has_active_threat():
		box.add_child(Kit.label(loc.threat.name, 20, Kit.RUBY))
		box.add_child(Kit.note("%s · %s" % [loc.threat.trigger_text(), loc.threat.progress_text()]))
	elif loc.hidden_threat != null:
		box.add_child(Kit.note("Verdeckt: " + loc.hidden_threat.name))
	else:
		box.add_child(Kit.note("Keine Bedrohung. Der Zugende-Effekt ist frei: " + loc.end_of_turn_text))
	box.add_child(Kit.label("SCHURKEN-BEDROHUNG SETZEN", 15, Kit.DIM))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 220
	HudSkin.scrollbar(scroll.get_v_scroll_bar())
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 5)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var defs: Array = g.db.villains[g.villain.id].get("threats", [])
	for n in defs.size():
		var d: Dictionary = defs[n]
		var current := loc.has_active_threat() and loc.threat.id == str(d.get("id", ""))
		var label := str(d.get("name", "?")) + ("  · SCHERGE" if d.get("henchman", false) else "")
		var b := Kit.chip(label, current, 15)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = str(d.get("text", ""))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var number := n
		b.pressed.connect(func(): room.send({"kind": "threat", "location": loc.index, "threat": number}))
		list.add_child(b)
	if defs.is_empty():
		list.add_child(Kit.note("Dieser Schurke hat keine Bedrohungskarten."))
