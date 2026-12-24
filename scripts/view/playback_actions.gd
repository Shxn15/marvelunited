class_name PlaybackActions
extends PlaybackEvents
const TableStrike := preload("res://scripts/view/table_strike.gd")
const FinalBlow := preload("res://scripts/view/final_blow.gd")
## One animation per presentation cue of a hero's own actions: strikes, symbols on
## threats, rescues, token flights, missions and the winning hit. BoardPlayback
## (board_playback.gd) queues the cues and runs them in order on top of this.
## With WIP "Aktionen ohne Wartezeit" the same cues run along while the game goes on
## (`along`, see ActionLanes). They note what they have shown already, so that a refresh
## of the table meanwhile does not take it back: `landed` a counter or marker that has
## arrived, `lifted` a token that has left its row, `gone` a beaten card or figure.

## The hit that wins the match is playing / has been played (WIP "Letzter Treffer").
var finale := false
var finale_done := false


## The holo table answers a rescue and a heroic act at the place where it happens.
func _beat(location: int) -> void:
	if not skipping:
		board._table.pulse(BamBlow.HoloTable.Pulse.BEAT, board.location_position(location), Color("#5fdcff"))


func _note(e: Dictionary, what: String) -> void:
	if e.get("along", false):
		e[what] = true


## The token leaves its row: its shadow and the glow of a chosen target stay behind.
func _lift_off(e: Dictionary) -> void:
	_note(e, "lifted")
	if e.has("ghost"):
		for part: Node3D in e.ghost.get_children():
			part.hide()


## The figure of an enemy; null for a hero.
func pawn_of(actor: Variant) -> Puck:
	if actor is HeroState:
		return null
	if actor is VillainCompanion:
		return board.companion_pucks[actor.id]
	return board.six_pucks[actor.id] if actor is SixEncounter.Member else board.villain_puck


## The life of an enemy on the table and in the storyline, as far as its hits are shown.
func _show_life(actor: Variant, value: int) -> void:
	if actor is VillainCompanion:
		board.companion_pucks[actor.id].get_node("CompanionLife").text = str(value)
	elif actor is SixEncounter.Member:
		board._core.hp[actor.id].text = str(value)
	else:
		hud.story_bar.show_health(value)
		if is_instance_valid(board._core.health):
			board._core.health.text = str(value)


func _transfer(e: Dictionary) -> void:
	var dash := board._core
	var card: Node3D = dash.cards[e.token]
	var dest: MeshInstance3D = dash.slots[e.token][e.progress-1]
	if e.token == Sym.CIVILIAN:
		await _rescue(e,dest)
	else:
		await _fly_token(e,card,dest)
	# Running along, the completion takes its own turn (ActionLanes).
	if e.progress == e.total and not e.get("along", false):
		await _finish_mission(e,card)


