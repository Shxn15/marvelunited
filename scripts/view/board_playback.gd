class_name BoardPlayback
extends Node
## A step is one part of the print together with its consequences. Only
## resume the controller after all visible results have reached their targets.

const BAM := preload("res://assets/textures/tokens/bam.svg")
const LIFE := preload("res://assets/textures/tokens/life.svg")
const CRISIS := preload("res://assets/textures/tokens/crisis.svg")
const ACCENT := Color("#ff694c")
var board: BoardView
var hud: Hud
var game: GameController
var events: Array[Dictionary] = []
var running := false
var villain_turn := false
var plan: MasterPlanView
var skipping := false
var _panel: PanelContainer
var _heading: Label
var _icon: TextureRect
var _caption: Label
var _stage: Label
var _slide: Tween
var _visible_crises := 0


func on_turn(actor_id: String, _name: String) -> void:
	villain_turn = actor_id == game.villain.id
	skipping = false
	if plan:
		plan.clear()
	if _panel:
		_panel.hide()


func _input(event: InputEvent) -> void:
	if not villain_turn or not event is InputEventKey or event.keycode != KEY_SPACE:
		return
	# Consume key repeats and releases, including while a choice has focus.
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	if hud.banner.visible:
		hud.banner.finish()
	elif game.waiting and game.pending.is_empty():
		skipping = true
		for child in hud._root.get_children():
			if child is ComicImpact:
				child.hide()


func _delay(seconds: float) -> void:
	var remaining := seconds
	while remaining > 0.0 and not skipping:
		await get_tree().process_frame
		remaining -= get_process_delta_time()


func _play(tween: Tween) -> void:
	# Seek the current animation to its exact end, including landing callbacks.
	# Killing it on Space would leave hidden markers or a half-turned card.
	tween.pause()
	while tween.is_valid():
		if not skipping:
			await get_tree().process_frame
		if not tween.custom_step(60.0 if skipping else get_process_delta_time()):
			break
	tween.kill()


func enqueue(event: Dictionary) -> void:
	events.append(event)
	if not running:
		running = true
		_run.call_deferred()


func prepare() -> void:
	if not game.waiting:
		skipping = false
		if _panel:
			_panel.hide()
		if plan and game.game_over:
			plan.clear()
		if plan and plan.visible:
			plan.paused = true
			hud._decision.position.x = plan.position.x + plan.size.x + 22
		else:
			hud._decision.position.x = 22
		return
	if plan:
		plan.paused = false
	_visible_crises = 0
	if game.villain.protected_by_location_crises:
		for loc in game.locations:
			_visible_crises += int(game.crisis_tokens.get(loc,0))
	# Board.sync() sees the resolved state. Hide all not-yet-landed tokens,
	# and rewind counters to the first value even with multiple overflows.
	for i in range(events.size()-1,-1,-1):
		var e := events[i]
		match e.kind:
			"reveal":
				hud._storyline_box.get_child(-1).hide()
			"plot":
				_set_plot(e.from)
			"crisis":
				_set_crisis(e, false)
			"drop":
				board.location_views[e.location]._tokens[e.slot].hide()
			"henchman_hit":
				var tile: LocationView = board.location_views[e.location]
				if is_instance_valid(tile._life):
					tile.threat_card.show()
					tile._icon.show()
					tile._check.hide()
					tile._life.text = str(int(e.health) + 1)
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
				if not plan:
					plan = MasterPlanView.new()
					hud._root.add_child(plan)
					plan.position = Vector2(22,Hud.TOP_H+18)
				plan.take(e.card,game.villain,hud.villain_deck)
				var flip := create_tween()
				flip.tween_property(plan,"deal",1.0,0.78)
				await _play(flip)
				hud._storyline_box.get_child(-1).show()
				await _delay(0.26)
			"move":
				await _move(e)
			"bam":
				await _bam(e)
			"effect":
				await _effect(e)
			"drop","overflow":
				if not str(e.get("spawn_key","")).is_empty():
					events.push_front(e)
					await _printed_placements()
				else:
					await _placement(e)
			"thug_hit","henchman_hit":
				await _strike(e)
			"rescue":
				await _rescue(e)
			"heroic_drop":
				await _heroic_drop(e)
			"transfer":
				await _transfer(e)
			"punch":
				_punch()
			"damage":
				if e.actor == game.villain:
					_punch()
				elif not skipping:
					var session := ReleaseSessionService.lookup(self)
					if session != null:
						session.sound("hit")
				_show(e.actor.name,LIFE,"%d Schaden" % e.amount,true,"SCHADEN")
				await _pulse(e.actor.location,1.15)
			"discard_tokens":
				_show(game.locations[e.location].name,null,e.message,false,"MARKER ABLEGEN")
				await _pulse(e.location,1.35)
			"plot","crisis":
				await _counter(e)
	running = false
	game.resume_presentation()


