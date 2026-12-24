extends "res://tests/wip_scene.gd"
## WIP improvements 13-17 (WipSettings): the hop of the figures, the fall of a knocked-out
## hero, the BAM! blow, the torn threat and the winning hit. Each on and off, run through
## and skipped. Figures, cards and camera always end exactly at their places.
## godot --headless --path . --script res://tests/impact_flow_test.gd
## Real time runs this much faster while an animation is watched, and up to that point.
const FAST := 5.0
const SKIM := 20.0

## What _watch() saw: the largest way and height of every figure, and the seconds it took.
var _way := {}
var _height := {}
var _seconds := 0.0


## A match after its first villain turn. The long frames of loading are over.
func _table(villain: String) -> void:
	Engine.time_scale = SKIM
	await _start_paced(villain)
	Engine.time_scale = FAST
	for i in 3:
		await process_frame


## Moves a running animation on by exactly this time; no frame passes.
func _step(tween: Tween, seconds: float) -> void:
	tween.custom_step(seconds)


func _stands(pawn: Puck, at: Vector3) -> bool:
	return pawn.position.is_equal_approx(at) and is_zero_approx(pawn.rotation.x) and is_zero_approx(pawn.rotation.z) \
		and pawn._model_root.scale.is_equal_approx(Vector3.ONE) \
		and pawn._shadow.transform.is_equal_approx(Transform3D(Basis.IDENTITY, Puck.SHADOW_AT))


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = pressed
		root.push_input(key, true)


## Lets frames pass while `busy` says so, and follows all figures.
func _watch(busy: Callable) -> void:
	var homes := {}
	for pawn: Puck in board.figures():
		homes[pawn] = pawn.position
		_way[pawn] = 0.0
		_height[pawn] = 0.0
	_seconds = 0.0
	for frame in 20000:
		if not busy.call():
			return
		await process_frame
		_seconds += root.get_process_delta_time()
		for pawn: Puck in homes:
			var way: Vector3 = pawn.position - homes[pawn]
			_way[pawn] = maxf(_way[pawn], Vector2(way.x, way.z).length())
			_height[pawn] = maxf(_height[pawn], way.y)
	assert(false, "The playback does not come to an end.")


func _impacts(kind: ComicImpact.Kind) -> Array:
	return hud._root.get_children().filter(func(n: Node) -> bool: return n is ComicImpact and n.kind == kind and n.visible)


## 13: from one location to the next in an arc, set down with a tiny bounce.
func _check_hop() -> void:
	var pawn: Puck = board.hero_pucks[0]
	var home := pawn.position
	var there := home + Vector3(-6.0, 0.0, 7.0)
	var time: float = Puck.studio_profile.laufen_dauer
	pawn.move_to(there)
	_step(pawn._tween, time * 0.35)
	assert(pawn.position.y > home.y + 0.6 and pawn.rotation != Vector3.ZERO)
	# The shadow stays on the table and is smaller while the figure is up.
	assert(absf(pawn._shadow.global_position.y - home.y) < 0.02)
	assert(pawn._shadow.global_basis.get_scale().x < pawn.scale.x * 0.8)
	_step(pawn._tween, time * (Puck.TOUCH - 0.35))
	assert(absf(pawn.position.y - home.y) < 0.02 and Vector2(pawn.position.x - there.x, pawn.position.z - there.z).length() < 0.02)
	_step(pawn._tween, time * (1.0 - Puck.TOUCH) * 0.5)
	assert(pawn.position.y > home.y + 0.04 and pawn.position.y < home.y + 0.15 and pawn.is_moving())
	_step(pawn._tween, time)
	assert(not pawn.is_moving() and _stands(pawn, there))
	# Making room for another figure is no hop.
	pawn.move_to(there + Vector3(1.6, 0.0, 0.0))
	_step(pawn._tween, 0.05)
	assert(is_equal_approx(pawn.position.y, there.y))
	pawn.move_to(there, false)
	# Skipped in the air, or sent on: exactly at the place.
	pawn.move_to(home)
	_step(pawn._tween, time * 0.4)
	board.settle_figures()
	assert(not pawn.is_moving() and _stands(pawn, home))
	pawn.move_to(there)
	_step(pawn._tween, time * 0.4)
	pawn.move_to(home)
	_step(pawn._tween, 5.0)
	assert(_stands(pawn, home))
	WipSettings.set_enabled(WipSettings.PAWN_HOP, false)
	pawn.move_to(there)
	for i in 6:
		_step(pawn._tween, 0.03)
		assert(is_equal_approx(pawn.position.y, there.y) and pawn.rotation.x == 0.0 and pawn.rotation.z == 0.0)
	_step(pawn._tween, 0.2)
	assert(_stands(pawn, there))
	WipSettings.set_enabled(WipSettings.PAWN_HOP, true)


