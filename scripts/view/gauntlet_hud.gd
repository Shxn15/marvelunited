extends Control
## One render target for both the table counter and the close-up.
## The rules own the stone mask. Playback can be skipped without changing it.
const Layout := preload("res://scripts/view/selection_layout.gd")
const GOLD := Color("#ffd469")
const PAPER := Color("#edf6ff")
const TRIM := Color("#83644a")

var game: GameController
var glove
var stage: SubViewport
var miniature: TextureRect
var count: Label
var status: Label
var details: Panel
var toggle: Button
var closeup: Panel
var stone_art: TextureRect
var stone_title: Label
var _close_text: Label
var _turn: Tween


func build(g: GameController) -> void:
	game = g
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_studio()
	var badge := _panel(self, Rect2(0,0,168,288))
	badge.set_anchors_preset(PRESET_TOP_RIGHT)
	badge.offset_left = -186
	badge.offset_right = -18
	badge.offset_top = 110
	badge.offset_bottom = 398
	var title := "FINALE" if g.gauntlet.finale else "PARTIE %d / 4" % (g.gauntlet.opponents.size()+1)
	_center(badge, title, Rect2(4,5,160,29), 18, GOLD)
	miniature = _picture(badge, stage.get_texture(), Rect2(13,30,142,156))
	miniature.mouse_filter = MOUSE_FILTER_STOP
	miniature.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	miniature.tooltip_text = "Handschuh drehen"
	miniature.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_spin())
	count = _center(badge, "", Rect2(3,185,162,28), 21, GOLD)
	status = _center(badge, "", Rect2(3,213,162,25), 16, PAPER)
	toggle = Layout.make_button(badge,"POWER-UPS",Rect2(8,240,152,42),"ice",17)
	toggle.pressed.connect(func():
		details.visible = not details.visible
		refresh())
	details = _panel(self, Rect2(0,0,384,420))
	details.set_anchors_preset(PRESET_TOP_RIGHT)
	details.offset_left = -579
	details.offset_right = -195
	details.offset_top = 110
	details.offset_bottom = 530
	details.hide()
	_build_closeup()
	glove.set_mask(g.gauntlet.mask(), false)
	refresh()


func _studio() -> void:
	stage = SubViewport.new()
	stage.size = Vector2i(336, 396)
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_2X
	add_child(stage)
	glove = load("res://assets/models/gauntlet/Handschuh.tscn").instantiate()
	stage.add_child(glove)
	glove.rotation.y = -0.37
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/models/gauntlet/Studio.gdshader")
	sky.sky_material = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	world.environment = env
	stage.add_child(world)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0,0.22,0.86)
	camera.look_at(Vector3(0,0.149,0))
	camera.near = 0.005
	camera.far = 5
	camera.fov = 23.2
	camera.current = true
	for spec in [[Vector3(-0.46,0.90,0.68),1.55,Color("fff3db")],[Vector3(0.46,0.62,-0.73),1.25,Color("d4e5ff")],[Vector3(0.53,0.16,0.8),0.58,Color("f7efe7")]]:
		var light := DirectionalLight3D.new()
		stage.add_child(light)
		light.position = spec[0]
		light.look_at(Vector3.ZERO)
		light.light_energy = spec[1]
		light.light_color = spec[2]
	# No continuous 3D rendering while the counter is at rest.
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE


func _spin() -> void:
	if _turn and _turn.is_valid():
		_turn.kill()
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_turn = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turn.tween_property(glove, "rotation:y", -0.37 + TAU, 2.3)
	_turn.tween_callback(func():
		glove.rotation.y = -0.37
		stage.render_target_update_mode = SubViewport.UPDATE_ONCE)


func _build_closeup() -> void:
	closeup = _panel(self, Rect2(0,0,584,426))
	closeup.set_anchors_preset(PRESET_CENTER)
	closeup.offset_left = -292
	closeup.offset_right = 292
	closeup.offset_top = -213
	closeup.offset_bottom = 213
	stone_title = _center(closeup,"",Rect2(20,9,544,48),30,GOLD)
	stone_art = _picture(closeup,null,Rect2(36,67,205,293))
	_picture(closeup,stage.get_texture(),Rect2(252,45,300,330))
	_close_text = _center(closeup,"",Rect2(14,370,556,40),22,PAPER)
	closeup.hide()


func show_stone(event: Dictionary, animate: bool) -> void:
	if _turn and _turn.is_valid():
		_turn.kill()
	glove.rotation.y = -0.37
	details.hide()
	stone_title.text = event.title.to_upper()
	stone_art.texture = load(event.art)
	_close_text.text = "THANOS   /   %d VON 6 STEINEN" % event.count
	closeup.visible = animate
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	glove.set_mask(event.mask, animate)


func finish_stone(bits: int) -> void:
	glove.set_mask(bits, false)
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	closeup.hide()


