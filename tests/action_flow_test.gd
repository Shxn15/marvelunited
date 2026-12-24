extends "res://tests/wip_scene.gd"
## WIP "Aktionen ohne Wartezeit" (ActionFlow, ActionLanes) in the real scene: the rules go on
## while the results of earlier actions are still shown. Nothing is spent or hit twice,
## nothing is left out, and in the end the table shows exactly what the rules say.
## godot --headless --path . --script res://tests/action_flow_test.gd

const SKIM := 40.0
const FAST := 4.0

var hero: HeroState
var loc: LocationState
var tile: LocationView
var pawn: Puck
## Seen while _watch() ran.
var _blows := 0
var _rescues := 0
var _both := false


## The active hero has played a card and stands at `tokens` with plenty of symbols.
func _stage(tokens: Array, villain := "ultron") -> void:
	Engine.time_scale = SKIM
	await _start_paced(villain)
	g.perform({"kind": "play", "index": 0})
	await _settle()
	Engine.time_scale = FAST
	for i in 3:
		await process_frame
	hud.flights.finish_all()
	hero = g.active_hero()
	pawn = board.hero_pucks[hero.index]
	_supply(tokens)


func _supply(tokens: Array) -> void:
	loc = g.locations[hero.location]
	tile = board.location_views[loc.index]
	loc.tokens.assign(tokens)
	loc.marked_slots.clear()
	g.turn.pool = {Sym.MOVE: 9, Sym.ATTACK: 9, Sym.HEROIC: 9}
	g.turn.spent = {}
	g.process()


func _screen(world: Vector3) -> Vector2:
	return board.camera.unproject_position(world)


func _spent(sym: String) -> int:
	return int(g.turn.spent.get(sym, 0))


func _token_at(slot: int) -> Vector2:
	return _screen(tile._tokens[slot].global_position + Vector3.UP * (LocationView.TOKEN_Y - 0.086))


func _ghosts() -> Array:
	return main.playback.lanes._lanes.filter(func(l: Variant) -> bool: return is_instance_valid(l.event.get("ghost"))) \
		.map(func(l: Variant) -> Node3D: return l.event.ghost)


## Runs until everything is shown and counts what is seen on the way.
func _watch() -> void:
	var blows := {}
	var flights := {}
	_both = false
	for frame in 4000:
		await process_frame
		var strikes := false
		var rescues := false
		for fx in board.get_children():
			if fx is HoloHit and fx.power > 0.9:
				blows[fx.get_instance_id()] = true
				strikes = true
			if _leads_home(fx):
				flights[fx.get_instance_id()] = true
				rescues = true
		_both = _both or (strikes and rescues)
		if not g.waiting and not g.flow_open:
			_blows = blows.size()
			_rescues = flights.size()
			return
	assert(false, "The animations do not come to an end.")


## The light of a rescued civilian on the way to the mission.
func _leads_home(fx: Node) -> bool:
	return fx is LightTrail and fx._ink.get_shader_parameter("tint") == HoloHit.ICE


## Everything the table shows of the rules.
func _picture() -> Array:
	var seen := []
	for view: LocationView in board.location_views:
		for i in view._tokens.size():
			var token := view._tokens[i]
			var ink: StandardMaterial3D = token.get_surface_override_material(0)
			seen.append(["token", view.index, i, token.visible, token.position.snappedf(0.001), ink.albedo_texture if token.visible else null])
		var card := view.threat_card
		seen.append(["threat", view.index, card != null and card.visible, view._icon.visible, view._check.visible])
		if card != null and card.visible:
			seen.append(["stamps", view.index, card.transform.origin.snappedf(0.001), view._stamps.map(func(s: Node3D) -> bool: return s.visible),
				view._life.text if is_instance_valid(view._life) else ""])
	for figure: Puck in board.figures():
		seen.append(["figure", figure.display_name, figure.visible])
		if figure.visible:
			seen.append([figure.position.snappedf(0.001), figure.scale.snappedf(0.001), figure.rotation.snappedf(0.001)])
	for key in board._core.cards:
		var mission: Node3D = board._core.cards[key]
		seen.append(["mission", key, mission.visible, mission.position.snappedf(0.001)])
	for key in board._core.slots:
		seen.append(["slots", key, board._core.slots[key].map(func(s: MeshInstance3D) -> Array:
			return [s.visible, s.material_override.albedo_color if s.material_override is StandardMaterial3D else null])])
	seen.append(hud.story_bar._life.text)
	return seen