func _move(e: Dictionary) -> void:
	skipping = false
	var index := int(e.from)
	var dest: String = game.locations[game.villain.location].name
	var who := game.villain.name
	if e.steps == 0:
		var why := "Toony Web hält %s auf." % who if plan.card.move > 0 else "Der Pfeil zeigt 0."
		plan.focus("move","Bewegung","%s %s bleibt am Ort %s." % [why,who,dest])
		await _delay(0.50)
		await _pulse(index,1.25)
		return
	var direction := "im Uhrzeigersinn" if e.direction > 0 else "gegen den Uhrzeigersinn"
	var distance := "1 Ort" if e.steps == 1 else "%d Orte" % e.steps
	plan.focus("move","Bewegung","%s zieht %s %s bis %s." % [who,distance,direction,dest])
	await _delay(0.85)
	for step in e.steps:
		if skipping:
			break
		index = posmod(index+int(e.direction),game.locations.size())
		board._place_pucks(true,index)
		if e.steps > 1:
			plan.describe("Bewegung","%s zieht %s.\n%d von %d  ·  %s" % [who,direction,step+1,e.steps,game.locations[index].name])
		await _pulse(index,0.43 if step < e.steps-1 else 0.80)
		while not skipping and _figures_moving():
			await get_tree().process_frame
	board._place_pucks(false)


func _bam(e: Dictionary) -> void:
	skipping = false
	var index := game.villain.location
	var title := game.villain.name + "  ·  BAM!" if e.printed else "K.O. löst BAM! aus"
	var message: String = e.message
	if not _hero_present(index):
		message += " Kein Held vor Ort."
	if plan and plan.visible:
		plan.focus("bam" if e.printed else "",title,message)
	else:
		_show(title,BAM,message,true,game.locations[index].name)
	await _delay(0.62)
	if not skipping:
		ComicImpact.play(hud._root,board.camera,board.villain_puck.global_position+Vector3.UP*0.85,
			ComicImpact.Kind.BAM,1.95,game.villain.color,game.villain.id)
	await _pulse(index,maxf(1.15,_reading_time(message)-0.62))


func _hero_present(index: int) -> bool:
	return game.heroes_at(index).any(func(h): return not h.ko)


func _threat_text(e: Dictionary) -> String:
	var loc: LocationState = game.locations[e.location]
	var trigger := "BAM!" if e.trigger == "bam" else "Ankunft"
	var prefix := "%s in %s löst die Gefahr aus. " % [trigger,loc.name]
	if loc.threat and not loc.threat.effects.is_empty() and not _hero_present(e.location):
		match loc.threat.effects[0].op:
			"clone_spawn":
				return prefix + "Kein Held kann den Klon aufhalten. 1 Handlanger erscheint."
			"hydra_henchman":
				return prefix + "Kein Held vor Ort. Niemand nimmt Schaden."
	return prefix + str(e.message)


func _effect(e: Dictionary) -> void:
	skipping = false
	var tile: LocationView = board.location_views[e.location]
	var special: bool = e.trigger == "special"
	var message: String = e.message
	if plan and plan.visible:
		if special:
			plan.focus("special",e.title,message)
		else:
			message = _threat_text(e)
			plan.focus("bam" if e.trigger == "bam" else "move",e.title,message)
	else:
		var art: Texture2D = load(e.art) if not e.art.is_empty() and ResourceLoader.exists(e.art) else null
		_show(e.title,art,message,true,game.locations[e.location].name)
	if not special and is_instance_valid(tile._threat_glow):
		tile._threat_glow.show()
	if special:
		await _delay(0.48)
	await _pulse(e.location,_reading_time(message))
	if not special and is_instance_valid(tile._threat_glow):
		tile._threat_glow.hide()


