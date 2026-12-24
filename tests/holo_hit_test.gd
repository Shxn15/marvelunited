extends "res://tests/wip_scene.gd"
## WIP "Treffer aus Licht": blows and rescues show light instead of ink and smoke, the marker
## arrives in its mission, everything is back in its place and gone afterwards, also after a
## skip; switched off the drawn effects are back.

var seen := {}


func run() -> void:
	root.size = Vector2i(1600, 900)
	Engine.time_scale = 30
	await _start_paced()
	Engine.time_scale = 4
	await _check_shaders()
	for flowing: bool in [true, false]:
		WipSettings.set_enabled(WipSettings.ACTION_FLOW, flowing)
		await _check_actions()
	await _check_skip()
	await _check_off()
	await _stop()
	print("HOLO_HIT_OK")
	quit()


func _prepare() -> void:
	var hero := g.active_hero()
	if g.phase == GameController.Phase.HERO_PLAY:
		_play_card(0)
	await _finish()
	hero.tokens = {}
	g.turn.pool = {Sym.MOVE: 0, Sym.ATTACK: 4, Sym.HEROIC: 2, Sym.WILD: 0}
	g.turn.spent = {}
	for loc in g.locations:
		loc.tokens.clear()
	g.villain.location = hero.location
	g.villain.health = 4
	g.villain_damageable = true
	g.locations[hero.location].tokens = [Sym.THUG, Sym.CIVILIAN]
	g.process()
	await process_frame
	seen.clear()


func _finish() -> void:
	for frame in 2000:
		await process_frame
		for fx in board.get_children() + hud._root.get_children():
			for kind: Variant in [HoloHit, LightTrail, ComicImpact, MissionEffects, SymbolThrow]:
				if is_instance_of(fx, kind):
					seen[fx.get_instance_id()] = [kind, fx.get("power"), fx.get("damage_text"), fx.get("kind"), fx.get("_from"), fx.get("_texture")]
		if not g.is_busy() and not g.flow_open and not g.waiting:
			break
	assert(not g.waiting and not g.flow_open)


func _count(kind: Variant) -> int:
	return seen.values().filter(func(entry: Array) -> bool: return entry[0] == kind).size()


## A power of a number below 0 is no number, and the bloom would blow it up to a white ball.
func _check_shaders() -> void:
	for path in ["holo_hit", "holo_ring", "light_trail"]:
		var code := FileAccess.get_file_as_string("res://scripts/view/holo/%s.gdshader" % path)
		assert(not "pow((" in code and not "pow(UV" in code, path)


func _check_actions() -> void:
	await _prepare()
	var dash := board._core
	var pawn: Puck = board.hero_pucks[g.active_hero().index]
	# He may still be making room for the villain.
	var home := pawn.place()
	var thugs: int = _progress(Sym.THUG)
	var saved: int = _progress(Sym.CIVILIAN)
	var button: Vector2 = hud.dock._icons[Sym.ATTACK].get_global_rect().get_center()
	assert(hud.dock.paid().is_empty())
	g.perform({"kind": "attack_thug", "slot": 0})
	await _finish()
	_check_throw(button, Sym.ATTACK)
	assert(_count(HoloHit) >= 1 and _count(LightTrail) == 1 and _count(ComicImpact) == 0)
	assert(_progress(Sym.THUG) == thugs + 1 and dash.slots.thug[thugs].material_override.albedo_color == Color.WHITE)
	seen.clear()
	g.perform({"kind": "rescue", "slot": 0})
	await _finish()
	assert(_count(SymbolThrow) == 0, "a rescue throws nothing")
	var slot: MeshInstance3D = dash.slots.civilian[saved]
	assert(_count(LightTrail) == 1 and _count(MissionEffects) == 0 and slot.material_override.albedo_color == Color.WHITE)
	assert(slot.scale.is_equal_approx(Vector3.ONE))
	# The light of the rescue may still fade.
	await _all_gone()
	seen.clear()
	# Earlier the villain may still be on the way to this location.
	var foe := board.villain_puck.position
	g.perform({"kind": "attack_villain"})
	await _finish()
	_check_throw(button, Sym.ATTACK)
	var blows := seen.values().filter(func(entry: Array) -> bool: return entry[0] == HoloHit)
	assert(blows.size() == 1 and blows[0][2] == "−1" and blows[0][1] > 1.0 and _count(ComicImpact) == 0)
	assert(pawn.position.is_equal_approx(home) and board.villain_puck.position.is_equal_approx(foe))
	await _all_gone()


## One symbol flew off from the button of the dock and is gone after the hit.
func _check_throw(button: Vector2, sym: String) -> void:
	assert(_count(SymbolThrow) == 1)
	var flown: Array = seen.values().filter(func(entry: Array) -> bool: return entry[0] == SymbolThrow).front()
	assert(flown[4].is_equal_approx(button) and flown[5] == HudSkin.art(sym + "_sticker"))
	assert(hud._root.get_children().all(func(n: Node) -> bool: return not n is SymbolThrow or n.is_queued_for_deletion()))


func _progress(counter: String) -> int:
	return g.missions.filter(func(m: Dictionary) -> bool: return m.counter == counter).front().progress


## The light goes out by itself; no marker of a flight stays on the table.
func _all_gone() -> void:
	await create_timer(1.2).timeout
	await process_frame
	assert(board.get_children().all(func(n: Node) -> bool: return not n is HoloHit and not n is LightTrail))
	for slots: Array in board._core.slots.values():
		for slot: Node3D in slots:
			assert(slot.scale.is_equal_approx(Vector3.ONE) and slot.get_children().all(func(n: Node) -> bool: return not n.is_queued_for_deletion() and not n is MeshInstance3D or n.has_meta("partner")))


## A skip ends at the same picture at once.
func _check_skip() -> void:
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, false)
	await _prepare()
	var saved := _progress(Sym.CIVILIAN)
	g.perform({"kind": "rescue", "slot": 1})
	await process_frame
	main.playback.skipping = true
	await _finish()
	main.playback.skipping = false
	var slot: MeshInstance3D = board._core.slots.civilian[saved]
	assert(slot.material_override.albedo_color == Color.WHITE and slot.scale.is_equal_approx(Vector3.ONE))
	await _all_gone()


func _check_off() -> void:
	WipSettings.set_enabled(WipSettings.HOLO_HIT, false)
	await _prepare()
	g.perform({"kind": "attack_thug", "slot": 0})
	await _finish()
	g.perform({"kind": "rescue", "slot": 0})
	await _finish()
	assert(_count(HoloHit) == 0 and _count(LightTrail) == 0 and _count(SymbolThrow) == 0 and _count(ComicImpact) >= 2 and _count(MissionEffects) == 1)
	WipSettings.set_enabled(WipSettings.HOLO_HIT, true)