func refresh() -> void:
	var run := game.gauntlet
	if not game.waiting and run.mask() != glove.get_mask():
		finish_stone(run.mask())
	count.text = "%d / 6 STEINE" % run.stones.size()
	count.mouse_filter = MOUSE_FILTER_PASS
	count.tooltip_text = " · ".join(run.stones.map(func(id): return run.gems[id].name))
	if run.finale:
		status.text = "%d / %d K.O." % [run.fallen.size(), game.heroes.size()]
	elif run.next_marker(game.villain.deck):
		status.text = "STEIN KOMMT"
	else:
		status.text = "%d / 4 FELDER" % run.filled.size()
	if game.game_over or game.waiting or not game.pending.is_empty():
		details.hide()
	toggle.text = "SCHLIESSEN" if details.visible else "POWER-UPS  %d" % run.unlocked.size()
	toggle.tooltip_text = "Power-ups für das Finale freischalten" if not run.finale else "Freigeschaltete Symbole ansehen"
	if run.finale and game.phase == GameController.Phase.HERO_ACTIONS and not run.triggered.is_empty() and not details.visible:
		toggle.text = "%d AKTIVIERT" % run.triggered.size()
	toggle.disabled = game.game_over or game.waiting or not game.pending.is_empty()
	if not details.visible:
		return
	for node in details.get_children():
		details.remove_child(node)
		node.queue_free()
	if run.finale:
		_finale()
	else:
		_battle()


func _battle() -> void:
	var run := game.gauntlet
	var card: Dictionary = run.challenge
	_center(details, "POWER-UP   /   %d VON 4" % run.filled.size(), Rect2(12,9,360,35),23,GOLD)
	if not card.art.is_empty():
		_picture(details, load(card.art), Rect2(20,51,134,193))
	else:
		_center(details,"REKONSTRUIERT",Rect2(18,50,141,34),16,GOLD)
		for i in 4:
			_picture(details, ActionArt.ICONS[Sym.HEROIC], Rect2(34+(i%2)*52,90+int(i/2)*50,42,42))
		_formula(card, 32, 199, 31)
	var used: Array = run.filled.duplicate()
	for i in 4:
		var s: String = card.cost[i]
		var y := 52 + i * 48
		var done := used.has(s)
		used.erase(s)
		var is_threat := s == "threat"
		var icon: Texture2D = MissionDashboard.TOKENS.threat if is_threat else ActionArt.ICONS[s]
		_picture(details, icon, Rect2(168,y+4,30,30))
		var label := "Bedrohung" if is_threat else Sym.label(s)
		if done:
			_center(details, "BELEGT",Rect2(199,y,166,37),17,Color("#9beaac"))
		else:
			var pay := Layout.make_button(details,label,Rect2(200,y,166,39),"ice",16)
			pay.disabled = is_threat or game.phase != GameController.Phase.HERO_ACTIONS or not game._pool_has(s) or game.is_busy()
			pay.tooltip_text = "Beim Beseitigen einer Bedrohung zuweisen" if is_threat else "1 Aktion ausgeben · Joker und Aktionsmarker sind erlaubt"
			pay.pressed.connect(game.perform.bind({"kind":"power_up", "symbol":s}))
	_center(details, "NUR IM FINALE AKTIV", Rect2(10,247,364,27),16,TableStyle.MUTED)
	Layout.make_line(details,Rect2(20,284,344,1),TRIM)
	_center(details, "ZWEITES POWER-UP   /   %d VON 3 MISSIONEN" % game.missions_completed, Rect2(8,292,368,38),18,GOLD)
	_formula(run.bonus, 98, 337, 41)
	_center(details,"Alle drei Missionen in dieser Partie erfüllen",Rect2(8,381,368,27),15,PAPER)


func _finale() -> void:
	var run := game.gauntlet
	_center(details,"AKTIVE POWER-UPS",Rect2(10,10,364,36),23,GOLD)
	var y := 54
	for p in run.powers:
		if not run.unlocked.has(int(p.id)):
			continue
		_formula(p, 26, y, 35)
		var active: bool = game.phase == GameController.Phase.HERO_ACTIONS and run.triggered.has(int(p.id))
		_center(details, "AKTIVIERT" if active else "BEREIT", Rect2(207,y,156,35), 16, Color("#9beaac") if active else TableStyle.MUTED)
		y += 46
	if run.unlocked.is_empty():
		_center(details,"Keine Power-ups freigeschaltet",Rect2(10,120,364,55),19,PAPER)
	_center(details, "Nur gedruckte Symbole der letzten zwei\nHeldenkarten zählen. Joker zählen nicht.", Rect2(10,338,364,63),17,PAPER)


func _formula(card: Dictionary, x: int, y: int, side: int) -> void:
	for s in card.requires:
		_picture(details,ActionArt.ICONS[s],Rect2(x,y,side,side))
		x += side
	_center(details, "+", Rect2(x,y,side*0.7,side),side/2,GOLD)
	_picture(details, ActionArt.ICONS[card.gain],Rect2(x+side*0.7,y,side,side))


func _panel(parent: Control, rect: Rect2) -> Panel:
	var panel := Panel.new()
	var style := TableStyle.panel(Color("#091931f8"),0,12)
	style.set_border_width_all(2)
	style.border_color = TRIM
	panel.add_theme_stylebox_override("panel",style)
	Layout.place(parent,panel,rect)
	return panel


func _center(parent: Control, words: String, rect: Rect2, fs: int, tint: Color) -> Label:
	var label := Layout.make_label(parent, words, fs, rect, tint, TableStyle.name_font)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _picture(parent: Control, tex: Texture2D, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture = tex
	image.mouse_filter = MOUSE_FILTER_IGNORE
	Layout.place(parent,image,rect)
	return image