func _figures_moving() -> bool:
	for puck in board.hero_pucks + [board.villain_puck]:
		if puck.is_moving():
			return true
	return false


func _reading_time(message: String) -> float:
	return clampf(0.55 + message.length() / 31.0,1.65,5.60)


func _counter(e: Dictionary) -> void:
	if e.kind == "plot":
		await _advance_plot(e)
		return
	var count := int(e.amount)
	_show(e.title,CRISIS,"+%d %s" % [count,"Krise" if count == 1 else "Krisen"],false,"KRISE")
	_set_crisis(e, true)
	var marker: Node3D = board._crisis[e.target.index] if e.target is HeroState else board.location_views[e.location]._crisis
	if not skipping:
		ComicImpact.play(hud._root,board.camera,marker.global_position,ComicImpact.Kind.RIPPLE,1.05,Color("#ff9d26"))
	await _pulse(e.location,0.92)


func _set_crisis(e: Dictionary, placed: bool) -> void:
	var count: int = e.total if placed else e.total-e.amount
	if e.target is HeroState:
		var tag := board._crisis[e.target.index]
		tag.visible = count > 0
		tag.get_child(0).text = str(count) if count > 1 else ""
	else:
		var tile: LocationView = board.location_views[e.location]
		tile._crisis.visible = count > 0
		tile._crisis_count.text = "×%d" % count
		if game.villain.protected_by_location_crises:
			_visible_crises += int(e.amount) if placed else -int(e.amount)
			hud._plot.text = "KRISEN  ×%d" % _visible_crises


func _set_plot(value: int) -> void:
	var v := game.villain
	board._core.set_plot(value)
	hud._plot.text = "%s  %d/%d" % [v.plot_name.to_upper(),value,v.plot_max]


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
	_set_plot(e.to)
	await _delay(1.35)


func _pulse(index: int, duration: float) -> void:
	board.focus_event(index)
	_highlight_location(index,ACCENT)
	await _delay(duration)
	board.location_views[index].set_highlight(false)


func _printed_placements() -> void:
	# Keep each overflow and its consequences with the printed source.
	# The rules resolve clockwise. We show the middle, then both neighbours.
	var waves := {"center":[],"sides":[]}
	var key := ""
	var plot := -1
	for event in events:
		var source := str(event.get("spawn_key",""))
		if not source.is_empty():
			key = "center" if source == "center" else "sides"
		if event.kind == "plot" and plot < 0:
			plot = event.from
		waves[key].append(event)
	events.clear()
	# An overflow from the left can already own a centre slot in the rule
	# result. Mark it until that incoming token is shown in the second wave.
	var reserved: Array = waves.sides.filter(func(e):
		return e.kind == "drop" and e.location == game.villain.location and e.origin != e.location)
	for group in ["center","sides"]:
		var wave: Array = waves[group]
		if wave.is_empty():
			continue
		skipping = false
		var heading := "Mitte" if group == "center" else "Nachbarorte"
		var summary := _wave_text(wave)
		for incoming in reserved:
			var glow: MeshInstance3D = board.location_views[incoming.location]._glows[incoming.slot]
			glow.material_override.set_shader_parameter("tint",TableStyle.GOLD)
			glow.visible = group == "center"
		if group == "center" and not reserved.is_empty():
			summary += "\nGold markierte Plätze sind für Überlauf reserviert."
		plan.focus(group,heading,summary)
		await _delay(1.85 if group == "center" and not reserved.is_empty() else 0.74)
		var direct := wave.filter(func(e): return e.kind == "drop" and e.location == e.origin)
		if not direct.is_empty():
			await _land_wave(direct)
			await _delay(0.54)
		for event in wave:
			match event.kind:
				"drop","overflow":
					if event.kind == "overflow" or event.origin != event.location:
						await _placement(event)
				"plot":
					# Rebase the visual counter when centre and left both overflow.
					var delta: int = event.to-event.from
					await _advance_plot({"from":plot,"to":plot+delta})
					plot += delta
				"crisis":
					await _counter(event)


