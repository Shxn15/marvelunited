class_name PlaybackEvents
extends PlaybackStage
const TableStrike := preload("res://scripts/view/table_strike.gd")
const BamBlow := preload("res://scripts/view/bam_blow.gd")
const FinalBlow := preload("res://scripts/view/final_blow.gd")
## One animation per presentation cue: BAM!, effects, villain moves, placements,
## landings, token flights, rescues, strikes, redirects, missions and plot counters.
## BoardPlayback (board_playback.gd) queues the cues and runs them in order on top of this.

## BAM! texts shown before in this match: only the first one waits until it is read.
var _known_bams := {}
## The figure whose BAM! blow is still resolving, and the heroes it has thrown back.
var _striker: Puck
var _thrown: Array = []
## The hit that wins the match is playing / has been played (WIP "Letzter Treffer").
var finale := false
var finale_done := false


func _move(e: Dictionary) -> void:
	skipping = false
	if not plan or not plan.visible:
		board._place_pucks(true)
		_show(game.villain.name,null,e.get("message","Bewegung"),true,"BEWEGUNG")
		await _pulse(game.villain.location,0.8)
		return
	var index := int(e.from)
	var dest: String = game.locations[game.villain.location].name
	var who := game.villain.name
	if e.steps == 0 and not str(e.get("message", "")).is_empty():
		board._place_pucks(true)
		plan.focus("move","Bewegung",str(e.message) + "\n" + dest)
		await _pulse(game.villain.location, _reading_time(e.message))
		return
	if e.steps == 0:
		var why := "Toony Web hält %s auf." % who if plan.card.move > 0 else "Der Pfeil zeigt 0."
		plan.focus("move","Bewegung","%s %s bleibt am Ort %s." % [why,who,dest])
		await _delay(0.50)
		await _pulse(index,1.25)
		return
	var direction := "im Uhrzeigersinn" if e.direction > 0 else "gegen den Uhrzeigersinn"
	var distance := "1 Ort" if e.steps == 1 else "%d Orte" % e.steps
	var description := "%s zieht %s %s bis %s." % [who,distance,direction,dest]
	if not str(e.get("message","")).is_empty():
		description = e.message + "\n" + description
	plan.focus("move","Bewegung",description)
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
			await frame_passed
	board._place_pucks(false)


func _bam(e: Dictionary) -> void:
	skipping = false
	var index := game.villain.location
	var title := game.villain.name + "  ·  BAM!" if e.printed else "K.O. löst BAM! aus"
	var message: String = e.message
	if not game.villain.in_play:
		message = "Kang ist abwesend. An jedem Ort erscheint ein Handlanger."
		_show(title,BAM,message,true,"BAM!")
		if WipSettings.enabled(WipSettings.BAM_BLOW):
			await _blow(e, null, ACCENT, "", title, message)
		else:
			await _delay(2.2)
		return
	if not _hero_present(index):
		message += " Kein Held vor Ort."
	if plan and plan.visible:
		plan.focus("bam" if e.printed else "",title,message)
	else:
		_show(title,BAM,message,true,game.locations[index].name)
	if WipSettings.enabled(WipSettings.BAM_BLOW):
		board.focus_event(index)
		_highlight_location(index,ACCENT)
		await _blow(e, board.villain_puck, game.villain.color, game.villain.bam_visual, title, message)
		board.location_views[index].set_highlight(false)
		return
	await _delay(0.62)
	if not skipping:
		ComicImpact.play(hud._root,board.camera,board.villain_puck.global_position+Vector3.UP*0.85,
			ComicImpact.Kind.BAM,1.95,game.villain.color,game.villain.bam_visual)
	await _pulse(index,maxf(1.15,_reading_time(message)-0.62))


## WIP "BAM! als Schlag des Schurken": the blow and the pause after it. The text shows from
## the start and keeps standing. The first BAM! of a villain waits until it is read, later
## ones go on soon. Without a figure (the villain is away) only the text remains.
func _blow(e: Dictionary, pawn: Puck, tint: Color, visual: String, title: String, message: String) -> void:
	var reading := _reading_time(message)
	var source := "%s %s" % [e.get("id", game.villain.name), e.get("inherited", pawn != null)]
	var pause: float = studio_profile.bam_lesepause
	if not _known_bams.has(source):
		_known_bams[source] = true
		pause = maxf(pause, reading - studio_profile.bam_dauer)
	held.keep(title, message, reading)
	_striker = pawn
	_thrown = BamHits.sure(game, e)
	if pawn != null:
		await BamBlow.play(self, pawn, tint, visual, _thrown.map(func(h: HeroState) -> Puck: return board.hero_pucks[h.index]))
	else:
		var session := ReleaseSessionService.lookup(self)
		if session != null:
			session.sound("bam")
		await _delay(studio_profile.bam_dauer)
	await _delay(pause)
	if skipping:
		held.drop()