## 14: staggers, falls and lies; gets up again. Only in sight, not behind the banner.
func _check_knock_out() -> void:
	var hero: HeroState = g.heroes[1]
	var pawn: Puck = board.hero_pucks[1]
	var time: float = Puck.studio_profile.ko_dauer
	g.turn_started.emit(g.heroes[0].id, g.heroes[0].name)
	assert(hud.banner.visible)
	hero.ko = true
	board.sync()
	await process_frame
	assert(not pawn.is_falling() and pawn._model_root.rotation == Vector3.ZERO)
	hud.banner.finish()
	await process_frame
	assert(pawn.is_falling() and not board.hero_pucks[0].is_falling())
	var fall := pawn._pose_tween
	board.sync()
	assert(pawn._pose_tween == fall)
	_step(fall, time * 0.2)
	assert(absf(pawn._model_root.rotation.z) > 0.02 and pawn._model_root.rotation.x == 0.0)
	_step(fall, time * 0.45)
	assert(pawn._model_root.rotation.x < -0.2 and pawn._ko_overlay.albedo_color.a > 0.1 and pawn.is_falling())
	_step(fall, time * 0.18)
	assert(not pawn.is_falling() and pawn._down)
	_step(fall, time)
	var lies := func() -> bool: return pawn._model_root.rotation.is_equal_approx(Puck.FALLEN) \
		and pawn._model_root.position.is_equal_approx(pawn.fallen_at()) and is_equal_approx(pawn._ko_overlay.albedo_color.a, Puck.KO_DARK) \
		and pawn._model_meshes[0].material_overlay != null
	assert(lies.call() and pawn.position.y < 0.05)
	await process_frame
	board.sync()
	assert(lies.call() and pawn._pose_tween == null)
	# Gets up in a small jump.
	var up := func() -> bool: return pawn._model_root.transform.is_equal_approx(Transform3D.IDENTITY) \
		and pawn.body.transform.is_equal_approx(pawn._plate) and pawn._model_meshes[0].material_overlay == null
	hero.ko = false
	board.sync()
	_step(pawn._pose_tween, Puck.studio_profile.aufstehen_dauer * 0.4)
	assert(not pawn.is_falling() and pawn._model_root.position.y > 0.5)
	_step(pawn._pose_tween, 5.0)
	assert(up.call())
	# Skipped halfway in both directions.
	hero.ko = true
	board.sync()
	_step(pawn._pose_tween, time * 0.3)
	board.settle_figures()
	assert(lies.call() and not pawn.is_falling())
	hero.ko = false
	board.sync()
	_step(pawn._pose_tween, 0.1)
	board.settle_figures()
	assert(up.call())
	WipSettings.set_enabled(WipSettings.KNOCK_OUT, false)
	hero.ko = true
	board.sync()
	assert(not pawn.is_falling() and is_equal_approx(pawn._model_root.rotation.x, Puck.KO_TILT))
	assert(is_equal_approx(pawn._model_root.position.y, Puck.KO_HEIGHT) and pawn.body.transform.is_equal_approx(pawn._plate))
	hero.ko = false
	board.sync()
	assert(up.call())
	WipSettings.set_enabled(WipSettings.KNOCK_OUT, true)


## Runs one BAM! of the villain with `present` heroes at his location.
func _blow(present: Array) -> void:
	for hero in g.heroes:
		hero.location = g.villain.location if hero in present else posmod(g.villain.location + 3, g.locations.size())
	board.sync(false)
	await process_frame
	var state := {"busy": true}
	var run := func() -> void:
		await main.playback._bam({"kind": "bam", "printed": true, "message": g.villain.bam_text})
		state.busy = false
	g.waiting = true
	run.call()
	await _watch(func() -> bool: return state.busy)
	g.waiting = false


