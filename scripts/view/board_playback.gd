class_name BoardPlayback
extends Node
## Der Controller meldet die Ergebnisse eines Schrittes vor dem Zeichnen.
## Alle zugehörigen Animationen laufen vor der nächsten Regel oder Eingabe.

const BAM := preload("res://assets/textures/tokens/bam.svg")
const LIFE := preload("res://assets/textures/tokens/life.svg")
const ACCENT := Color("#ff694c")
var board: BoardView
var hud: Hud
var game: GameController
var events: Array[Dictionary] = []
var running := false
var _panel: PanelContainer
var _heading: Label
var _icon: TextureRect
var _caption: Label


func enqueue(event: Dictionary) -> void:
	events.append(event)
	if not running:
		running = true
		_run.call_deferred()


## Mehrere Marker können im selben Regelschritt erscheinen. Alle Ziele
## bis zur jeweiligen Landung ausblenden, auch im ersten gerenderten Frame.
func prepare() -> void:
	if not game.waiting:
		if _panel:
			_panel.hide()
		return
	for e in events:
		match e.kind:
			"drop":
				board.location_views[e.location]._tokens[e.slot].hide()
			"transfer":
				var dash := board._core
				dash.cards[e.token].show()
				dash.slots[e.token][e.progress-1].material_override.albedo_color = MissionDashboard.PRINT


func _run() -> void:
	while not events.is_empty():
		var e: Dictionary = events.pop_front()
		match e.kind:
			"reveal":
				while hud.banner.visible:
					await get_tree().process_frame
				var card: MasterPlanCard = e.card
				var travel := "Bleibt am Ort" if card.move == 0 else "Bewegung × %d" % card.move
				_show(card.name,ActionArt.front(card),travel,true)
				await get_tree().create_timer(1.05).timeout
			"move":
				var index := int(e.from)
				for step in e.steps:
					index = posmod(index+int(e.direction),game.locations.size())
					_caption.text = "%d / %d   ·   %s" % [step+1,e.steps,game.locations[index].name]
					board._place_pucks(true,index)
					await get_tree().create_timer(0.43).timeout
			"bam":
				_show(game.villain.name + "   /   " + game.locations[game.villain.location].name,
					BAM,e.message,true)
				await _pulse(game.villain.location,1.8)
			"effect":
				var art: Texture2D = load(e.art) if not e.art.is_empty() and ResourceLoader.exists(e.art) else null
				_show(e.title + "   /   " + game.locations[e.location].name,art,e.message,true)
				await _pulse(e.location,1.65 if e.message.length() > 70 else 1.05)
			"drop":
				await _drop(e)
			"transfer":
				await _transfer(e)
			"damage":
				_show(e.actor.name,LIFE,"−%d Leben" % e.amount,true)
				await _pulse(e.actor.location,0.68)
	running = false
	game.resume_presentation()


func _pulse(index: int, duration: float) -> void:
	var tile: LocationView = board.location_views[index]
	tile.set_highlight(true)
	tile._outline.material_override.set_shader_parameter("tint",ACCENT)
	await get_tree().create_timer(duration).timeout
	tile.set_highlight(false)


func _drop(e: Dictionary) -> void:
	var loc: LocationView = board.location_views[e.location]
	var slot: MeshInstance3D = loc._tokens[e.slot]
	var y := slot.position.y
	var label := "ÜBERLAUF" if e.origin != e.location else "VERSTÄRKUNG"
	_show(label,LocationView.TOKENS[e.token],"+1 %s\n%s" % [Sym.label(e.token),game.locations[e.location].name])
	slot.position.y = y+3.0
	slot.show()
	var glow := loc._glows[e.slot]
	glow.material_override.set_shader_parameter("tint",Sym.color(e.token))
	glow.show()
	var fall := create_tween()
	fall.tween_property(slot,"position:y",y,0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(slot,"position:y",y+0.15,0.07)
	fall.tween_property(slot,"position:y",y,0.08)
	await fall.finished
	glow.hide()


func _transfer(e: Dictionary) -> void:
	var dash := board._core
	var card: Node3D = dash.cards[e.token]
	var dest: MeshInstance3D = dash.slots[e.token][e.progress-1]
	var loc: LocationView = board.location_views[e.location]
	var start := loc._icon.global_position if e.slot < 0 else loc._tokens[e.slot].global_position
	var side := 0.58 if e.slot < 0 else 0.745
	var flyer := BoardMesh.plate(board,Vector3(side,0.085,side),board.to_local(start),
		0.07,Color.WHITE,MissionDashboard.TOKENS[e.token])
	var end := dest.global_position+Vector3.UP*0.055
	var final_size: float = dest.mesh.size.x / side
	var fly := create_tween()
	fly.tween_method(func(t: float):
		flyer.global_position = start.lerp(end,t)+Vector3.UP*(sin(PI*t)*2.5+0.055)
		flyer.scale = Vector3.ONE*(lerpf(1,final_size,t)+sin(PI*t)*0.34)
		flyer.rotation.y = sin(PI*t)*0.42
	,0.0,1.0,0.68).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await fly.finished
	flyer.queue_free()
	dest.material_override.albedo_color = Color.WHITE
	if e.progress == e.total:
		var rewards: Array = game.scenario.get("mission_rewards",[])
		var message := ""
		if game.missions_completed > 0 and game.missions_completed <= rewards.size():
			message = rewards[game.missions_completed-1].get("text", "")
		_show("Mission erfüllt",MissionDashboard.TOKENS[e.token],message,true)
		var retire := create_tween()
		retire.tween_interval(0.32)
		retire.tween_property(card,"position:y",0.76,0.24).set_trans(Tween.TRANS_QUAD)
		retire.parallel().tween_property(card,"rotation:y",-0.12,0.24)
		retire.tween_property(card,"scale",Vector3.ONE*0.01,0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		retire.tween_interval(0.65)
		await retire.finished
		card.hide()


func _show(title: String, texture: Texture2D, caption: String, slide := false) -> void:
	if not _panel:
		_panel = PanelContainer.new()
		var style := TableStyle.panel(Color("#0c1a2afc"),14,6)
		style.border_width_top = 4
		style.border_color = ACCENT
		style.shadow_color = Color("#00000066")
		style.shadow_size = 8
		_panel.add_theme_stylebox_override("panel",style)
		hud._root.add_child(_panel)
		_panel.position = Vector2(26,Hud.TOP_H+24)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation",10)
		_panel.add_child(column)
		column.minimum_size_changed.connect(_panel.reset_size.call_deferred)
		_heading = TableStyle.title("",21,TableStyle.GOLD)
		_heading.size.x = 216
		_heading.custom_minimum_size.x = 216
		_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(_heading)
		_icon = TableStyle.icon(null,216)
		column.add_child(_icon)
		_caption = TableStyle.title("",20)
		_caption.size.x = 216
		_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(_caption)
	_heading.text = title.to_upper()
	_caption.text = caption
	_icon.texture = texture
	_icon.visible = texture != null
	if texture:
		var ratio := float(texture.get_height()) / texture.get_width()
		_icon.custom_minimum_size.y = 85.0 if is_equal_approx(ratio,1.0) else minf(305,ratio*216)
	_panel.reset_size()
	_panel.show()
	if slide:
		_panel.position.x = -240
		create_tween().tween_property(_panel,"position:x",26,0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
