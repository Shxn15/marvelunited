extends Panel
## The same attacks as on the board. The pocket reference opens both sides of
## the printed protocol, or the chosen single-Sentinel challenge.
signal reference_opened

const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
var game: GameController
var dock: ActionDock
var title: Label
var hint: Label
var read: Button
var enlarge: Button
var rows := {}
var reader: Control
var next_phase := false


func build(g: GameController, actions: ActionDock) -> void:
	name = "SentinelTracker"
	game = g
	dock = actions
	add_theme_stylebox_override("panel", HudSkin.panel("panel_dark"))
	set_anchors_preset(PRESET_TOP_RIGHT)
	offset_right = -16
	offset_left = -281
	offset_top = 106
	if g.six:
		offset_top = 568
	elif g.riders or not g.score.is_empty():
		offset_top = 224
	title = HudSkin.label(self,"SENTINELS",Rect2(16,6,236,34),22,TableStyle.GOLD,HudSkin.italic)
	for i in g.sentinels.units.size():
		var unit: VillainCompanion = g.sentinels.units[i]
		var b := Button.new()
		b.name = unit.id
		HudSkin.button(b,"choice",16,HudSkin.INK)
		Layout.place(self,b,Rect2(8,42+52*i,249,50))
		b.pressed.connect(_attack.bind(unit.id))
		var portrait := HudSkin.Portrait.new(unit.art,true)
		b.add_child(portrait)
		portrait.position = Vector2(9,4)
		portrait.scale = Vector2.ONE*0.52
		HudSkin.label(b,unit.name.to_upper(),Rect2(55,2,130,23),17,HudSkin.INK)
		var status := HudSkin.label(b,"",Rect2(55,22,182,23),15,HudSkin.INK,HudSkin.count_font)
		HudSkin.picture(b,HudSkin.art("life"),Rect2(175,4,21,19))
		var hp := HudSkin.label(b,"",Rect2(199,0,43,27),18,HudSkin.INK,HudSkin.count_font)
		rows[unit.id] = {"button":b, "hp":hp, "status":status}
	hint = HudSkin.label(self,"",Rect2(15,0,235,26),17,TableStyle.MUTED,HudSkin.count_font)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	read = Button.new()
	read.name = "Reference"
	HudSkin.button(read,"btn_paper",17,HudSkin.INK)
	Layout.place(self,read,Rect2(12,0,241,42))
	read.pressed.connect(_read)
	enlarge = Button.new()
	enlarge.name = "Dashboard"
	enlarge.text = "DASHBOARD"
	HudSkin.button(enlarge,"btn_paper",15,HudSkin.INK)
	Layout.place(self,enlarge,Rect2(144,5,109,34))
	enlarge.pressed.connect(_read.bind(true))
	refresh()


func _attack(id: String) -> void:
	var offered := game.get_actions().filter(func(a): return a.kind == "attack_companion" and a.id == id)
	if not offered.is_empty():
		dock.show_choices(offered, Sym.ATTACK)