## Until every figure stands.
func _rest() -> void:
	while board.figures().any(func(p: Puck) -> bool: return p.is_moving()):
		await process_frame


## The table at rest looks as if it had just been laid out from the rules.
func _check_table() -> void:
	assert(_ghosts().is_empty() and main.playback.lanes._rows.is_empty() and not main.playback.lanes.busy())
	for figure: Puck in board.figures():
		assert(figure.claims == 0)
	await _rest()
	var seen := _picture()
	board.sync(false)
	hud.refresh()
	main.playback.prepare()
	var laid := _picture()
	for i in laid.size():
		assert(seen[i] == laid[i], "%s instead of %s" % [seen[i], laid[i]])


## The example of the request: beat a thug and rescue the civilian without waiting.
func _check_both() -> void:
	await _stage([Sym.THUG, Sym.CIVILIAN, Sym.THUG])
	var far := tile._tokens[2].position.x
	g.perform({"kind": "attack_thug", "slot": 0})
	assert(not g.waiting and g.flow_open and not g.is_busy() and hud.dock.visible)
	g.perform({"kind": "rescue", "slot": 0})
	assert(loc.tokens == [Sym.THUG] and _spent(Sym.ATTACK) == 1 and _spent(Sym.HEROIC) == 1)
	assert(g.missions[0].progress == 1 and g.missions[1].progress == 1)
	# Both targets stay in sight until they are hit, and the third token keeps its place.
	assert(_ghosts().size() == 2 and tile._tokens[0].visible and not tile._tokens[1].visible)
	assert(is_equal_approx(tile._tokens[0].position.x, far))
	assert(board._core.slots.thug[0].material_override.albedo_color == MissionDashboard.PRINT)
	await _watch()
	assert(_blows == 1 and _rescues == 1 and _both)
	assert(board._core.slots.thug[0].material_override.albedo_color == Color.WHITE)
	await _check_table()
	# Off: the rules wait for the first one.
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, false)
	_supply([Sym.THUG, Sym.CIVILIAN])
	g.perform({"kind": "attack_thug", "slot": 0})
	assert(g.waiting and g.get_actions().is_empty() and _ghosts().is_empty())
	g.perform({"kind": "rescue", "slot": 0})
	assert(loc.tokens == [Sym.CIVILIAN])
	await _settle()
	await _check_table()


## Fast clicks: one click, one action. The gap of a taken token swallows the second one.
func _check_clicks() -> void:
	await _stage([Sym.THUG, Sym.THUG, Sym.CIVILIAN])
	Engine.time_scale = 1
	await process_frame
	var focus := board._calm_target
	var first := _token_at(0)
	var second := _token_at(1)
	var last := _token_at(2)
	_click(first)
	_click(first)
	assert(loc.tokens == [Sym.THUG, Sym.CIVILIAN] and _spent(Sym.ATTACK) == 1)
	_click(second)
	_click(first)
	_click(second)
	_click(last)
	_click(last)
	assert(loc.tokens.is_empty() and _spent(Sym.ATTACK) == 2 and _spent(Sym.HEROIC) == 1)
	assert(board._calm_target == focus)
	await _watch()
	assert(_blows == 2 and _rescues == 1)
	await _check_table()
	# The villain stays: a double click is one attack, a later click the next one.
	hero.location = g.villain.location
	g.villain_damageable = true
	g.process()
	await _rest()
	var life := g.villain.health
	var villain := _screen(board.villain_puck.global_position + Vector3.UP * 0.8 * board.villain_puck.scale.y)
	_click(villain)
	_click(villain)
	assert(g.villain.health == life - 1 and hud.story_bar._life.text.begins_with("%d/" % life))
	# The guard counts real time. The animation crawls meanwhile: it has to be open still,
	# however busy the computer is.
	Engine.time_scale = 0.1
	var free_at := Time.get_ticks_msec() + int(BoardView.studio_profile.doppelklick_sperre * 1000.0) + 30
	while Time.get_ticks_msec() < free_at:
		await process_frame
	Engine.time_scale = 1
	assert(g.flow_open)
	_click(villain)
	assert(g.villain.health == life - 2 and _spent(Sym.ATTACK) == 4)
	await _watch()
	assert(hud.story_bar._life.text.begins_with("%d/" % (life - 2)))
	# The same for a symbol in the dock.
	_supply([Sym.THUG, Sym.THUG])
	hero.location = (g.villain.location + 1) % g.locations.size()
	_supply([Sym.THUG, Sym.THUG])
	loc.threat = null
	g.process()
	hud.dock._press(Sym.HEROIC)
	hud.dock.clear_choices()
	loc.tokens.assign([Sym.CIVILIAN, Sym.CIVILIAN])
	g.process()
	var rescued: int = g.missions[0].progress
	hud.dock._press(Sym.HEROIC)
	assert(g.missions[0].progress == rescued, "Still the same double click.")
	Engine.time_scale = FAST
	await _watch()
	await _check_table()