func _wave_text(wave: Array) -> String:
	var destinations := {}
	for e in wave:
		if e.kind not in ["drop","overflow"]:
			continue
		if not destinations.has(e.origin):
			destinations[e.origin] = []
		destinations[e.origin].append(e.token)
	var lines := PackedStringArray()
	for i in destinations:
		var tokens: Array = destinations[i]
		var amounts := PackedStringArray()
		for token in [Sym.THUG,Sym.CIVILIAN]:
			var n := tokens.count(token)
			if n > 0:
				amounts.append("%d %s" % [n,"Zivilisten" if n > 1 and token == Sym.CIVILIAN else Sym.label(token)])
		var place: String = game.locations[i].name
		if i == game.villain.location:
			lines.append("%s am Ort von %s.\n%s" % [" + ".join(amounts),game.villain.name,place])
		else:
			var side := "Links" if i == game.neighbors(game.villain.location)[0] else "Rechts"
			lines.append("%s  ·  %s\n%s" % [side," + ".join(amounts),place])
	return "\n".join(lines)


func _highlight_location(index: int, color: Color) -> void:
	var tile: LocationView = board.location_views[index]
	tile.set_highlight(true)
	tile._outline.material_override.set_shader_parameter("tint",color)


func _placement(e: Dictionary) -> void:
	if e.kind == "overflow":
		_show("Überlauf",LocationView.TOKENS[e.token],
			"%s ist voll. %s" % [game.locations[e.location].name,e.message],false,"Überlauf")
		_full(e.location)
		await _pulse(e.location,_reading_time(e.message))
		return
	if e.origin != e.location:
		await _redirect(e)
		return
	_show(game.locations[e.location].name,LocationView.TOKENS[e.token],"+1 %s" % Sym.label(e.token),false,"Verstärkung")
	await _land_wave([e])
	await _delay(0.32)


func _full(index: int) -> void:
	if not skipping:
		ComicImpact.play(hud._root,board.camera,board.location_position(index)+Vector3(0,0.65,-1.7),
			ComicImpact.Kind.FULL,1.0,TableStyle.GOLD)


func _redirect(e: Dictionary) -> void:
	var origin: String = game.locations[e.origin].name
	var dest: String = game.locations[e.location].name
	var marker: Texture2D = LocationView.TOKENS[e.token]
	_show("Überlauf",marker,"%s ist voll. 1 %s wandert im Uhrzeigersinn weiter bis %s." % [origin,Sym.label(e.token),dest],false,"Überlauf")
	if skipping:
		board.location_views[e.location]._tokens[e.slot].show()
		return
	var current := int(e.origin)
	board.focus_event(current)
	_highlight_location(current,ACCENT)
	var start := board.location_position(current) + Vector3(0,1.55,-1.7)
	var side := LocationView.TOKEN_SIDE
	var flyer := BoardMesh.plate(board,Vector3(side,0.09,side),start+Vector3.UP*7,0.08,Color.WHITE,marker)
	var fall := create_tween()
	fall.tween_property(flyer,"position",start,0.33).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await _play(fall)
	_full(current)
	await _delay(0.62)
	while current != e.location and not skipping:
		var next := (current+1) % game.locations.size()
		var end := board.location_position(next)+Vector3(0,1.55,-1.7)
		var final: bool = next == e.location
		if final:
			end = board.to_local(board.location_views[next]._tokens[e.slot].global_position)
		_highlight_location(next,TableStyle.GOLD if final else ACCENT)
		var hop := create_tween()
		hop.tween_method(_hop.bind(flyer,start,end),0.0,1.0,0.58).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await _play(hop)
		board.location_views[current].set_highlight(false)
		current = next
		start = end
		if not final:
			_full(current)
			await _delay(0.32)
	board.location_views[current].set_highlight(false)
	flyer.queue_free()
	var tile: LocationView = board.location_views[e.location]
	tile._tokens[e.slot].show()
	if not skipping:
		_highlight_location(e.location,TableStyle.GOLD)
		_landing(tile,e)
		await _delay(0.68)
		tile.set_highlight(false)


func _hop(t: float, flyer: Node3D, start: Vector3, end: Vector3) -> void:
	flyer.position = start.lerp(end,t)+Vector3.UP*(sin(PI*t)*2.1)
	flyer.rotation.z = sin(PI*t)*0.27