func _rescue(e: Dictionary, dest: MeshInstance3D = null) -> void:
	var tile: LocationView = board.location_views[e.location]
	var flyer: MeshInstance3D = e.get("ghost")
	if flyer == null:
		# Without a place on the tile (a hostage, one from the supply) it comes from the
		# counter on the dashboard, or from this tile when there is none.
		var from: Node3D = tile._icon if board._core.scenario_token == null else board._core.scenario_token
		if e.slot >= 0:
			from = tile._tokens[e.slot]
		var start := from.global_position
		var side := LocationView.TOKEN_SIDE
		flyer = BoardMesh.plate(board,Vector3(side,0.085,side),board.to_local(start),
			0.07,Color.WHITE,MissionDashboard.TOKENS[Sym.CIVILIAN])
	_lift_off(e)
	_beat(e.location)
	var light := HoloMoves.on()
	var fx: MissionEffects = null if light else MissionEffects.attach(hud._root,board.camera)
	var flight := HoloMoves.rescue(self,flyer,dest) if light else fx.rescue(flyer,dest)
	flight.parallel().tween_callback(_note.bind(e,"landed")).set_delay(HoloMoves.rescue_time() if light else MissionEffects.LAND)
	# The rules already compacted the row. Let the neighbours slide into
	# the vacated space only after the civilian has lifted off the board.
	# While the game goes on, they stay where they are aimed at (LocationView.vacate()).
	for i in range(e.slot if e.slot >= 0 and not e.has("ghost") else tile._tokens.size(),tile._tokens.size()-1):
		var other := tile._tokens[i]
		if not other.visible:
			break
		var home := other.position
		other.position = tile._tokens[i+1].position
		flight.parallel().tween_property(other,"position",home,0.17).set_delay(0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _play(flight, e)
	flyer.queue_free()
	if fx != null:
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
		0.07,Color.WHITE,LocationView.TOKENS[e.piece] if e.has("piece") else MissionDashboard.TOKENS[e.token])
	if partner:
		BoardMesh.plate(flyer,Vector3(side,0.085,side),Vector3(-side*1.2,0,0),0.07,Color.WHITE,partner)
	var end := dest.global_position+Vector3.UP*0.055
	var final_size: float = dest.mesh.size.x / side
	var fly := create_tween()
	var comic: bool = e.token == Sym.THUG
	var light := HoloMoves.on()
	if light:
		fly.kill()
		fly = HoloMoves.drive(self,flyer,start,dest,comic)
	elif comic:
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
	await _play(fly, e)
	flyer.queue_free()
	board._core.stamp(dest, true)
	_note(e, "landed")
	if light:
		HoloMoves.arrive(self,dest,false)
	if comic:
		var original_y := card.position.y
		if not light:
			ComicImpact.play(hud._root,board.camera,end,ComicImpact.Kind.LAND,1.08,TableStyle.GOLD)
		var recoil := create_tween()
		recoil.tween_property(card,"position:y",original_y-0.065,0.035).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		recoil.tween_property(card,"position:y",original_y,0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await _play(recoil, e)


func _finish_mission(e: Dictionary, card: Node3D) -> void:
	var rewards: Array = game.scenario.get("mission_rewards",[])
	var number: int = e.get("number", game.missions_completed)
	var message := ""
	if number > 0 and number <= rewards.size():
		message = rewards[number-1].get("text", "")
	# The celebration names the reward too; without waiting there is one of them, not both.
	if not e.get("along", false) or not WipSettings.enabled(WipSettings.MISSION_CELEBRATION):
		_show("Mission erfüllt",MissionDashboard.TOKENS[e.token],message,true)
	var fx := MissionEffects.attach(hud._root,board.camera)
	var leave := fx.complete(card)
	leave.parallel().tween_callback(_note.bind(e,"gone")).set_delay(MissionEffects.GONE)
	await _play(leave, e)
	fx.queue_free()
	if WipSettings.enabled(WipSettings.MISSION_CELEBRATION) and not skipping:
		await _celebrate(e)


## The symbol that pays for the blow is there when the hero hits.
func _throw_symbol(e: Dictionary, at: Vector3, seconds: float) -> void:
	if not skipping:
		SymbolThrow.fly(hud._root, e.get("paid", {}), board.camera.unproject_position.bind(at), seconds / float(e.get("tempo", 1.0)))


func _strike(e: Dictionary) -> void:
	var loc: LocationView = board.location_views[e.location]
	var on_card: bool = e.kind == "henchman_hit"
	var start: Vector3
	var flyer: MeshInstance3D = e.get("ghost")
	if on_card:
		if not is_instance_valid(loc._life):
			return
		start = loc.henchman_target()
	elif flyer != null:
		start = flyer.global_position + Vector3.UP*0.068
	else:
		if int(e.slot) < 0 or int(e.slot) >= loc._tokens.size():
			return
		# A second token may already occupy this compacted slot.
		start = loc._tokens[e.slot].global_position + Vector3.UP*0.068
		var side := LocationView.TOKEN_SIDE
		flyer = BoardMesh.plate(board,Vector3(side,0.09,side),board.to_local(start-Vector3.UP*0.05),
			0.09,Color.WHITE,LocationView.TOKENS[e.get("piece", Sym.THUG)])

	# A ranged attack lands directly on the print. Never move a distant
	# hero onto the target location for the sake of the animation.
	var hero: Puck = board.hero_pucks[e.hero] if e.hero >= 0 else null
	var swing := TableStrike.new()
	var strike := create_tween()
	var tears: bool = on_card and e.cleared and WipSettings.enabled(WipSettings.THREAT_TEAR)
	var light := HoloMoves.on()
	swing.approach(strike, hero, loc, start, 0.83)
	_throw_symbol(e, start, swing.seconds())
	strike.tween_callback(func() -> void:
		_punch()
		_impact(start, 1.05 if on_card else 0.95, 1.12 if on_card else 1.58, Color("#ffb527"), "−1" if on_card else "")
		if on_card:
			loc._life.text = str(e.health)
			loc._life.modulate = Color("#ff8e69")
			_note(e, "landed")
		else:
			_lift_off(e)
	)
	if on_card:
		var life := loc._life
		var original := life.scale
		strike.tween_property(life,"scale",original*1.52,0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		strike.parallel().tween_property(life,"modulate",Color.WHITE,0.23)
		strike.parallel().tween_property(life,"scale",original,0.17).from(original*1.52).set_delay(0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if tears:
			strike.parallel().tween_callback(_tear.bind(loc)).set_delay(0.08)
	elif light:
		HoloMoves.throw_up(strike,flyer,flyer.global_position)
	else:
		strike.tween_property(flyer,"global_position",start+Vector3.UP*7.0,0.17).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		strike.parallel().tween_property(flyer,"rotation:z",-0.65,0.17)
	swing.recover(strike)
	await _play(strike, e)
	if flyer:
		flyer.queue_free()
	if on_card and e.cleared:
		await _delay(0.10 if tears else 0.19, e)
		_remove_threat(e, loc)


func _remove_threat(e: Dictionary, loc: LocationView) -> void:
	loc.threat_card.hide()
	loc._icon.hide()
	loc._check.show()
	_note(e, "gone")
	var place: LocationState = game.locations[loc.index]
	if place.end_of_turn_available() and EndSecrets.uncover(place) and not skipping:
		UnlockNote.play(hud._root, board, place)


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
	if loc.has_pieces():
		await _drop_piece(e, loc, index)
		return
	var stamp := loc._stamps[index] as MeshInstance3D
	var plane := stamp.mesh as PlaneMesh
	var end := stamp.global_position + Vector3.UP*0.012
	if e.get("symbol") == Sym.ATTACK:
		await _attack_target(e, loc, loc.threat_card, end)
	var flyer := BoardMesh.decal(board,plane.size,board.to_local(end+Vector3.UP*4.2),ActionArt.ICONS[e.get("symbol",Sym.HEROIC)])
	var fall := create_tween()
	fall.tween_property(flyer,"global_position",end,0.16).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	await _play(fall, e)
	flyer.queue_free()
	stamp.show()
	_note(e, "landed")
	_beat(e.location)
	var tears: bool = e.cleared and WipSettings.enabled(WipSettings.THREAT_TEAR)
	if tears:
		# The last symbol is the blow that tears the card.
		if not skipping:
			_punch()
			_impact(end, 1.2, 1.5, TableStyle.GOLD)
		await _delay(0.08, e)
		_tear(loc)
	else:
		ComicImpact.play(hud._root,board.camera,end,ComicImpact.Kind.RIPPLE,0.72,TableStyle.GOLD)
	await _delay(0.12 if tears else 0.20, e)
	if e.cleared:
		_remove_threat(e, loc)


## WIP "Symbole als Spielsteine": the piece is stamped onto its field and the card jumps. One
## symbol only glitters; the great effect is kept for the beaten card.
func _drop_piece(e: Dictionary, loc: LocationView, field: int) -> void:
	var hero: Puck = board.hero_pucks[e.attacker] if e.has("attacker") else null
	var drop := SymbolDrop.launch(board, loc, field, hero)
	var flight := create_tween()
	flight.tween_property(drop, "way", 1.0, studio_profile.stein_dauer)
	await _play(flight, e)
	drop.queue_free()
	loc._stamps[field].show()
	_note(e, "landed")
	_beat(e.location)
	var at := loc.piece_at_rest(field).origin + Vector3.UP * studio_profile.stein_dicke
	var color: Color = ActionArt.COLORS.get(e.get("symbol", ""), TableStyle.GOLD)
	if not skipping:
		var session := ReleaseSessionService.lookup(self)
		if session != null:
			session.sound("symbol_set", studio_profile.stein_lautstaerke)
		loc.jolt(field)
		if e.cleared:
			_punch()
			_impact(at, 1.2, 1.7, color)
		else:
			loc.glint(field)
			ComicImpact.play(hud._root, board.camera, at, ComicImpact.Kind.GLINT, 0.74, color)
	if e.cleared and WipSettings.enabled(WipSettings.THREAT_TEAR):
		await _delay(0.08, e)
		_tear(loc)
	await _delay(0.12, e)
	if e.cleared:
		_remove_threat(e, loc)


## Damage to an enemy is a strike of the hero next to it. The damage to a hero has long been
## named (BAM!, a threat); he only shows the hit.
func _damage(e: Dictionary) -> void:
	var along: bool = e.get("along", false)
	var target := pawn_of(e.actor)
	if target != null:
		if not along and WipSettings.enabled(WipSettings.FINAL_BLOW) and FinalBlow.wins(game, e):
			await _win_match(e, target)
			return
		if target.is_moving():
			target.move_to(target._move_target, false)
		var center := target.global_position + Vector3.UP * (0.83 * target.scale.y)
		await _attack_target(e, board.location_views[e.get("tile", e.actor.location)], target, center)
		if e.actor is VillainCompanion and int(e.get("life_after", e.actor.health)) == 0:
			target.hide()
			_note(e, "gone")
	elif not skipping:
		_late_hit(e.actor)
		var session := ReleaseSessionService.lookup(self)
		if session != null:
			session.sound("hit")
		if WipSettings.enabled(WipSettings.DISCARD):
			_hero_hit(e.actor,int(e.amount))
	if along:
		return
	_show(e.actor.name,LIFE,"%d Schaden" % e.amount + _knock_out_hint(e.actor,int(e.amount)),true,"SCHADEN")
	await _pulse(e.actor.location,1.15)


## Damage and printed attack requirements share the same contact timing.
## A star or move symbol still lands gently, without a punch or damage number.
func _attack_target(e: Dictionary, tile: LocationView, target: Node3D, at: Vector3) -> void:
	var enemy := target is Puck
	var hero: Puck = board.hero_pucks[e.attacker] if e.has("attacker") else null
	var swing := TableStrike.new()
	var strike := create_tween()
	swing.approach(strike, hero, tile, at, 1.08 if enemy else 0.81)
	_throw_symbol(e, at, swing.seconds())
	strike.tween_callback(func() -> void:
		if e.has("life_after"):
			_show_life(e.actor, e.life_after)
			_note(e, "landed")
		elif e.has("before"):
			hud.story_bar.show_health(maxi(0, e.before - e.amount))
		if skipping:
			return
		_punch()
		_impact(at, 1.25 if enemy else 1.0, 1.35, TableStyle.GOLD, "−%d" % e.amount if enemy else "", target as Puck))
	swing.recoil(strike, target, 0.35 if enemy else 0.16)
	swing.recover(strike)
	await _play(strike, e)


## WIP "Letzter Treffer in Zeitlupe": nothing is left to read or to wait for after it.
func _win_match(e: Dictionary, pawn: Puck) -> void:
	skipping = false
	finale = true
	_throw_symbol(e, pawn.global_position + Vector3.UP * 0.83 * pawn.scale.y, FinalBlow.CONTACT)
	await FinalBlow.play(self, e, pawn)
	finale = false
	finale_done = true
	if pawn == board.villain_puck:
		board.villain_gone = true
