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
var _speed_hint: Label
var _stage: Label
var _slide: Tween
var _animation: Tween
var _walking := false
var villain_turn := false
var fast := false
const FAST_SPEED := 6.0


func on_turn(actor_id: String, _name: String) -> void:
	villain_turn = actor_id == game.villain.id
	_set_speed(false)


func _input(event: InputEvent) -> void:
	if not villain_turn or not game.waiting or not event is InputEventKey or event.keycode != KEY_SPACE:
		return
	# Auch Wiederholungen abfangen, damit ein gehaltener Tastendruck nie
	# eine Option bestätigt. Nur der erste Druck schaltet das Tempo um.
	get_viewport().set_input_as_handled()
	if event.pressed and not event.echo:
		if hud.banner.visible:
			hud.banner.finish()
		_set_speed(not fast)


func _set_speed(value: bool) -> void:
	fast = value
	if _animation and _animation.is_valid():
		_animation.set_speed_scale(_speed())
	if _walking:
		_sync_movement_speed()
	if fast and _slide and _slide.is_valid():
		_slide.kill()
		_panel.position.x = 18
	if _speed_hint:
		_speed_hint.text = "×6   •   LEERTASTE   ›   NORMAL" if fast else "LEERTASTE   »   SPULEN"
		_speed_hint.visible = villain_turn


func _sync_movement_speed() -> void:
	# Die Figur hat Zeit für ihren Bogen, auch beim Umschalten mitten im Sprung.
	for puck in board.hero_pucks + [board.villain_puck]:
		if puck._tween and puck._tween.is_valid():
			puck._tween.set_speed_scale(_speed())


func _speed() -> float:
	return FAST_SPEED if fast else 1.0


func _delay(seconds: float) -> void:
	var remaining := seconds
	while remaining > 0.0:
		await get_tree().process_frame
		remaining -= get_process_delta_time() * _speed()


func _play(tween: Tween) -> void:
	_animation = tween
	tween.set_speed_scale(_speed())
	await tween.finished
	_animation = null


func enqueue(event: Dictionary) -> void:
	events.append(event)
	if not running:
		running = true
		_run.call_deferred()


## Mehrere Marker können im selben Regelschritt erscheinen. Alle Ziele
## bis zur jeweiligen Landung ausblenden, auch im ersten gerenderten Frame.
func prepare() -> void:
	if not game.waiting:
		_set_speed(false)
		if _panel:
			_panel.hide()
		return
	for e in events:
		match e.kind:
			"plot":
				board._core.set_plot(e.from)
			"drop":
				board.location_views[e.location]._tokens[e.slot].hide()
			"transfer":
				var dash := board._core
				dash.cards[e.token].show()
				dash.slots[e.token][e.progress-1].material_override.albedo_color = MissionDashboard.PRINT


func _run() -> void:
	while hud.banner.visible:
		await get_tree().process_frame
	while not events.is_empty():
		var e: Dictionary = events.pop_front()
		match e.kind:
			"reveal":
				var card: MasterPlanCard = e.card
				var travel := "Bleibt am Ort" if card.move == 0 else "%d Schritte im Uhrzeigersinn" % card.move
				if card.move == 1:
					travel = "1 Schritt im Uhrzeigersinn"
				if card.bam:
					travel += "\nBAM!"
				_show(card.name,ActionArt.front(card),travel,true,"MASTERPLAN")
				await _delay(2.45)
			"move":
				var index := int(e.from)
				for step in e.steps:
					index = posmod(index+int(e.direction),game.locations.size())
					_show(game.locations[index].name,ActionArt.ICONS.move,
						"Schritt %d von %d" % [step+1,e.steps],false,"BEWEGUNG")
					board._place_pucks(true,index)
					_walking = true
					_sync_movement_speed()
					await _pulse(index,0.86 if step < e.steps-1 else 1.18)
					# Wait for the actual landing, not only a fixed delay.
					while _figures_moving():
						await get_tree().process_frame
					_walking = false
				board._place_pucks(false)
			"bam":
				_show(game.locations[game.villain.location].name,BAM,e.message,true,"BAM!")
				await _pulse(game.villain.location,_reading_time(e.message))
			"effect":
				var art: Texture2D = load(e.art) if not e.art.is_empty() and ResourceLoader.exists(e.art) else null
				_show(e.title,art,e.message,true,game.locations[e.location].name)
				await _pulse(e.location,_reading_time(e.message))
			"drop":
				await _drop(e)
			"transfer":
				await _transfer(e)
			"damage":
				_show(e.actor.name,LIFE,"%d Schaden" % e.amount,true,"SCHADEN")
				await _pulse(e.actor.location,1.35)
			"crisis":
				var count := int(e.amount)
				_show(e.title,preload("res://assets/textures/tokens/crisis.svg"),
					"+%d %s" % [count,"Krise" if count == 1 else "Krisen"],false,"KRISE")
				await _pulse(e.location,1.3)
			"discard_tokens":
				_show(game.locations[e.location].name, null, e.message, false,"MARKER ABLEGEN")
				await _pulse(e.location,1.4)
			"overflow":
				_show(game.locations[e.location].name, LocationView.TOKENS[e.token], e.message, false,"ÜBERLAUF")
				await _pulse(e.location,_reading_time(e.message))
			"plot":
				await _advance_plot(e)
	running = false
	game.resume_presentation()


