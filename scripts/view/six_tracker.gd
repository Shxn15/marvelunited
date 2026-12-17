extends Panel
## Compact roster pinned beside the table. All progress comes from the
## encounter; clicking a row uses exactly the same choices as its pawn.
const Layout := preload("res://scripts/view/selection_layout.gd")
const GREEN := Color("#9ff186")
const SKY := Color("#a5dfff")
var game: GameController
var dock: ActionDock
var rows := {}
var count: Label
var hint: Label
var detail: Panel
var face: TextureRect
var heading: Label
var description: Label
var sub: Label
var help: Button
var inspect: Button
var reader
var current := ""


func build(g: GameController, actions: ActionDock) -> void:
	game = g
	dock = actions
	add_theme_stylebox_override("panel",HudSkin.panel("panel_dark"))
	set_anchors_preset(PRESET_TOP_RIGHT)
	offset_left = -281
	offset_right = -16
	offset_top = 106
	offset_bottom = 559
	HudSkin.label(self,"SINISTER SIX",Rect2(16,7,130,32),23,TableStyle.GOLD)
	count = HudSkin.label(self,"",Rect2(149,8,98,31),18)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for m in g.six.members.values():
		var b := Button.new()
		HudSkin.button(b,"choice",16,HudSkin.INK)
		Layout.place(self,b,Rect2(8,42+52*m.index,249,51))
		b.mouse_entered.connect(_show_member.bind(m.id))
		b.mouse_exited.connect(_leave.bind(m.id))
		b.focus_entered.connect(_show_member.bind(m.id))
		b.focus_exited.connect(_leave.bind(m.id))
		b.pressed.connect(_select.bind(m.id))
		var portrait := HudSkin.Portrait.new(m.id,true)
		b.add_child(portrait)
		portrait.position = Vector2(9,4)
		portrait.scale = Vector2.ONE*0.52
		var title := HudSkin.label(b,m.name.to_upper(),Rect2(55,2,128,24),17,HudSkin.INK)
		HudSkin.picture(b,HudSkin.art("life"),Rect2(190,5,21,19))
		var health := HudSkin.label(b,"",Rect2(215,1,29,25),19,HudSkin.INK,HudSkin.count_font)
		var stamps := []
		for i in 3:
			var mark := HudSkin.picture(b,HudSkin.art(m.symbols[i]+"_sticker"),Rect2(54+32*i,23,29,24))
			mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			stamps.append(mark)
		var status := HudSkin.label(b,"",Rect2(151,21,86,24),15,HudSkin.INK)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rows[m.id] = {"row":b,"name":title,"life":health,"symbols":stamps,"status":status}
	hint = Layout.make_label(self,"",16,Rect2(18,356,230,51),SKY,TableStyle.body_font)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inspect = Layout.make_button(self,"DASHBOARD",Rect2(11,410,119,35),"ice",15)
	inspect.toggle_mode = true
	inspect.toggled.connect(_read)
	help = Layout.make_button(self,"SPIELREGELN",Rect2(134,410,119,35),"ice",15)
	help.toggle_mode = true
	help.toggled.connect(_rules)
	detail = Panel.new()
	detail.add_theme_stylebox_override("panel", HudSkin.panel("window_dark"))
	Layout.place(self,detail,Rect2(-358,0,350,409))
	heading = HudSkin.label(detail,"",Rect2(24,18,302,33),24,TableStyle.GOLD)
	face = HudSkin.picture(detail,null,Rect2(25,60,300,210))
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sub = HudSkin.label(detail,"",Rect2(24,271,300,30),18,SKY)
	description = Layout.make_label(detail,"",17,Rect2(25,301,300,94),HudSkin.PAPER,TableStyle.body_font)
	description.add_theme_constant_override("line_spacing", 0)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	detail.hide()
	refresh()


func _read(on: bool) -> void:
	if not on:
		inspect.text = "DASHBOARD"
		if reader:
			reader.hide()
		return
	help.button_pressed = false
	detail.hide()
	inspect.text = "SCHLIESSEN"
	if not reader:
		reader = preload("res://scripts/view/six_inspector.gd").new()
		Layout.place(self,reader,Rect2(-894,0,880,706))
		reader.build(game,func(): inspect.button_pressed = false)
	reader.show()
	reader.focus_sector(-1)