func _land_wave(items: Array) -> void:
	var fall := create_tween().set_parallel(true)
	var offsets := {}
	for e in items:
		var tile: LocationView = board.location_views[e.location]
		var slot := tile._tokens[e.slot]
		_highlight_location(e.location,TableStyle.GOLD)
		if items.size() == 1:
			board.focus_event(e.location)
		# Stagger within a location. Both neighbours launch at the same time.
		var delay := float(offsets.get(e.location,0.0))
		offsets[e.location] = delay+0.12
		var glow := tile._glows[e.slot]
		glow.material_override.set_shader_parameter("tint",Sym.color(e.token))
		glow.show()
		fall.tween_method(_fall.bind(slot,slot.position.y),0.0,1.0,0.54).set_delay(delay)
		fall.tween_callback(_landing.bind(tile,e)).set_delay(delay+0.39)
	await _play(fall)
	await _delay(0.15)
	for e in items:
		var tile: LocationView = board.location_views[e.location]
		tile._glows[e.slot].hide()
		tile.set_highlight(false)


func _fall(t: float, slot: MeshInstance3D, home: float) -> void:
	slot.show()
	var turn := minf(1.0,t/0.72)
	var bounce := maxf(0,(t-0.72)/0.28)
	slot.position.y = home + 8.5*(1.0-turn*turn) + 0.19*sin(PI*bounce)
	slot.rotation.z = (1.0-turn)*0.54
	slot.scale = Vector3.ONE*(1.0+(1.0-turn)*0.48+0.12*sin(PI*bounce))


func _landing(tile: LocationView, e: Dictionary) -> void:
	if not skipping:
		ComicImpact.play(hud._root,board.camera,tile._tokens[e.slot].global_position,
			ComicImpact.Kind.RIPPLE,0.79,Sym.color(e.token))


func _transfer(e: Dictionary) -> void:
	var dash := board._core
	var card: Node3D = dash.cards[e.token]
	var dest: MeshInstance3D = dash.slots[e.token][e.progress-1]
	if e.token == Sym.CIVILIAN and e.comic:
		await _rescue(e,dest)
	else:
		await _fly_token(e,card,dest)
	if e.progress == e.total:
		await _finish_mission(e,card)