func _figures_moving() -> bool:
	for puck in board.hero_pucks + [board.villain_puck]:
		if puck.is_moving():
			return true
	return false


func _reading_time(message: String) -> float:
	return clampf(1.0 + message.length() / 26.0, 2.0, 6.2)


func _advance_plot(e: Dictionary) -> void:
	var dashboard := board._core
	var v := game.villain
	_show(v.plot_name + "  +%d" % (e.to - e.from), null,
		"%d  →  %d von %d" % [e.from, e.to, v.plot_max], true, "SCHURKENPLAN")
	if dashboard.plot_cube:
		var step := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		for value in range(e.from + 1,e.to + 1):
			var dest := dashboard.plot_positions[value]
			step.tween_property(dashboard.plot_cube,"position",dest + Vector3.UP*0.16,0.19)
			step.tween_property(dashboard.plot_cube,"position",dest,0.10)
		await _play(step)
	await _delay(1.35)


func _pulse(index: int, duration: float) -> void:
	board.focus_event(index)
	var tile: LocationView = board.location_views[index]
	tile.set_highlight(true)
	tile._outline.material_override.set_shader_parameter("tint",ACCENT)
	await _delay(duration)
	tile.set_highlight(false)


func _drop(e: Dictionary) -> void:
	var loc: LocationView = board.location_views[e.location]
	var slot: MeshInstance3D = loc._tokens[e.slot]
	var y := slot.position.y
	var label := "ÜBERLAUF" if e.origin != e.location else "VERSTÄRKUNG"
	var message := "+1 %s" % Sym.label(e.token)
	if e.origin != e.location:
		message += " aus " + game.locations[e.origin].name
	_show(game.locations[e.location].name,LocationView.TOKENS[e.token],message,false,label)
	slot.position.y = y+3.0
	slot.show()
	var glow := loc._glows[e.slot]
	glow.material_override.set_shader_parameter("tint",Sym.color(e.token))
	glow.show()
	var fall := create_tween()
	fall.tween_property(slot,"position:y",y,0.43).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(slot,"position:y",y+0.15,0.07)
	fall.tween_property(slot,"position:y",y,0.08)
	await _play(fall)
	await _delay(0.42)
	glow.hide()


func _transfer(e: Dictionary) -> void:
	var dash := board._core
	var card: Node3D = dash.cards[e.token]
	var dest: MeshInstance3D = dash.slots[e.token][e.progress-1]
	var loc: LocationView = board.location_views[e.location]
	var start := loc._icon.global_position if e.slot < 0 else loc._tokens[e.slot].global_position
	var side := LocationView.TOKEN_SIDE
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
	await _play(fly)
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
		await _play(retire)
		card.hide()


func _show(title: String, texture: Texture2D, caption: String, slide := false, stage := "MISSION") -> void:
	if not _panel:
		_panel = PanelContainer.new()
		_panel.add_theme_stylebox_override("panel",TableStyle.skin("navy",18))
		hud._root.add_child(_panel)
		_panel.position = Vector2(18,Hud.TOP_H+24)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation",9)
		_panel.add_child(column)
		column.minimum_size_changed.connect(_panel.reset_size.call_deferred)
		_stage = TableStyle.title("",16,TableStyle.MUTED)
		_stage.add_theme_font_override("font",TableStyle.name_font)
		_heading = TableStyle.title("",23,TableStyle.GOLD)
		_icon = TableStyle.icon(null,236)
		_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_caption = TableStyle.title("",17)
		_caption.add_theme_font_override("font", TableStyle.body_font)
		_speed_hint = TableStyle.title("",16,TableStyle.NAVY)
		_speed_hint.add_theme_stylebox_override("normal", TableStyle.skin("ice",7))
		_speed_hint.add_theme_font_override("font",TableStyle.name_font)
		_speed_hint.custom_minimum_size = Vector2(236,44)
		_speed_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_speed_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		for node in [_stage,_heading,_icon,_caption,_speed_hint]:
			column.add_child(node)
			if node is Label and node != _speed_hint:
				node.custom_minimum_size.x = 236
				node.size.x = 236
				node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stage.text = stage.to_upper()
	_heading.text = title.to_upper()
	_caption.text = caption
	_set_speed(fast)
	_icon.texture = texture
	_icon.visible = texture != null
	if texture:
		var ratio := float(texture.get_height()) / texture.get_width()
		_icon.custom_minimum_size.y = 90.0 if is_equal_approx(ratio,1.0) else minf(328,ratio*236)
	_panel.reset_size()
	_panel.show()
	if _slide and _slide.is_valid():
		_slide.kill()
	_panel.position.x = 18
	if slide and not fast:
		_panel.position.x = -105
		_slide = create_tween()
		_slide.tween_property(_panel,"position:x",18,0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