## Who is hit was decided only after the blow (a choice, a protection): thrown back now.
func _late_hit(hero: HeroState) -> void:
	if not is_instance_valid(_striker) or hero in _thrown or skipping:
		return
	_thrown.append(hero)
	BamBlow.throw_back(_striker, board.hero_pucks[hero.index])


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


func _advance_plot(e: Dictionary) -> void:
	var dashboard := board._core
	var v := game.villain
	_show(v.plot_name + "  %+d" % (e.to - e.from), null,
		"%d  →  %d von %d" % [e.from, e.to, v.plot_max], true, "SCHURKENPLAN")
	if dashboard.plot_cube:
		var step := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var direction := 1 if e.to > e.from else -1
		for value in range(e.from + direction, e.to + direction, direction):
			var dest := dashboard.plot_positions[value]
			step.tween_property(dashboard.plot_cube,"position",dest + Vector3.UP*0.16,0.19)
			step.tween_property(dashboard.plot_cube,"position",dest,0.10)
		await _play(step)
	_set_plot(e.to)
	await _delay(1.35)


func _printed_placements() -> void:
	# Keep each overflow and its consequences with the printed source.
	# The rules resolve clockwise. We show the middle, then both neighbours.
	var waves := {"center":[],"sides":[]}
	var key := ""
	var plot := -1
	while not events.is_empty():
		var event: Dictionary = events.front()
		var source := str(event.get("spawn_key",""))
		if source.is_empty() and event.kind not in ["plot","crisis"]:
			break
		events.pop_front()
		if not source.is_empty():
			key = "center" if source == "center" else "sides"
		if event.kind == "plot" and plot < 0:
			plot = event.from
		waves[key].append(event)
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


func _placement(e: Dictionary) -> void:
	if game.six and plan and plan.visible and not plan.card.activate_all and game.six.acting != "":
		var section := 0 if e.token == Sym.THUG else 1
		plan.six_focus("add","Verstärkung",Sym.label(e.token),section)
	if e.kind == "overflow":
		_show("Überlauf",LocationView.TOKENS[e.token],
			"%s ist voll. %s" % [game.locations[e.location].name,e.message],false,"Überlauf")
		_full(e.location)
		var seconds := _reading_time(e.message)
		var marked := _mark_overflow(e.location, e.message, seconds)
		await _pulse(e.location,seconds,OverflowCallout.RED if not marked.is_empty() else ACCENT)
		_unmark_overflow(marked)
		return
	if e.origin != e.location:
		await _redirect(e)
		return
	_show(game.locations[e.location].name,LocationView.TOKENS[e.token],"+1 %s" % Sym.label(e.token),false,"Verstärkung")
	await _land_wave([e])
	await _delay(0.32)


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
	var marked := _mark_overflow(current, "1 %s wandert im Uhrzeigersinn weiter bis %s." % [Sym.label(e.token),dest], 1.6)
	_highlight_location(current,OverflowCallout.RED if not marked.is_empty() else ACCENT)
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
	_unmark_overflow(marked)
	flyer.queue_free()
	var tile: LocationView = board.location_views[e.location]
	tile._tokens[e.slot].show()
	if not skipping:
		_highlight_location(e.location,TableStyle.GOLD)
		_landing(tile,e)
		await _delay(0.68)
		tile.set_highlight(false)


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


func _landing(tile: LocationView, e: Dictionary) -> void:
	if not skipping:
		ComicImpact.play(hud._root,board.camera,tile._tokens[e.slot].global_position,
			ComicImpact.Kind.RIPPLE,0.79,Sym.color(e.token))


func _transfer(e: Dictionary) -> void:
	var dash := board._core
	var card: Node3D = dash.cards[e.token]
	var dest: MeshInstance3D = dash.slots[e.token][e.progress-1]
	if e.token == Sym.CIVILIAN:
		await _rescue(e,dest)
	else:
		await _fly_token(e,card,dest)
	if e.progress == e.total:
		await _finish_mission(e,card)