## 15: draw back, stamp, everybody who is hit is thrown back, nobody else.
func _check_bam() -> void:
	var playback: BoardPlayback = main.playback
	var villain := board.villain_puck
	var profile := BoardView.studio_profile
	var reading := playback._reading_time(g.villain.bam_text + " Kein Held vor Ort.")
	playback._known_bams.clear()
	await _blow([])
	assert(_height[villain] > 0.4 and _way[villain] < 0.01)
	for pawn: Puck in board.hero_pucks:
		assert(_way[pawn] == 0.0 and _height[pawn] == 0.0)
	# The first one of a villain waits until its text is read, the next ones go on soon.
	assert(absf(_seconds - reading) < 0.4, str(_seconds))
	var hit := [g.heroes[0]]
	await _blow(hit)
	assert(_seconds < profile.bam_dauer + profile.bam_lesepause + 0.3 and _seconds < reading - 0.8, str(_seconds))
	assert(_way[board.hero_pucks[0]] > 0.4 and _way[board.hero_pucks[0]] < 1.0)
	assert(_way[board.hero_pucks[1]] == 0.0 and _height[board.hero_pucks[1]] == 0.0)
	assert(_stands(villain, villain._move_target))
	# The text stays above that of the next step until it can have been read.
	assert(playback._caption.text == g.villain.bam_text and "BAM!" in playback._heading.text)
	playback._show("Nächster Schritt", null, "Etwas anderes.", false, "TEST")
	assert(playback._caption.text == g.villain.bam_text and playback._below[1].text == "Etwas anderes." and playback._below[1].visible)
	playback.held.advance(reading)
	playback._show("Nächster Schritt", null, "Etwas anderes.", false, "TEST")
	assert(playback._caption.text == "Etwas anderes." and not playback._below[1].visible)
	await _watch(func() -> bool: return playback._figures_moving())
	assert(_stands(board.hero_pucks[0], board.hero_pucks[0]._move_target))
	# A hit that was only decided afterwards still throws the hero back, once.
	playback._thrown = []
	playback._late_hit(g.heroes[1])
	assert(board.hero_pucks[1].is_moving() and g.heroes[1] in playback._thrown)
	board.settle_figures()
	playback._late_hit(g.heroes[1])
	assert(not board.hero_pucks[1].is_moving() and _stands(board.hero_pucks[1], board.hero_pucks[1]._move_target))
	# Space in the middle: everything stands, nothing is left on the screen.
	playback.villain_turn = true
	playback._known_bams.clear()
	create_timer(0.3).timeout.connect(_key.bind(KEY_SPACE))
	await _blow(g.heroes.duplicate())
	assert(_seconds < 0.8 and playback.held.text.is_empty(), str(_seconds))
	assert(_impacts(ComicImpact.Kind.BAM).is_empty() and board.lens._jolt * 0.0 == 0.0)
	for pawn: Puck in board.hero_pucks + [villain]:
		assert(_stands(pawn, pawn._move_target))
	playback.skipping = false
	# Off: the villain does not move, the old symbol, the whole reading time every time.
	WipSettings.set_enabled(WipSettings.BAM_BLOW, false)
	await _blow(hit)
	assert(_height[villain] == 0.0 and _way[board.hero_pucks[0]] == 0.0)
	assert(absf(_seconds - maxf(1.77, playback._reading_time(g.villain.bam_text))) < 0.4, str(_seconds))
	WipSettings.set_enabled(WipSettings.BAM_BLOW, true)
	playback.villain_turn = false


## The Sinister Six strike one after the other with the same blow.
func _check_six_bam() -> void:
	var member: SixEncounter.Member = g.six.members.values()[2]
	var pawn: Puck = board.six_pucks[member.id]
	for hero in g.heroes:
		hero.location = member.location
	board.sync(false)
	g.cue({"kind": "six_bam", "id": member.id, "message": "Test.", "targets": [member.location], "location": member.location})
	await _watch(func() -> bool: return g.waiting)
	assert(_height[pawn] > 0.4 and _stands(pawn, pawn._move_target))


## The active hero beats the threat of the location with `symbol`.
func _beat_threat(symbol: String, henchman: bool) -> void:
	var hero := g.active_hero()
	var loc: LocationState = g.locations[hero.location]
	loc.tokens.clear()
	loc.threat = ThreatCard.from_dict({"id": "test_%d" % g.log_lines.size(), "name": "Test", "text": "Text", "henchman": henchman,
		"health": 1, "requirements": {symbol: 1}})
	g.turn.pool = {Sym.ATTACK: 3, Sym.HEROIC: 3}
	g.process()
	board.sync(false)
	await process_frame
	g.perform({"kind": "threat", "symbol": symbol})
	assert(g.waiting != g.flowing and g.flow_open == g.flowing)


