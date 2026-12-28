class_name BoardPlayback
extends PlaybackActions
const SixPlayback := preload("res://scripts/view/six_playback.gd")
const TableExtras := preload("res://scripts/view/table_extras.gd")
## Cues after which damage no longer belongs to the last BAM! of the villain.
const ENDS_BAM := ["reveal", "move", "effect", "six_move", "rider_move", "rider_enter", "sentinel_move", "chaos", "stone"]
## The table of a new match is still being laid out; the first turn waits for it.
var opening: TableSetup
## Results of a hero's own actions that are shown while the game goes on already.
var lanes := ActionLanes.new(self)
## A step is one part of the print together with its consequences. Only
## resume the controller after all visible results have reached their targets.


func _process(delta: float) -> void:
	super(delta)
	lanes.advance(delta)


func on_turn(actor_id: String, _name: String) -> void:
	villain_turn = actor_id == game.villain.id
	skipping = false
	held.drop()
	_striker = null
	if plan:
		plan.clear()
	if _panel:
		_panel.hide()


## For a table that is set up in the middle of the villain's turn (an online match, a recorded
## one): his plan has been revealed already.
func join_turn() -> void:
	if not game.villain.resolving:
		return
	villain_turn = true
	var at := game.storyline.rfind_custom(func(entry: Dictionary) -> bool: return entry.type == "villain" and not entry.get("facedown", false))
	if at >= 0:
		_lay_out(game.storyline[at].card)
		plan.deal = 1.0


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
	if event.kind in ["damage", "thug_hit", "henchman_hit"]:
		event.paid = hud.dock.paid()
	if not game.waiting:
		lanes.add(event)
		return
	events.append(event)
	if not running:
		running = true
		_run.call_deferred()


## Ends all that runs along at once and in its place: the table jumps to another state.
func finish_lanes() -> void:
	lanes.finish()


func prepare() -> void:
	if not game.waiting:
		skipping = false
		if _panel and not lanes.speaks():
			_panel.hide()
		if plan and game.game_over:
			plan.clear()
		if plan and plan.visible:
			plan.decider = game.away_player()
			plan.paused = true
			hud._decision.position.x = plan.position.x + plan.size.x + 22
		else:
			hud._decision.position.x = 22
	elif plan:
		plan.paused = false
	rewind_all()


## Board.sync() sees the resolved state. Hide all not-yet-landed tokens,
## and rewind counters to the first value even with multiple overflows.
func rewind_all() -> void:
	if game.waiting:
		_visible_crises = 0
		if game.villain.protected_by_location_crises:
			for loc in game.locations:
				_visible_crises += int(game.crisis_tokens.get(loc,0))
		for i in range(events.size()-1,-1,-1):
			rewind(events[i])
	lanes.rewind()


## The table as it was before this cue, apart from what the cue has shown already.
func rewind(e: Dictionary) -> void:
	var landed: bool = e.get("landed", false)
	var gone: bool = e.get("gone", false)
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
			if not gone and e.actor is VillainCompanion and (e.has("life_before") or (game.sentinels and e.actor in game.sentinels.units)):
				board.companion_pucks[e.actor.id].show()
			if e.has("life_before"):
				if not landed:
					_show_life(e.actor, e.life_before)
			elif e.has("before"):
				hud.story_bar.show_health(e.before)
		"henchman_hit":
			if e.get("moving",false):
				if e.get("along", false) and not gone:
					board.rider_pucks[e.id].show()
					if not landed:
						board.rider_pucks[e.id].get_node("RiderLife").text = str(int(e.health) + 1)
				return
			var tile: LocationView = board.location_views[e.location]
			if is_instance_valid(tile._life):
				_return_threat(tile, not gone)
				if not landed:
					tile._life.text = str(int(e.health) + 1)
		"weak_spot":
			board._core.cards[e.id].visible = not gone
			if not landed:
				board._core.slots[e.id][e.slot].hide()
		"heroic_drop":
			var tile: LocationView = board.location_views[e.location]
			if is_instance_valid(tile.threat_card) and int(e.stamp) < tile._stamps.size():
				_return_threat(tile, not gone, e.cleared)
				if not landed:
					tile._stamps[e.stamp].hide()
		"transfer":
			var dash := board._core
			if not landed:
				dash.cards[e.token].show()
				dash.stamp(dash.slots[e.token][e.progress-1], false)
		"mission_done":
			board._core.cards[e.token].visible = not gone


func _return_threat(tile: LocationView, shown: bool, beaten := true) -> void:
	if not shown:
		return
	tile.threat_card.show()
	if beaten:
		tile._icon.show()
		tile._check.hide()


func _run() -> void:
	while hud.banner.busy():
		await frame_passed
	while not events.is_empty():
		while lanes.busy() or (board.hero_falling() and not skipping):
			await frame_passed
		var e: Dictionary = events.pop_front()
		if e.kind in ENDS_BAM or e.has("spawn_key"):
			_striker = null
		await _show_cue(e)
	running = false
	game.resume_presentation()


## One result of a hero's action while the game goes on, or the way of a figure after it.
func play_along(e: Dictionary) -> void:
	match e.kind:
		"walk":
			var pawn: Puck = e.pawn
			pawn.resize(e.size)
			pawn.move_to(e.to, not skipping)
			while pawn.is_moving():
				pawn.hurry(e.tempo)
				await frame_passed
				if skipping:
					pawn.move_to(e.to, false)
		"mission_done":
			await _finish_mission(e, board._core.cards[e.token])
			if _panel and not game.waiting:
				_panel.hide()
		_:
			await _show_cue(e)


func _show_cue(e: Dictionary) -> void:
	match e.kind:
		"reveal":
			await _reveal(e.card)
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
				_show(e.title,load(e.art) if e.has("art") else null,e.message,true,e.get("stage","SONDERREGEL"))
				await _delay(_reading_time(e.message))
				if e.has("blast") and not skipping:
					ComicImpact.play(hud._root,board.camera,board.location_views[e.location].to_global(TableExtras.BOMB),ComicImpact.Kind.STRIKE,2.6,Color("#fdb813"))
					await _pulse(e.location,0.5,Color("#ee1688"))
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
			await _damage(e)
		"discard_tokens":
			_show(game.locations[e.location].name,null,e.message,false,"MARKER ABLEGEN")
			await _pulse(e.location,1.35)
		"plot","crisis":
			await _counter(e)