func refresh() -> void:
	var protocol := game.sentinels
	var hunting := game.hunting()
	var challenge := protocol.challenge != 0
	enlarge.visible = hunting
	visible = not challenge or not protocol.living().is_empty()
	var target: VillainCompanion = protocol.targets.get(game.current_hero)
	if game.phase == GameController.Phase.SENTINEL:
		target = protocol.revealed
	var actions := game.get_actions()
	for unit: VillainCompanion in protocol.units:
		var row: Dictionary = rows[unit.id]
		var live := unit.health > 0
		var text := "BESIEGT"
		if live:
			if challenge:
				text = "ANGREIFBAR" if protocol.vulnerable(game) else "GESCHÜTZT"
				if protocol.captive:
					text = "Hält " + protocol.captive.name + " fest"
			elif game.solo_mode():
				text = "Zuletzt aktiviert" if protocol.revealed == unit else "Zielstapel"
			else:
				var index: int = protocol.targets.find_key(unit)
				text = "Ziel  ·  " + game.heroes[index].name
		row.hp.text = "%d/%d" % [unit.health, unit.max_health]
		row.status.text = text
		row.status.add_theme_font_size_override("font_size",TableStyle.fit(text,HudSkin.count_font,15,180))
		row.button.visible = hunting or challenge
		row.button.tooltip_text = unit.name + "  ·  " + game.locations[unit.location].name if live else "Zerstört"
		var attack := actions.any(func(a): return a.kind == "attack_companion" and a.id == unit.id)
		row.button.disabled = not attack
		row.button.modulate = Color("#8494b3") if not live else TableStyle.GOLD if unit == target else Color.WHITE
	var y := 42 + (52 * rows.size() if hunting or challenge else 0)
	hint.position.y = y
	read.position.y = y + 31
	size.y = y + 84
	if challenge:
		title.text = "HERAUSFORDERUNG"
		hint.text = "Bewegung zum Entkommen" if protocol.captive else "Reagiert auf die letzte Karte"
		read.text = "KARTE ANSEHEN"
	else:
		title.text = "SENTINELS" if hunting else "NIMROD"
		title.modulate = Color.WHITE if hunting else Color("#ffb5ce")
		if hunting:
			hint.text = "Nächstes Ziel per Los" if game.solo_mode() else "Freie Wahl am Zugende" if not target else "Reagiert auf die letzten 2 Karten"
		else:
			var value := game.villain.plot_value
			var damage: int = game.villain.behaviour.bam_damage(value)
			hint.text = "Unter Druck  ·  BAM!  %d Schaden" % damage
			hint.modulate = [Color.WHITE,TableStyle.GOLD,Color("#ff7269")][damage-1]
		read.text = "AKTIVIERUNGSPROTOKOLL" if hunting else "DASHBOARD"
	hint.add_theme_font_size_override("font_size",TableStyle.fit(hint.text,HudSkin.count_font,17,232))
	if next_phase != (not hunting) or game.game_over:
		_close()
	next_phase = not hunting


func _read(show_board := false) -> void:
	if is_instance_valid(reader):
		_close()
		return
	reference_opened.emit()
	reader = Button.new()
	reader.name = "SentinelReference"
	reader.z_index = 96
	reader.add_to_group("camera_wheel_block")
	reader.flat = true
	reader.focus_mode = Control.FOCUS_NONE
	get_parent().add_child(reader)
	reader.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	reader.pressed.connect(_close)
	var page := Layout.make_canvas(reader)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.box(page,Rect2(-1000,-1000,3600,2900),Color("#020a18ef"),Color.TRANSPARENT,0)
	var number := game.sentinels.challenge
	if number:
		_card(page,"challenge%d" % number,Rect2(532,44,536,753))
	elif game.hunting() and not show_board:
		_card(page,"protocol",Rect2(95,65,461,660))
		_card(page,"protocol_back",Rect2(572,65,461,660))
		Kit.label(page,"NACH DEINEM ZUG",Rect2(1082,87,425,57),34,Kit.GOLD,Kit.Draft.title)
		var text := [
			"Bewege den Sentinel auf sein Ziel zu. Schon dort? Aktivierung +1.",
			"Lege einen Zivilisten an seinen Ort.",
			"Füge einem Helden dort 1 Schaden zu.",
			"Heile 1 Leben je Sentinel Production. Schon voll? Aktivierung +1.",
			"Letzte Karte mit Spezialeffekt? Aktivierung +1.",
			"Das Ziel am selben Ort erleidet 1 Schaden."]
		for i in text.size():
			Kit.label(page,"%02d" % (i+1),Rect2(1080,171+i*87,40,32),22,Kit.GOLD)
			Kit.body(page,text[i],Rect2(1124,170+i*87,365,80),18,Kit.WHITE)
		Kit.body(page,"Zählt die Symbole der letzten zwei Heldenkarten in dieser Reihenfolge. Verdeckte Karten zählen nicht.",Rect2(102,747,1360,48),19).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		preload("res://scripts/view/sentinels/reference.gd").open(page,game)
	Kit.label(page,"ZUM SCHLIESSEN KLICKEN",Rect2(0,825,1600,40),23,Kit.WHITE,Kit.Draft.title,true)
	Kit.appear(page,0,10)


func _card(page: Control, file: String, box: Rect2) -> void:
	var art := HudSkin.picture(page,load(SentinelProtocol.ART + file + ".webp"),box)
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED


## Hiding it moves the mouse onto something else, and that may close it once more.
func _close() -> void:
	if is_instance_valid(reader):
		var old := reader
		reader = null
		old.hide()
		old.queue_free()


func _input(event: InputEvent) -> void:
	if is_instance_valid(reader) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