## Walk, strike there, walk on and rescue there, all clicked at once: one after the other.
func _check_chain() -> void:
	await _stage([])
	var start := hero.location
	var n := g.locations.size()
	var middle := (start + 1) % n
	var goal := (start + 2) % n
	g.locations[middle].tokens.assign([Sym.THUG])
	g.locations[goal].tokens.assign([Sym.CIVILIAN])
	g.process()
	g.perform({"kind": "move", "to": middle})
	g.perform({"kind": "attack_thug", "slot": 0})
	g.perform({"kind": "move", "to": goal})
	g.perform({"kind": "rescue", "slot": 0})
	assert(hero.location == goal and _ghosts().size() == 2 and g.flow_open)
	var ghost: Node3D = _ghosts()[0]
	var nearest := 99.0
	var rescued_from := -1.0
	for frame in 4000:
		await process_frame
		nearest = minf(nearest, pawn.position.distance_to(board.location_position(middle)))
		if is_instance_valid(ghost) and ghost.get_child(0).visible:
			assert(pawn.position.distance_to(board.location_position(goal)) > 4.0, "The hero left before the blow.")
		for fx in board.get_children():
			if _leads_home(fx) and rescued_from < 0.0:
				rescued_from = pawn.position.distance_to(board.location_position(goal))
		if not g.flow_open:
			break
	assert(nearest < 3.0 and rescued_from >= 0.0 and rescued_from < 3.0, "%f %f" % [nearest, rescued_from])
	await _check_table()


## A decision, the end of the turn and the winning hit come after what is still shown.
func _check_order() -> void:
	await _stage([Sym.THUG, Sym.CIVILIAN])
	g.perform({"kind": "attack_thug", "slot": 0})
	g._add_steps([func() -> void:
		g.ask("Test?", [{"label": "Ja", "value": 1}, {"label": "Nein", "value": 2}], func(_v: Variant) -> void: pass)])
	g.process()
	assert(g.waiting and not g.pending.is_empty() and not hud._decision.visible)
	await _watch()
	assert(_blows == 1 and hud._decision.visible)
	g.resolve_choice(0)
	assert(not g.is_busy())
	var turns := []
	var log_turn := func(id: String, _name: String) -> void:
		turns.append(id)
		assert(_ghosts().is_empty(), "The next turn begins before the last action is shown.")
	g.turn_started.connect(log_turn)
	g.perform({"kind": "rescue", "slot": 0})
	g.perform({"kind": "end_turn", "use_location": false})
	assert(g.waiting and turns.is_empty())
	await _settle()
	assert(turns.size() >= 1)
	g.turn_started.disconnect(log_turn)
	await _stop()
	# The last hit of the match waits for the one before.
	await _stage([Sym.THUG])
	hero.location = g.villain.location
	_supply([Sym.THUG])
	g.villain_damageable = true
	g.villain.health = 1
	g.process()
	await _rest()
	g.perform({"kind": "attack_thug", "slot": 0})
	g.perform({"kind": "attack_villain"})
	assert(g.game_over and g.won and g.waiting and not hud._overlay.visible and _ghosts().size() == 1)
	for frame in 4000:
		await process_frame
		if not _ghosts().is_empty():
			assert(not main.playback.finale)
		if not g.waiting:
			break
	assert(hud._overlay.visible)


## Undo and training end what is shown at once and leave nothing behind.
func _check_undo() -> void:
	await _stage([Sym.THUG, Sym.CIVILIAN, Sym.THUG])
	var before := _picture()
	g.perform({"kind": "attack_thug", "slot": 0})
	g.perform({"kind": "rescue", "slot": 0})
	# A slow frame right after the new table must not show both hits already.
	var pace := Engine.time_scale
	Engine.time_scale = 0.02
	for i in 3:
		await process_frame
	Engine.time_scale = pace
	assert(_ghosts().size() == 2)
	for i in 2:
		assert(TurnUndo.can_undo(g))
		TurnUndo.undo(g)
	assert(loc.tokens == [Sym.THUG, Sym.CIVILIAN, Sym.THUG] and not g.flow_open and _ghosts().is_empty())
	await process_frame
	assert(_picture() == before)
	await _check_table()
	g.perform({"kind": "attack_thug", "slot": 0})
	await process_frame
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, false)
	assert(not g.flowing and not g.flow_open and _ghosts().is_empty())
	await _check_table()


