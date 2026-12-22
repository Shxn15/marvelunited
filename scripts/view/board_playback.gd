class_name BoardPlayback
extends PlaybackEvents
const SixPlayback := preload("res://scripts/view/six_playback.gd")
## Cues after which damage no longer belongs to the last BAM! of the villain.
const ENDS_BAM := ["reveal", "move", "effect", "six_move", "rider_move", "rider_enter", "sentinel_move", "chaos", "stone"]
## The table of a new match is still being laid out; the first turn waits for it.
var opening: TableSetup
## A step is one part of the print together with its consequences. Only
## resume the controller after all visible results have reached their targets.


func on_turn(actor_id: String, _name: String) -> void:
	villain_turn = actor_id == game.villain.id
	skipping = false
	held.drop()
	_striker = null
	if plan:
		plan.clear()
	if _panel:
		_panel.hide()


func _input(event: InputEvent) -> void:
	if finale and event is InputEventMouseButton and event.pressed:
		skip_step()
		return
	if not can_skip() or not event is InputEventKey or event.keycode != KEY_SPACE:
		return
	# Consume key repeats and releases, including while a choice has focus.
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	skip_step()


## The layout of the table, the villain's turn and the winning hit; the short animations
## of a hero's turn just run.
func can_skip() -> bool:
	return villain_turn or finale or is_instance_valid(opening)


## Shared with the TV controller. Neither input can skip a pending choice.
func skip_step() -> void:
	if not can_skip():
		return
	if is_instance_valid(opening):
		opening.skip()
	elif hud.banner.visible:
		hud.banner.finish()
	elif game.waiting and game.pending.is_empty():
		skipping = true
		board.settle_figures()
		for child in hud._root.get_children() + board.get_children():
			if child is ComicImpact or child is ThreatTear:
				child.hide()


func enqueue(event: Dictionary) -> void:
	# Keep presentation snapshots local. The rules emit a villain hit just
	# before reducing health, and may finish the game in the very same step.
	if event.kind == "heroic_drop" or \
			(event.kind == "damage" and (event.actor == game.villain or event.actor is SixEncounter.Member or event.actor is VillainCompanion)):
		event = event.duplicate()
		var hero := game.active_hero()
		var tile: int = event.actor.location if event.kind == "damage" else event.location
		if hero and hero.location == tile and not hero.ko and not game.villain.resolving:
			event.attacker = hero.index
		if event.get("actor") == game.villain:
			event.before = game.villain.health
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
				hud.story_bar.set_revealing(true)
			"plot":
				_set_plot(e.from)
			"crisis":
				_set_crisis(e, false)
			"drop":
				board.location_views[e.location]._tokens[e.slot].hide()
			"damage":
				if e.actor is VillainCompanion and game.sentinels and e.actor in game.sentinels.units:
					board.companion_pucks[e.actor.id].show()
				if e.has("before"):
					hud.story_bar.show_health(e.before)
			"henchman_hit":
				if e.get("moving",false):
					continue
				var tile: LocationView = board.location_views[e.location]
				if is_instance_valid(tile._life):
					tile.threat_card.show()
					tile._icon.show()
					tile._check.hide()
					tile._life.text = str(int(e.health) + 1)
			"weak_spot":
				board._core.cards[e.id].show()
				board._core.slots[e.id][e.slot].hide()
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
				dash.stamp(dash.slots[e.token][e.progress-1], false)


func _run() -> void:
	while hud.banner.busy():
		await frame_passed
	while not events.is_empty():
		while board.hero_falling() and not skipping:
			await frame_passed
		var e: Dictionary = events.pop_front()
		if e.kind in ENDS_BAM or e.has("spawn_key"):
			_striker = null
		match e.kind:
			"reveal":
				if not plan:
					plan = MasterPlanView.new()
					plan.held = held
					hud._root.add_child(plan)
					plan.position = Vector2(22,Hud.TOP_H+18)
				plan.take(e.card,game.villain,hud.villain_deck)
				var flip := create_tween()
				flip.tween_property(plan,"deal",1.0,0.78)
				await _play(flip)
				hud.story_bar.set_revealing(false)
				await _delay(0.26)
			"rider_move", "rider_enter":
				await preload("res://scripts/view/horsemen/arrival.gd").play(self,e)
			"chaos", "chaos_setup", "regenerate":
				await preload("res://scripts/view/deadpool/chaos_show.gd").play(self, e)
			"stone":
				if plan:
					plan.clear()
				if _panel:
					_panel.hide()
				hud.gauntlet_view.show_stone(e, not skipping)
				await _delay(1.65)
				hud.gauntlet_view.finish_stone(e.mask)
			"sentinel_move":
				board.focus_event(e.location)
				board._place_pucks(true)
				await _pulse(e.location, 0.56, Color("#ed4878"))
			"notice":
				if e.has("sentinel"):
					var pawn: Puck = board.companion_pucks[e.sentinel]
					_show(e.title,null,e.message,true,"AKTIVIERUNGSPROTOKOLL")
					if not skipping:
						ComicImpact.play(hud._root,board.camera,pawn.global_position,ComicImpact.Kind.RIPPLE,1.3,Color("#ed4878"))
					await _delay(1.05)
				else:
					_show(e.title,null,e.message,true,"SONDERREGEL")
					await _delay(_reading_time(e.message))
			"six_move","six_bam","weak_spot","six_defeat":
				await SixPlayback.play(self,e)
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
				if e.get("moving",false):
					await preload("res://scripts/view/horsemen/arrival.gd").hit(self,e)
				else:
					await _strike(e)
			"rescue":
				await _rescue(e)
			"heroic_drop":
				await _heroic_drop(e)
			"transfer":
				await _transfer(e)
			"damage":
				if e.actor is SixEncounter.Member or e.actor == game.villain or e.actor is VillainCompanion:
					var target: Puck = board.villain_puck if e.actor == game.villain else (board.companion_pucks[e.actor.id] if e.actor is VillainCompanion else board.six_pucks[e.actor.id])
					if WipSettings.enabled(WipSettings.FINAL_BLOW) and FinalBlow.wins(game, e):
						await _win_match(e, target)
						continue
					if target.is_moving():
						target.move_to(target._move_target, false)
					var center := target.global_position + Vector3.UP * (0.83 * target.scale.y)
					await _attack_target(e, board.location_views[e.actor.location], target, center)
					if e.actor is VillainCompanion and e.actor.health == 0:
						target.hide()
				elif not skipping:
					_late_hit(e.actor)
					var session := ReleaseSessionService.lookup(self)
					if session != null:
						session.sound("hit")
					if WipSettings.enabled(WipSettings.DISCARD):
						_hero_hit(e.actor,int(e.amount))
				_show(e.actor.name,LIFE,"%d Schaden" % e.amount + _knock_out_hint(e.actor,int(e.amount)),true,"SCHADEN")
				await _pulse(e.actor.location,1.15)
			"discard_tokens":
				_show(game.locations[e.location].name,null,e.message,false,"MARKER ABLEGEN")
				await _pulse(e.location,1.35)
			"plot","crisis":
				await _counter(e)
	running = false
	game.resume_presentation()