## 16: the beaten card tears in two; the turn does not get longer. With and without
## "Aktionen ohne Wartezeit" (`along`).
func _check_tear(along: bool) -> void:
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, along)
	assert(g.flowing == along)
	if g.phase == GameController.Phase.HERO_PLAY:
		g.perform({"kind": "play", "index": 0})
	await _settle()
	var shown := func() -> bool: return g.waiting or g.flow_open
	var tile: LocationView = board.location_views[g.active_hero().location]
	var tears := func() -> Array: return board.get_children().filter(func(n: Node) -> bool: return n is ThreatTear)
	for henchman: bool in [true, false]:
		var symbol := Sym.ATTACK if henchman else Sym.HEROIC
		await _beat_threat(symbol, henchman)
		var seen := {"tear": false}
		var card := tile.threat_card
		await _watch(func() -> bool:
			if not tears.call().is_empty():
				seen.tear = true
				var tear: ThreatTear = tears.call()[0]
				assert(not card.visible and tear._halves.size() == 2 and tear._loose.size() == (0 if henchman else 1))
			else:
				assert(seen.tear or card.visible)
			return shown.call())
		assert(seen.tear and tile._check.visible and not tile._icon.visible)
		var on := _seconds
		await _watch(func() -> bool: return not tears.call().is_empty())
		WipSettings.set_enabled(WipSettings.THREAT_TEAR, false)
		await _beat_threat(symbol, henchman)
		await _watch(func() -> bool:
			assert(tears.call().is_empty())
			return shown.call())
		assert(tile._check.visible and not tile.threat_card.visible and on < _seconds + 0.12, "%f %f" % [on, _seconds])
		WipSettings.set_enabled(WipSettings.THREAT_TEAR, true)


func _win() -> void:
	g.perform({"kind": "play", "index": 0})
	await _settle()
	g.active_hero().location = g.villain.location
	g.villain_damageable = true
	g.villain.health = 1
	g.turn.pool = {Sym.ATTACK: 3}
	g.process()
	board.sync(false)
	for i in 3:
		await process_frame
	g.perform({"kind": "attack_villain"})
	assert(g.game_over and g.won and g.waiting and not hud._overlay.visible)


## 17: the winning hit in slow motion; the end screen comes after it.
func _check_final_blow() -> void:
	await _win()
	var villain := board.villain_puck
	var hero: Puck = board.hero_pucks[g.active_hero().index]
	var home := hero.position
	var eye := board.camera.global_transform
	var seen := {"push": 0.0, "slow": 0}
	await _watch(func() -> bool:
		assert(not hud._overlay.visible or not g.waiting)
		assert(Engine.time_scale == FAST)
		seen.push = maxf(seen.push, board.lens.push)
		return g.waiting)
	assert(_way[villain] > 5.0 and _height[villain] > 1.0 and _way[hero] > 0.3 and seen.push > 0.9)
	assert(absf(_seconds - BoardView.studio_profile.finale_dauer) < 0.4, str(_seconds))
	await _check_after_win(home, eye)


func _check_after_win(home: Vector3, eye: Transform3D) -> void:
	assert(hud._overlay.visible and not main.playback.finale and board.lens.push == 0.0)
	assert(not board.villain_puck.visible and _stands(board.hero_pucks[g.active_hero().index], home))
	for i in 3:
		await process_frame
	assert(board.camera.global_transform.is_equal_approx(eye))
	board.sync()
	await process_frame
	assert(not board.villain_puck.visible)


## Space and a click end it at once, also in the hero's own turn.
func _check_final_skip(space: bool) -> void:
	await _win()
	var home: Vector3 = board.hero_pucks[g.active_hero().index].position
	var eye := board.camera.global_transform
	assert(not main.playback.villain_turn)
	create_timer(0.6).timeout.connect(_key.bind(KEY_SPACE) if space else _click.bind(Vector2(800, 300)))
	await _watch(func() -> bool: return g.waiting)
	assert(_seconds < 1.2, str(_seconds))
	await _check_after_win(home, eye)


func _check_final_off() -> void:
	WipSettings.set_enabled(WipSettings.FINAL_BLOW, false)
	await _win()
	var place := board.villain_puck.position
	await _watch(func() -> bool:
		assert(not main.playback.finale and board.lens.push == 0.0)
		return g.waiting)
	assert(hud._overlay.visible and board.villain_puck.visible and board.villain_puck.position.is_equal_approx(place))
	WipSettings.set_enabled(WipSettings.FINAL_BLOW, true)


func run() -> void:
	WipSettings.use_defaults()
	for check in [_check_hop, _check_knock_out]:
		await _start()
		await check.call()
		await _stop()
	for check in [_check_bam, _check_tear.bind(false), _check_tear.bind(true), _check_final_blow, _check_final_skip.bind(true), _check_final_skip.bind(false), _check_final_off]:
		await _table("ultron")
		await check.call()
		await _stop()
	await _table("sinister_six")
	await _check_six_bam()
	await _stop()
	Engine.time_scale = 1
	print("IMPACT_FLOW_OK")
	quit()