func _rescue(e: Dictionary, dest: MeshInstance3D = null) -> void:
	var tile: LocationView = board.location_views[e.location]
	var start := tile._tokens[e.slot].global_position if e.slot >= 0 else board._core.scenario_token.global_position
	var side := LocationView.TOKEN_SIDE
	var flyer := BoardMesh.plate(board,Vector3(side,0.085,side),board.to_local(start),
		0.07,Color.WHITE,MissionDashboard.TOKENS[Sym.CIVILIAN])
	var fx := MissionEffects.attach(hud._root,board.camera)
	var flight := fx.rescue(flyer,dest)
	# The rules already compacted the row. Let the neighbours slide into
	# the vacated space only after the civilian has lifted off the board.
	for i in range(e.slot if e.slot >= 0 else tile._tokens.size(),tile._tokens.size()-1):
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
	if e.token == Sym.CIVILIAN and e.slot < 0:
		start = board._core.scenario_token.global_position
	var partner: Texture2D = MissionDashboard.PARTNERS.get(e.token)
	if partner:
		start = loc.global_position + Vector3.UP * 0.5
	var side := LocationView.TOKEN_SIDE
	var flyer := BoardMesh.plate(board,Vector3(side,0.085,side),board.to_local(start),
		0.07,Color.WHITE,MissionDashboard.TOKENS[e.token])
	if partner:
		BoardMesh.plate(flyer,Vector3(side,0.085,side),Vector3(-side*1.2,0,0),0.07,Color.WHITE,partner)
	var end := dest.global_position+Vector3.UP*0.055
	var final_size: float = dest.mesh.size.x / side
	var fly := create_tween()
	var comic: bool = e.token == Sym.THUG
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
	board._core.stamp(dest, true)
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
	var fx := MissionEffects.attach(hud._root,board.camera)
	await _play(fx.complete(card))
	fx.queue_free()
	if WipSettings.enabled(WipSettings.MISSION_CELEBRATION) and not skipping:
		await _celebrate(e)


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
	var swing := TableStrike.new()
	var strike := create_tween()
	var tears: bool = on_card and e.cleared and WipSettings.enabled(WipSettings.THREAT_TEAR)
	swing.approach(strike, hero, loc, start, 0.83)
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
		if tears:
			strike.parallel().tween_callback(_tear.bind(loc)).set_delay(0.08)
	else:
		strike.tween_property(flyer,"global_position",start+Vector3.UP*7.0,0.17).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		strike.parallel().tween_property(flyer,"rotation:z",-0.65,0.17)
	swing.recover(strike)
	await _play(strike)
	if flyer:
		flyer.queue_free()
	if on_card and e.cleared:
		await _delay(0.10 if tears else 0.19)
		loc.threat_card.hide()
		loc._icon.hide()
		loc._check.show()


## WIP: the halves fly on by themselves while the next step already starts.
func _tear(loc: LocationView) -> void:
	if skipping:
		return
	ThreatTear.play(board, loc)
	var session := ReleaseSessionService.lookup(self)
	if session != null:
		session.sound("whoosh", -3.0, 1.45)


func _heroic_drop(e: Dictionary) -> void:
	var loc: LocationView = board.location_views[e.location]
	var index := int(e.stamp)
	if not is_instance_valid(loc.threat_card) or index < 0 or index >= loc._stamps.size():
		return
	var stamp := loc._stamps[index]
	var plane := stamp.mesh as PlaneMesh
	var end := stamp.global_position + Vector3.UP*0.012
	if e.get("symbol") == Sym.ATTACK:
		await _attack_target(e, loc, loc.threat_card, end)
	var flyer := BoardMesh.decal(board,plane.size,board.to_local(end+Vector3.UP*4.2),ActionArt.ICONS[e.get("symbol",Sym.HEROIC)])
	var fall := create_tween()
	fall.tween_property(flyer,"global_position",end,0.16).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	await _play(fall)
	flyer.queue_free()
	stamp.show()
	var tears: bool = e.cleared and WipSettings.enabled(WipSettings.THREAT_TEAR)
	if tears:
		# The last symbol is the blow that tears the card.
		if not skipping:
			_punch()
			ComicImpact.play(hud._root,board.camera,end,ComicImpact.Kind.STRIKE,1.5,TableStyle.GOLD)
		await _delay(0.08)
		_tear(loc)
	else:
		ComicImpact.play(hud._root,board.camera,end,ComicImpact.Kind.RIPPLE,0.72,TableStyle.GOLD)
	await _delay(0.12 if tears else 0.20)
	if e.cleared:
		loc.threat_card.hide()
		loc._icon.hide()
		loc._check.show()


## Damage and printed attack requirements share the same contact timing.
## A star or move symbol still lands gently, without a punch or damage number.
func _attack_target(e: Dictionary, tile: LocationView, target: Node3D, at: Vector3) -> void:
	var enemy := target is Puck
	var hero: Puck = board.hero_pucks[e.attacker] if e.has("attacker") else null
	var swing := TableStrike.new()
	var strike := create_tween()
	swing.approach(strike, hero, tile, at, 1.08 if enemy else 0.81)
	strike.tween_callback(func() -> void:
		if e.has("before"):
			hud.story_bar.show_health(maxi(0, e.before - e.amount))
		if skipping:
			return
		_punch()
		var hit := ComicImpact.play(hud._root, board.camera, at, ComicImpact.Kind.STRIKE, 1.35, TableStyle.GOLD)
		if enemy:
			hit.show_damage = true
			hit.damage_text = "−%d" % e.amount)
	swing.recoil(strike, target, 0.35 if enemy else 0.16)
	swing.recover(strike)
	await _play(strike)


## WIP "Letzter Treffer in Zeitlupe": nothing is left to read or to wait for after it.
func _win_match(e: Dictionary, pawn: Puck) -> void:
	skipping = false
	finale = true
	await FinalBlow.play(self, e, pawn)
	finale = false
	finale_done = true
	if pawn == board.villain_puck:
		board.villain_gone = true