func _rules(on: bool) -> void:
	if on:
		inspect.button_pressed = false
	current = ""
	help.text = "SCHLIESSEN" if on else "SPIELREGELN"
	detail.visible = on
	if not on:
		return
	face.hide()
	sub.hide()
	heading.text = "SO SPIELT IHR"
	description.position.y = 56
	description.size.y = 343
	description.text = "1   Zieht zu einem Schurken. Klickt Figur oder Zeile an. Bezahlt die 3 Symbole in beliebiger Reihenfolge, auch mit Jokern oder Markern.\n\n2   Greift ihn danach an. Besiegt alle sechs. Besetzte Orte bieten keinen Zugende-Effekt.\n\n3   Alle 2 Heldenzüge handeln meist 2 Gegner. Der letzte zieht zweimal. K.O. und Überlauf kosten je 1 verdeckten Masterplan.\n\nIhr verliert beim Ziehen vom leeren Masterplan oder wenn ein Held ohne Hand und Deck startet."

	_fit_description(343)


func _fit_description(height: int) -> void:
	# Font metrics differ between the editor and export builds.
	for fs in [17, 16, 15, 14]:
		description.add_theme_font_size_override("font_size", fs)
		if description.get_minimum_size().y <= height:
			break
	description.size.y = height


func _show_member(id: String) -> void:
	if help.button_pressed or inspect.button_pressed:
		return
	current = id
	var m: SixEncounter.Member = game.six.members[id]
	heading.text = m.name.to_upper()
	face.texture = load(m.art)
	face.show()
	sub.text = "%s   /   %d LP" % [game.locations[m.location].name, m.health] if m.health > 0 else "BESIEGT"
	sub.show()
	description.position.y = 301
	description.size.y = 94
	description.text = "BAM!   " + m.bam
	_fit_description(94)
	detail.show()


func _leave(id: String) -> void:
	if id == current:
		current = ""
		detail.hide()


func _select(id: String) -> void:
	if inspect.button_pressed:
		reader.focus_sector(game.six.members[id].index)
		return
	if help.button_pressed:
		help.button_pressed = false
	var choices := game.get_actions().filter(func(a): return a.get("id") == id)
	if not choices.is_empty():
		_leave(id)
		dock.show_choices(choices)
	else:
		_show_member(id)


func refresh() -> void:
	if game.waiting or not game.pending.is_empty():
		inspect.button_pressed = false
		help.button_pressed = false
	count.text = "%d / 6 BESIEGT" % [6-game.villain.health]
	var here: int = game.active_hero().location
	for m in game.six.members.values():
		var r: Dictionary = rows[m.id]
		var local: bool = m.location == here and m.health > 0
		var acting: bool = game.six.acting == m.id
		r.life.text = str(m.health)
		r.row.modulate = Color("#99abc0") if m.health == 0 else Color("#ffcf66") if acting else Color("#b2f3ff") if local else Color.WHITE
		for i in 3:
			r.symbols[i].visible = not m.vulnerable() and m.health > 0
			r.symbols[i].modulate = Color.WHITE if m.covered[i] else Color(0.55,0.55,0.62,0.68)
		r.status.position.x = 55 if m.vulnerable() or m.health == 0 else 151
		r.status.size.x = 181 if m.vulnerable() or m.health == 0 else 86
		r.status.text = "BESIEGT" if m.health == 0 else "ANGREIFBAR" if m.vulnerable() else "%d / 3" % m.covered.count(true)
		if local:
			r.status.text = "HIER   " + r.status.text
		if acting:
			r.status.text = "ZUG   " + game.six.activation
	if current != "":
		_show_member(current)
	if game.phase == GameController.Phase.VILLAIN:
		hint.text = "Nach je zwei Heldenzügen folgt ein Masterplan."
	elif game.six.at(here).is_empty():
		hint.text = "Zieh zu einem Schurken und decke seine Schwachstelle auf."
	elif not game.six.at(here,true).is_empty():
		hint.text = "Hier ist ein Gegner verwundbar. Klicke seine Zeile zum Angriff an."
	else:
		hint.text = "Klicke eine blaue Zeile an. Blasse Symbole fehlen noch."