func _rescue(e: Dictionary, dest: MeshInstance3D = null) -> void:
	var tile: LocationView = board.location_views[e.location]
	var start := tile._tokens[e.slot].global_position
	var side := LocationView.TOKEN_SIDE
	var flyer := BoardMesh.plate(board,Vector3(side,0.085,side),board.to_local(start),
		0.07,Color.WHITE,MissionDashboard.TOKENS[Sym.CIVILIAN])
	var fx := MissionEffects.attach(hud._root,board.camera)
	var flight := fx.rescue(flyer,dest)
	# The rules already compacted the row. Let the neighbours slide into
	# the vacated space only after the civilian has lifted off the board.
	for i in range(e.slot,tile._tokens.size()-1):
		var other := tile._tokens[i]
		if not other.visible:
			break
		var home := other.position
		other.position = tile._tokens[i+1].position
		flight.parallel().tween_property(other,"position",home,0.17).set_delay(0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _play(flight)
	flyer.queue_free()
	fx.queue_free()


func _fly_token(e: Dictionary, card: Node3D, dest: MeshInstance3D) -> void:
	var loc: LocationView = board.location_views[e.location]
	var start := loc._icon.global_position if e.slot < 0 else loc._tokens[e.slot].global_position
	var side := LocationView.TOKEN_SIDE
	var flyer := BoardMesh.plate(board,Vector3(side,0.085,side),board.to_local(start),
		0.07,Color.WHITE,MissionDashboard.TOKENS[e.token])
	var end := dest.global_position+Vector3.UP*0.055
	var final_size: float = dest.mesh.size.x / side
	var fly := create_tween()
	var comic: bool = e.token == Sym.THUG and e.comic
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
		ComicImpact.play(hud._root,board.camera,end,ComicImpact.Kind.LAND,1.08,TableStyle.GOLD)
		var recoil := create_tween()
		recoil.tween_property(card,"position:y",original_y-0.065,0.035).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		recoil.tween_property(card,"position:y",original_y,0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await _play(recoil)


func _finish_mission(e: Dictionary, card: Node3D) -> void:
	var rewards: Array = game.scenario.get("mission_rewards",[])
	var message := ""
	if game.missions_completed > 0 and game.missions_completed <= rewards.size():
		message = rewards[game.missions_completed-1].get("text", "")
	_show("Mission erfüllt",MissionDashboard.TOKENS[e.token],message,true)
	if e.comic:
		var fx := MissionEffects.attach(hud._root,board.camera)
		await _play(fx.complete(card))
		fx.queue_free()
	else:
		var home := card.transform
		var retire := create_tween()
		retire.tween_interval(0.32)
		retire.tween_property(card,"position:y",0.76,0.24).set_trans(Tween.TRANS_QUAD)
		retire.parallel().tween_property(card,"rotation:y",-0.12,0.24)
		retire.tween_property(card,"scale",Vector3.ONE*0.01,0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		retire.tween_interval(0.65)
		await _play(retire)
		card.hide()
		card.transform = home



func _strike(e: Dictionary) -> void:
	var loc: LocationView = board.location_views[e.location]
	var on_card: bool = e.kind == "henchman_hit"
	var start: Vector3
	var flyer: MeshInstance3D
	if on_card:
		if not is_instance_valid(loc._life):
			return
		start = loc.henchman_target()
	else:
		if int(e.slot) < 0 or int(e.slot) >= loc._tokens.size():
			return
		# A second token may already occupy this compacted slot.
		start = loc._tokens[e.slot].global_position + Vector3.UP*0.068
		var side := LocationView.TOKEN_SIDE
		flyer = BoardMesh.plate(board,Vector3(side,0.09,side),board.to_local(start-Vector3.UP*0.05),
			0.09,Color.WHITE,LocationView.TOKENS[Sym.THUG])

	# A ranged attack lands directly on the print. Never move a distant
	# hero onto the target location for the sake of the animation.
	var hero: Puck = board.hero_pucks[e.hero] if e.hero >= 0 else null
	var home: Vector3
	var strike := create_tween()
	if hero and hero.is_moving():
		hero.move_to(hero._move_target,false)
	if hero and loc.contains(hero.global_position):
		home = hero.global_position
		var target := Vector3(start.x,home.y,start.z)
		var reach := maxf(0.0,home.distance_to(target)-0.83)
		strike.tween_property(hero,"global_position",home.move_toward(target,reach),0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		hero = null
		strike.tween_interval(0.08)
	strike.tween_callback(func():
		_punch()
		var hit := ComicImpact.play(hud._root,board.camera,start,ComicImpact.Kind.STRIKE,
			1.12 if on_card else 1.58,Color("#ffb527"))
		if on_card:
			hit.show_damage = true
			loc._life.text = str(e.health)
			loc._life.modulate = Color("#ff8e69")
	)
	if on_card:
		var life := loc._life
		var original := life.scale
		strike.tween_property(life,"scale",original*1.52,0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		strike.parallel().tween_property(life,"modulate",Color.WHITE,0.23)
		strike.parallel().tween_property(life,"scale",original,0.17).from(original*1.52).set_delay(0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		strike.tween_property(flyer,"global_position",start+Vector3.UP*7.0,0.17).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		strike.parallel().tween_property(flyer,"rotation:z",-0.65,0.17)
	if hero:
		strike.parallel().tween_property(hero,"global_position",home,0.19).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _play(strike)
	if flyer:
		flyer.queue_free()
	if on_card and e.cleared:
		await _delay(0.19)
		loc.threat_card.hide()
		loc._icon.hide()
		loc._check.show()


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
	ComicImpact.play(hud._root,board.camera,end,ComicImpact.Kind.RIPPLE,0.72,TableStyle.GOLD)
	await _delay(0.20)
	if e.cleared:
		loc.threat_card.hide()
		loc._icon.hide()
		loc._check.show()


func _show(title: String, texture: Texture2D, caption: String, slide := false, stage := "MISSION") -> void:
	if plan and plan.visible:
		plan.describe(title,caption)
		return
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
		for node in [_stage,_heading,_icon,_caption]:
			column.add_child(node)
			if node is Label:
				node.custom_minimum_size.x = 236
				node.size.x = 236
				node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stage.text = stage.to_upper()
	_heading.text = title.to_upper()
	_caption.text = caption
	_caption.visible = not caption.is_empty()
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
	if slide:
		_panel.position.x = -105
		_slide = create_tween()
		_slide.tween_property(_panel,"position:x",18,0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _punch() -> void:
	if skipping:
		return
	var session := ReleaseSessionService.lookup(self)
	if session != null:
		session.punch()