## A beaten threat stays on the table until the blow, even if the next one is there already.
func _check_threats() -> void:
	await _stage([])
	var card := func(health: int, needs := {}) -> ThreatCard:
		return ThreatCard.from_dict({"id": "test_%d" % randi(), "name": "Test", "text": "Text", "henchman": health > 0,
			"health": maxi(1, health), "requirements": needs})
	loc.threat = card.call(2)
	g.process()
	g.perform({"kind": "threat", "symbol": Sym.ATTACK})
	g.perform({"kind": "threat", "symbol": Sym.ATTACK})
	assert(not loc.has_active_threat() and tile._life.text == "2" and tile.threat_card.visible and tile.card_held)
	var old := tile.threat_card
	loc.threat = card.call(0, {Sym.HEROIC: 2, Sym.ATTACK: 1})
	g.process()
	assert(tile.threat_card == old and old.visible and tile._life.text == "2" and not tile._threat_glow.visible)
	await _watch()
	assert(_blows == 2 and tile.threat_card != old and tile.threat_card.visible and tile._stamps.size() == 3)
	await _check_table()
	for symbol in [Sym.HEROIC, Sym.ATTACK, Sym.HEROIC]:
		assert(not g.waiting)
		g.perform({"kind": "threat", "symbol": symbol})
	assert(not loc.has_active_threat() and tile._stamps.all(func(s: Node3D) -> bool: return not s.visible))
	await _watch()
	assert(not tile.threat_card.visible and tile._check.visible)
	await _check_table()


## The dashboard of the Six counts each hit down when it lands, also one that is harder than
## the life that is left. The last symbol of a weak spot takes its card away.
func _check_six() -> void:
	await _stage([], "sinister_six")
	var six := g.six
	var member: SixEncounter.Member = six.members.values().filter(func(m: SixEncounter.Member) -> bool:
		return m.location >= 0 and m.health >= 2).front()
	hero.location = member.location
	_supply([])
	var dash := board._core
	var shown: Label3D = dash.hp[member.id]
	for symbol: String in member.symbols:
		g.turn.pool[symbol] = 9
		g.perform({"kind": "weak_spot", "id": member.id, "symbol": symbol})
	assert(member.vulnerable() and dash.cards[member.id].visible)
	member.health = 2
	g.process()
	assert(shown.text == "2")
	six.hit(g, member.id, 1)
	six.hit(g, member.id, 3)
	g.process()
	assert(member.health == 0 and shown.text == "2" and not g.waiting)
	var steps := []
	for frame in 4000:
		await process_frame
		if steps.is_empty() or steps.back() != shown.text:
			steps.append(shown.text)
		if not g.waiting and not g.flow_open:
			break
	assert(steps == ["2", "1", "0"], str(steps))
	assert(not dash.cards[member.id].visible and g.villain.health == 5)
	await _check_table()


## The same clicks lead to the same table, with and without waiting.
func _check_same_result() -> void:
	var results := []
	for along: bool in [true, false]:
		WipSettings.set_enabled(WipSettings.ACTION_FLOW, along)
		await _stage([Sym.THUG, Sym.CIVILIAN, Sym.THUG])
		assert(g.flowing == along)
		for action: Dictionary in [{"kind": "attack_thug", "slot": 2}, {"kind": "rescue", "slot": 1}, {"kind": "move", "to": (hero.location + 1) % 6},
				{"kind": "end_turn", "use_location": false}]:
			g.perform(action)
			if not along:
				await _settle()
		await _settle()
		await _rest()
		results.append([g.log_lines.duplicate(), _picture()])
		await _stop()
	assert(results[0][0] == results[1][0] and results[0][1] == results[1][1])
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, true)


func run() -> void:
	WipSettings.use_defaults()
	for check in [_check_both, _check_clicks, _check_chain, _check_order, _check_undo, _check_threats, _check_six]:
		await check.call()
		await _stop()
		WipSettings.use_defaults()
	await _check_same_result()
	Engine.time_scale = 1
	print("ACTION_FLOW_OK")
	quit()
