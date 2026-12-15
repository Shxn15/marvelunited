extends Control
## Campaign briefing. Uses only small portraits. Full 3D assets load in the match.
const Campaign := preload("res://scripts/core/gauntlet.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")

var db: ContentDB
var state: Dictionary
var team: Array
var pool: Array
var candidates: Array
var portrait: TextureRect
var opponent: OptionButton
var use_pool: CheckButton
var details: Label
var begin: Button
var route: Array[Label] = []


func setup(content: ContentDB, progress: Dictionary, selected: Array, regular: Array, start: Callable) -> void:
	db = content
	state = progress
	team = selected
	pool = regular
	candidates = Campaign.candidates(db, state)
	var previous: Array = state.get("opponents", [])
	var finale := previous.size() == 3
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = TableStyle.theme()
	var shade := ColorRect.new()
	shade.color = Color("#05091cdb")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var frame := Panel.new()
	add_child(frame)
	frame.set_anchors_preset(PRESET_CENTER)
	frame.offset_left = -522
	frame.offset_top = -323
	frame.offset_right = 522
	frame.offset_bottom = 323
	var box := TableStyle.panel(Color("#0b1c3a"), 0, 15)
	box.set_border_width_all(2)
	box.border_color = Color("#b59052")
	frame.add_theme_stylebox_override("panel", box)
	Layout.make_label(frame, "THE INFINITY GAUNTLET", 44, Rect2(42,19,640,65), TableStyle.GOLD)
	Layout.make_label(frame, "KAMPAGNE   /   %02d VON 04" % (previous.size()+1), 21, Rect2(733,30,277,43), TableStyle.PAPER, TableStyle.name_font)
	for i in 4:
		var active := i == previous.size()
		var tint := TableStyle.GOLD if active else TableStyle.MUTED
		var text: String = db.villains[previous[i]].name if i < previous.size() else "Thanos" if i == 3 else "Offen"
		var pos := 44 + 241 * i
		Layout.make_line(frame, Rect2(pos,99,228,4), tint if i <= previous.size() else TableStyle.RULE)
		route.append(Layout.make_label(frame, "%02d   %s" % [i+1, text], 19, Rect2(pos,109,231,37), tint, TableStyle.name_font))
	portrait = TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	Layout.place(frame, portrait, Rect2(46,166,224,313))
	var names := candidates.map(func(id): return db.villains[id].name)
	opponent = Layout.make_option(frame, Rect2(309,167,388,55), names.pop_front(), names)
	opponent.disabled = finale
	opponent.item_selected.connect(_select)
	Layout.make_label(frame, "STEINE  %d / 6   ·   POWER-UPS  %d" % [state.get("stones", []).size(),state.get("unlocked", []).size()], 20, Rect2(724,170,290,48), TableStyle.GOLD, TableStyle.name_font)
	details = _paragraph(frame, "", Rect2(311,231,676,82), 19)
	var note := "Ihr könnt in jeder Partie das Team wechseln. Schaltet Power-ups über Aktionen und alle drei Missionen frei. Verliert ihr, gehen alle Steine dieses Stapels an Thanos. Mit sechs Steinen gewinnt er sofort."
	if finale:
		note = "Thanos mischt seine Steine ins Deck. Eure Power-ups gelten ab jetzt. Wer K.O. geht, scheidet aus. Beim nächsten Zug wählt ihr Ersatz und Startort. So viele K.O. wie Starthelden bedeuten das Ende."
	_paragraph(frame, note, Rect2(311,315,686,113), 18)
	if not finale:
		use_pool = CheckButton.new()
		use_pool.text = "Eigener Orts-Pool statt der sechs blauen Orte"
		use_pool.add_theme_font_size_override("font_size", 17)
		Layout.place(frame, use_pool, Rect2(307,432,685,43))
	else:
		Layout.make_label(frame, "FINALE   /   SECHS GOLDENE ORTE", 20, Rect2(311,432,685,43), TableStyle.GOLD)
	Layout.make_line(frame, Rect2(45,497,953,1))
	var roster := "  ·  ".join(team.map(func(id): return db.heroes[id].name))
	if team.size() < 2:
		roster = "Wähle in der Charakterauswahl ein vollständiges Team."
	_paragraph(frame, "Team    " + roster, Rect2(47,503,944,48), 17)
	var back := Layout.make_button(frame, "TEAM ÄNDERN / ZURÜCK", Rect2(42,558,284,58), "ice", 19)
	back.pressed.connect(queue_free)
	if not state.is_empty():
		var new_run := Layout.make_button(frame, "NEUE KAMPAGNE", Rect2(336,558,254,58), "blue", 19)
		new_run.pressed.connect(func():
			var confirm := ConfirmationDialog.new()
			confirm.dialog_text = "Neue Kampagne beginnen? Nach der ersten Partie ersetzt sie den bisherigen Kampagnenstand."
			add_child(confirm)
			confirm.canceled.connect(confirm.queue_free)
			confirm.confirmed.connect(func():
				var next := get_script().new() as Control
				get_parent().add_child(next)
				next.setup(db, {}, team, pool, start)
				queue_free())
			confirm.popup_centered())
	begin = Layout.make_button(frame, "FINALE STARTEN   »" if finale else "PARTIE %d STARTEN   »" % (previous.size()+1), Rect2(648,554,351,65), "ruby", 24)
	begin.disabled = team.size() < 2
	begin.pressed.connect(func():
		if Campaign.configure(db, state, candidates[opponent.selected], pool if use_pool and use_pool.button_pressed else []):
			begin.disabled = true
			begin.text = "LÄDT …"
			start.call(team.duplicate()))
	_select(0)


func _select(index: int) -> void:
	var id: String = candidates[index]
	var number: int = state.get("opponents", []).size()
	route[number].text = "%02d   %s" % [number+1, db.villains[id].name]
	portrait.texture = TableStyle.hud_portrait(id)
	details.text = db.villains[id].description
	details.tooltip_text = db.villains[id].bam.text


func _paragraph(parent: Control, words: String, box: Rect2, fs: int) -> Label:
	var label := Layout.make_label(parent, words, fs, box, TableStyle.PAPER, TableStyle.body_font)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
