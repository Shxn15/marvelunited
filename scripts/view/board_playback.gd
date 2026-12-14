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
var _plan_card: MasterPlanCard
var _plan_steps: HBoxContainer
var _plan_spawn: HBoxContainer
var _plan_groups: Dictionary = {}
var _plan_active := ""
var villain_turn := false
var fast := false
const FAST_SPEED := 6.0


func on_turn(actor_id: String, _name: String) -> void:
	villain_turn = actor_id == game.villain.id
	_plan_card = null
	_plan_active = ""
	if _plan_steps:
		_plan_steps.hide()
		_plan_spawn.hide()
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
	# Keep the same movement speed multiplier when toggling fast-forward.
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
			"heroic_drop":
				var tile: LocationView = board.location_views[e.location]
				if is_instance_valid(tile.threat_card) and int(e.stamp) < tile._stamps.size():
					tile.threat_card.show()
					tile._stamps[e.stamp].hide()
					if e.cleared:
						tile._icon.show()
						tile._check.hide()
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
				_plan_card = card
				_show(card.name,ActionArt.front(card),"",true,"MASTERPLAN")
				_build_plan_groups(card)
				await _delay(0.85)
			"move":
				_set_plan_active("move")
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
				_set_plan_active("bam")
				_show(game.locations[game.villain.location].name,BAM,e.message,true,"BAM!")
				await _pulse(game.villain.location,0.65 if _plan_card else _reading_time(e.message))
			"effect":
				var art: Texture2D = load(e.art) if not e.art.is_empty() and ResourceLoader.exists(e.art) else null
				_show(e.title,art,e.message,true,game.locations[e.location].name)
				await _pulse(e.location,_reading_time(e.message))
			"drop":
				await _drop(e)
			"thug_hit":
				await _thug_hit(e)
			"heroic_drop":
				await _heroic_drop(e)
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
				_set_spawn_active(e)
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
	var is_plan_spawn := _set_spawn_active(e)
	if is_plan_spawn:
		loc.set_highlight(true)
		loc._outline.material_override.set_shader_parameter("tint",TableStyle.GOLD)
		board.focus_event(e.location)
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
	fall.tween_property(slot,"position:y",y,0.20 if is_plan_spawn else 0.43).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(slot,"position:y",y+0.15,0.07)
	fall.tween_property(slot,"position:y",y,0.08)
	await _play(fall)
	await _delay(0.08 if is_plan_spawn else 0.42)
	glow.hide()
	if is_plan_spawn:
		loc.set_highlight(false)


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
	var comic: bool = str(e.token) == Sym.THUG and bool(e.get("comic", true))
	if comic:
		# Hard cut from the launch to a vertical, accelerating meteor drop.
		flyer.scale = Vector3.ONE * final_size
		flyer.global_position = end + Vector3.UP * 5.0
		fly.tween_property(flyer,"global_position",end,0.17).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	else:
		fly.tween_method(func(t: float):
			flyer.global_position = start.lerp(end,t)+Vector3.UP*(sin(PI*t)*2.5+0.055)
			flyer.scale = Vector3.ONE*(lerpf(1,final_size,t)+sin(PI*t)*0.34)
			flyer.rotation.y = sin(PI*t)*0.42
		,0.0,1.0,0.68).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _play(fly)
	flyer.queue_free()
	dest.material_override.albedo_color = Color.WHITE
	if comic:
		var original_y := card.position.y
		_impact_fx(end,1.35,Color("#fff0d1"),true)
		var recoil := create_tween()
		recoil.tween_property(card,"position:y",original_y-0.065,0.035).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		recoil.tween_property(card,"position:y",original_y,0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await _play(recoil)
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



## Brief, world-space comic shockwave. Never modifies the camera.
func _impact_fx(at: Vector3, radius: float, tint: Color, smoke: bool) -> void:
	var root := Node3D.new()
	board.add_child(root)
	root.global_position = at + Vector3.UP * 0.025
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.60
	torus.outer_radius = 0.72
	torus.rings = 32
	torus.ring_segments = 8
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := BoardMesh.ink(tint)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = ring_mat
	root.add_child(ring)
	var puffs: Array[MeshInstance3D] = []
	var smoke_mat := BoardMesh.ink(Color(0.91,0.94,1.0,0.90))
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if smoke:
		var sphere := SphereMesh.new()
		sphere.radius = 0.16
		sphere.height = 0.32
		sphere.radial_segments = 8
		sphere.rings = 4
		for i in 8:
			var puff := MeshInstance3D.new()
			puff.mesh = sphere
			puff.material_override = smoke_mat
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(puff)
			puffs.append(puff)
	var fx := create_tween()
	fx.set_speed_scale(_speed())
	fx.tween_method(func(t: float):
		var spread := lerpf(0.28,radius,1.0-pow(1.0-t,3.0))
		ring.scale = Vector3(spread,0.14,spread)
		ring_mat.albedo_color = Color(tint.r,tint.g,tint.b,(1.0-t)*0.95)
		smoke_mat.albedo_color.a = 0.90*(1.0-t)
		for i in puffs.size():
			var angle := TAU * i / puffs.size()
			var puff := puffs[i]
			puff.position = Vector3(cos(angle)*spread,0.07+sin(PI*t)*0.14,sin(angle)*spread)
			puff.scale = Vector3(1.0,0.66,1.0)*lerpf(0.65,1.5,t)
	,0.0,1.0,0.24)
	fx.tween_callback(root.queue_free)


func _thug_hit(e: Dictionary) -> void:
	var loc: LocationView = board.location_views[e.location]
	var hero: Puck = board.hero_pucks[e.hero]
	if int(e.slot) < 0 or int(e.slot) >= loc._tokens.size():
		return
	if hero.is_moving():
		hero.move_to(hero._move_target,false)
	var home := hero.global_position
	var start := loc._tokens[e.slot].global_position
	var direction := Vector3(start.x-home.x,0,start.z-home.z).normalized()
	var strike := Vector3(start.x,home.y,start.z)-direction*0.83
	var side := LocationView.TOKEN_SIDE
	var flyer := BoardMesh.plate(board,Vector3(side,0.09,side),board.to_local(start),
		0.09,Color.WHITE,LocationView.TOKENS[Sym.THUG])
	var approach := create_tween()
	approach.tween_property(hero,"global_position",strike,0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Contact, launch and return follow in one tween: no frozen hit-stop.
	approach.tween_callback(func(): _impact_fx(start+Vector3.UP*0.05,1.55,Color("#fff5d9"),true))
	approach.tween_property(flyer,"global_position",start+Vector3.UP*7.0,0.17).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	approach.parallel().tween_property(flyer,"rotation:z",-0.65,0.17)
	approach.parallel().tween_property(hero,"global_position",home,0.19).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _play(approach)
	flyer.queue_free()


func _heroic_drop(e: Dictionary) -> void:
	var loc: LocationView = board.location_views[e.location]
	var index := int(e.stamp)
	if not is_instance_valid(loc.threat_card) or index < 0 or index >= loc._stamps.size():
		return
	var stamp := loc._stamps[index]
	var plane := stamp.mesh as PlaneMesh
	var end := stamp.global_position + Vector3.UP*0.012
	var flyer := BoardMesh.decal(board,plane.size,board.to_local(end+Vector3.UP*4.2),ActionArt.ICONS[Sym.HEROIC])
	var fall := create_tween()
	fall.tween_property(flyer,"global_position",end,0.16).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	await _play(fall)
	flyer.queue_free()
	stamp.show()
	_impact_fx(end,0.72,Color("#ffe083"),false)
	await _delay(0.20)
	if e.cleared:
		loc.threat_card.hide()
		loc._icon.hide()
		loc._check.show()


func _set_spawn_active(e: Dictionary) -> bool:
	var key := str(e.get("spawn_key", ""))
	if _plan_card == null or key.is_empty():
		return false
	_set_plan_active(key)
	return true


func _plan_group(parent: HBoxContainer, key: String, label: String, icons: Array) -> void:
	var group := PanelContainer.new()
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(group)
	var column := VBoxContainer.new()
	group.add_child(column)
	var title := TableStyle.title(label,13,Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	for entry in icons:
		var icon := TableStyle.icon(entry[0],20)
		row.add_child(icon)
		if int(entry[1]) > 0:
			row.add_child(TableStyle.title(str(entry[1]),14,Color.WHITE))
	_plan_groups[key] = group


func _build_plan_groups(card: MasterPlanCard) -> void:
	for row in [_plan_steps,_plan_spawn]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	_plan_groups.clear()
	_plan_group(_plan_steps,"move","BEWEGUNG",[[ActionArt.ICONS[Sym.MOVE],card.move]])
	if card.bam:
		_plan_group(_plan_steps,"bam","BAM!",[[BAM,0]])
	for key in MasterPlanCard.SPAWN_KEYS:
		var tokens: Array = card.spawn.get(key, [])
		var icons: Array = []
		for token in [Sym.THUG,Sym.CIVILIAN]:
			var count := tokens.count(token)
			if count > 0:
				icons.append([LocationView.TOKENS[token],count])
		var labels := {"left":"LINKS","center":"MITTE","right":"RECHTS"}
		_plan_group(_plan_spawn,key,labels[key],icons)
	_plan_steps.show()
	_plan_spawn.show()
	_set_plan_active("")


func _set_plan_active(key: String) -> void:
	_plan_active = key
	for k in _plan_groups:
		var group: PanelContainer = _plan_groups[k]
		var active: bool = k == key
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#605019") if active else Color("#17253c")
		style.border_color = TableStyle.GOLD if active else Color("#293c59")
		style.set_border_width_all(2)
		style.set_corner_radius_all(5)
		group.add_theme_stylebox_override("panel",style)
		group.modulate = Color.WHITE if active or key.is_empty() else Color(0.72,0.76,0.82)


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
		_plan_steps = HBoxContainer.new()
		_plan_spawn = HBoxContainer.new()
		_plan_steps.hide()
		_plan_spawn.hide()
		for node in [_stage,_heading,_icon,_plan_steps,_plan_spawn,_caption,_speed_hint]:
			column.add_child(node)
			if node is Label and node != _speed_hint:
				node.custom_minimum_size.x = 236
				node.size.x = 236
				node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _plan_card:
		texture = ActionArt.front(_plan_card)
		slide = false
		if stage in ["MASTERPLAN","BEWEGUNG","BAM!","VERSTÄRKUNG"]:
			caption = ""
	_stage.text = stage.to_upper()
	_heading.text = (_plan_card.name if _plan_card else title).to_upper()
	_caption.text = caption
	_caption.visible = not caption.is_empty()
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
