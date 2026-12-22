extends "res://tests/wip_scene.gd"
## WIP "Figuren anfassen": the light below the pointer, lifting on a spring, hanging from
## the mouse with a swinging lean, setting down and the way back, and what each of them
## does to the movement symbols. Steps the hand by itself where the exact time matters.

const FRAME := 1.0 / 60.0

var pawn: Puck
var hero: HeroState


func run() -> void:
	Engine.time_scale = 30
	await _start_paced()
	await _play_card(0)
	await _settle()
	hud.flights.finish_all()
	Engine.time_scale = 4
	hero = g.active_hero()
	pawn = board.hero_pucks[hero.index]
	await _moves(6)
	await _check_light()
	await _check_lift()
	await _check_drag()
	await _check_set_down()
	await _check_way_back()
	await _check_aim()
	await _check_busy_figure()
	await _check_crowd()
	await _check_switch_off()
	await _stop()
	print("PAWN_GRAB_OK")
	quit()


func _moves(count: int) -> void:
	g.turn.pool = {Sym.MOVE: count, Sym.ATTACK: 3, Sym.HEROIC: 3}
	g.process()
	await _rest()


## Until every figure stands and the camera is still.
func _rest() -> void:
	board.reset_camera()
	for i in 400:
		await process_frame
		if not g.flow_open and not g.waiting and board.figures().all(func(p: Puck) -> bool: return not p.is_moving()) \
				and board._focus.is_equal_approx(board._limit_focus(board._calm_target)):
			return
	assert(false, "The table does not come to rest.")


func _screen(point: Vector3) -> Vector2:
	return board.camera.unproject_position(point)


func _chest() -> Vector2:
	return _screen(pawn.position + Vector3.UP * 0.8)


func _motion(pos: Vector2, held := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pos
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event, true)


func _button(pos: Vector2, pressed: bool, index := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = index
	event.pressed = pressed
	event.position = pos
	root.push_input(event, true)


## Takes the figure and lets the lift come to rest.
func _take() -> Vector2:
	var at := _chest()
	_motion(at)
	_button(at, true)
	assert(pawn.held and board._hand != null and board._grab == pawn)
	for i in 60:
		board._hand.advance(FRAME, at)
	return at


func _stands(at: Vector3) -> bool:
	return pawn.position == at and pawn.rotation.x == 0.0 and pawn.rotation.z == 0.0 and not pawn.held \
		and not pawn.is_moving() and pawn.scale.is_equal_approx(pawn.size_at_rest()) \
		and pawn._shadow.position.is_equal_approx(Puck.SHADOW_AT) and pawn._shadow.scale.is_equal_approx(Vector3.ONE)


func _lean() -> Vector2:
	return Vector2(pawn.rotation.x, pawn.rotation.z)


## Lit as soon as it can be taken: the active hero's figure, with a movement left.
func _check_light() -> void:
	_motion(Vector2(800, 100))
	await process_frame
	assert(not pawn.is_lit())
	_motion(_chest())
	await process_frame
	await process_frame
	assert(pawn.is_lit() and board._lit == pawn)
	await create_timer(PawnLight.FADE + 0.05).timeout
	assert(pawn._model_meshes[0].material_overlay == pawn._light.ink() and pawn._light._ring.visible)
	var other: Puck = board.hero_pucks[1 - hero.index]
	_motion(_screen(other.position + Vector3.UP * 0.8))
	await process_frame
	await process_frame
	assert(not pawn.is_lit() and not other.is_lit() and not pawn._light._ring.visible)
	await create_timer(PawnLight.FADE + 0.05).timeout
	assert(pawn._model_meshes[0].material_overlay == null)
	# Nothing to spend: it does not light up and cannot be taken.
	await _moves(0)
	_motion(_chest())
	await process_frame
	await process_frame
	assert(not pawn.is_lit())
	_button(_chest(), true)
	assert(board._hand == null and not pawn.held)
	_button(_chest(), false)
	await _moves(6)


## The press alone lifts it: a springy jump, no scaling, the shadow stays on the table.
func _check_lift() -> void:
	var seat := pawn.position
	var size := pawn.scale
	var home := hero.location
	var at := _chest()
	_motion(at)
	_button(at, true)
	assert(pawn.held and not board.moving)
	var top := 0.0
	for i in 60:
		board._hand.advance(FRAME, at)
		top = maxf(top, pawn.position.y - seat.y)
		assert(Vector2(pawn.position.x - seat.x, pawn.position.z - seat.z).length() < 0.001 and pawn.scale == size)
	var height: float = Puck.studio_profile.anheben_hoehe
	assert(top > height * 1.1 and top < height * 1.35, "The lift overshoots a little.")
	assert(absf(pawn.position.y - seat.y - height) < 0.01)
	assert(absf(pawn._shadow.global_position.y - seat.y - Puck.TABLE_TOP) < 0.02)
	assert(pawn._shadow.global_basis.get_scale().x < size.x * 0.85)
	assert(pawn._shadow.material_override.get_shader_parameter("strength") < Puck.SHADOW_STRENGTH)
	# Held for a moment without moving the mouse: it shows where it can go.
	await process_frame
	await process_frame
	assert(board.moving and board.location_views.filter(func(v: LocationView) -> bool: return v._outline.visible).size() == 5)
	assert(pawn.is_lit() and not pawn._light._ring.visible)
	var left := g.remaining(Sym.MOVE)
	_button(at, false)
	assert(not pawn.held and pawn.is_moving() and not board.moving and board._hand == null)
	await _rest()
	assert(_stands(seat) and hero.location == home and g.remaining(Sym.MOVE) == left)
	# A plain click lifts it for a moment and still looks at the location, as before.
	board._calm_target = Vector3.ZERO
	at = _chest()
	_click(at)
	assert(not pawn.held and board._hand == null and not board.moving)
	assert(board._calm_target.is_equal_approx(board._limit_focus(board.location_position(home))))
	await _rest()
	assert(_stands(seat) and hero.location == home)


## Its place sticks to the mouse in every single frame; only the lean swings behind.
func _check_drag() -> void:
	var seat := pawn.position
	var from := _take()
	var hand := board._hand
	var gap := _screen(hand.spot + Vector3.UP * PawnHand.GRIP) - from
	var at := from
	var most := 0.0
	for i in 12:
		at += Vector2(-16, 5)
		_motion(at, true)
		hand.advance(FRAME, at)
		assert((_screen(hand.spot + Vector3.UP * PawnHand.GRIP) - at).distance_to(gap) < 1.0)
		# It hangs by the head: that stays above the spot, the foot trails.
		var head := pawn.to_global(Vector3.UP * Puck.HELD_AT)
		assert(Vector2(head.x - hand.spot.x, head.z - hand.spot.z).length() < 0.001)
		most = maxf(most, _lean().length())
	assert(board.moving and board._dragged)
	assert(most > deg_to_rad(8.0) and most < deg_to_rad(Puck.studio_profile.pendel_neigung + 1.0))
	assert(pawn.position.x > hand.spot.x + 0.1, "The foot is behind on the way to the left.")
	assert(absf(pawn._shadow.global_position.y - seat.y - Puck.TABLE_TOP) < 0.03)
	# The mouse stands still: it swings past the middle and comes to rest there.
	var swings := 0
	var side := signf(pawn.rotation.z)
	for i in 300:
		hand.advance(FRAME, at)
		if signf(pawn.rotation.z) != side and absf(pawn.rotation.z) > 0.01:
			side = signf(pawn.rotation.z)
			swings += 1
	assert(swings >= 2 and _lean().length() < 0.002)
	assert(Vector2(pawn.position.x - hand.spot.x, pawn.position.z - hand.spot.z).length() < 0.01)
	# Shaken, it never goes over the largest lean, whatever the frame rate.
	for i in 40:
		hand.advance(0.02 if i % 3 else 0.09, at + Vector2(120.0 * (1 if i % 2 else -1), 0))
		assert(_lean().length() < deg_to_rad(Puck.studio_profile.pendel_neigung + 1.0))
	# Beyond the table it stays at the edge.
	hand.advance(FRAME, Vector2(800, 1))
	assert(Vector2(hand.spot.x, hand.spot.z).length() < PawnHand.REACH + 0.01)
	_button(at, false, MOUSE_BUTTON_LEFT)
	await _rest()


## Let go on a lit location: exactly the movement is paid, and it lands with a small bounce.
func _check_set_down() -> void:
	await _moves(6)
	var from := hero.location
	var target := (from + 1) % g.locations.size()
	_take()
	var dest := _screen(board.location_position(target))
	for i in 2:
		_motion(dest, true)
		board._hand.advance(FRAME, dest)
	assert(board._hover == target)
	var journal := g.journal.size()
	_button(dest, false)
	assert(hero.location == target and g.remaining(Sym.MOVE) == 5 and g.journal.size() == journal + 1)
	assert(not pawn.held and pawn.is_moving() and board._hand == null and not board.moving)
	var place := pawn.place()
	var fall: float = Puck.studio_profile.absetzen_dauer
	var low := 9.0
	var bounce := 0.0
	var steps := 0
	while pawn.is_moving():
		pawn._tween.custom_step(0.01)
		steps += 1
		if pawn._landed:
			bounce = maxf(bounce, pawn.position.y - place.y)
		else:
			low = minf(low, pawn.position.y - place.y)
	assert(low > -0.001 and bounce > 0.05 and bounce < 0.2)
	assert(steps * 0.01 < fall * 1.6 + Puck.studio_profile.nachfedern_dauer + 0.05)
	assert(_stands(place))
	var rings := hud._root.get_children().filter(func(n: Node) -> bool: return n is ComicImpact and n.kind == ComicImpact.Kind.RIPPLE)
	assert(rings.size() == 1, "One ring where the foot touches the table.")
	# The next action does not wait for it.
	g.locations[target].tokens.assign([Sym.CIVILIAN])
	g.turn.pool[Sym.HEROIC] = 3
	g.process()
	await _rest()
	var back := _screen(board.location_position(from))
	_take()
	_motion(back, true)
	_button(back, false)
	assert(hero.location == from and pawn.is_moving())
	g.locations[from].tokens.assign([Sym.CIVILIAN])
	g.process()
	_click(_screen(board.location_views[from]._tokens[0].global_position))
	assert(g.locations[from].tokens.is_empty() and not g.waiting)
	await _settle()
	await _rest()
	assert(_stands(pawn.place()))


## Let go anywhere else, or cancelled: gently back, nothing is spent.
func _check_way_back() -> void:
	await _moves(6)
	var seat := pawn.position
	var home := hero.location
	var journal := g.journal.size()
	for way in ["own place", "beside", "over the bar", "right button", "escape", "window", "settled"]:
		var at := _take()
		var end := at + Vector2(-70, 24)
		_motion(end, true)
		board._hand.advance(FRAME, end)
		match way:
			"own place":
				end = _screen(board.location_position(home))
				_motion(end, true)
				_button(end, false)
			"beside":
				end = _screen(Vector3(0, 0, -5.6))
				_motion(end, true)
				assert(board._aim_at(end) < 0 or not g.move_targets().has(board._aim_at(end)))
				_button(end, false)
			"over the bar":
				end = Vector2(537, 45)
				_motion(end, true)
				_button(end, false)
				await process_frame
			"right button":
				_button(end, true, MOUSE_BUTTON_RIGHT)
				_button(end, false, MOUSE_BUTTON_RIGHT)
				_button(end, false)
			"escape":
				var key := InputEventKey.new()
				key.keycode = KEY_ESCAPE
				key.pressed = true
				root.push_input(key, true)
				_button(end, false)
			"window":
				board.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"settled":
				board.settle_figures()
				assert(_stands(seat))
				_button(end, false)
		assert(not pawn.held and board._hand == null and board._grab == null and not board.moving, way)
		await _rest()
		assert(_stands(seat) and hero.location == home and g.remaining(Sym.MOVE) == 6, way)
	assert(g.journal.size() == journal)


## The figure is over an allowed location although the pointer is not quite there yet.
func _check_aim() -> void:
	await _moves(6)
	var home := hero.location
	var from := _take()
	var hand := board._hand
	var found := Vector2.INF
	var target := -1
	_motion(from + Vector2(20, 0), true)
	for i in g.locations.size():
		if i == home or found != Vector2.INF:
			continue
		for step in 40:
			var pixel := _screen(board.location_position(i) + Vector3(0.0, 0.0, -5.0 + 0.1 * step))
			hand.advance(FRAME, pixel)
			if board._location_at(pixel) < 0 and board._aim_at(pixel) == i:
				found = pixel
				target = i
				break
	assert(target >= 0, "In front of a location the figure arrives before the pointer.")
	_motion(found, true)
	hand.advance(FRAME, found)
	assert(board._hover == target)
	_button(found, false)
	assert(hero.location == target)
	await _rest()


## Still busy with a strike: it is taken as soon as that is done. Let go before, it walks
## there afterwards.
func _check_busy_figure() -> void:
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, true)
	await _moves(6)
	var here: LocationState = g.locations[hero.location]
	here.tokens.assign([Sym.THUG, Sym.THUG])
	g.process()
	await _rest()
	g.perform({"kind": "attack_thug", "slot": 0})
	assert(pawn.claims > 0 and not g.waiting)
	var at := _screen(pawn.place() + Vector3.UP * 0.8)
	_motion(at)
	_button(at, true)
	assert(board._hand != null and not pawn.held)
	for i in 900:
		await process_frame
		if pawn.held:
			break
	assert(pawn.held and pawn.claims == 0)
	_button(at, false)
	await _rest()
	var target := (hero.location + 1) % g.locations.size()
	g.perform({"kind": "attack_thug", "slot": 0})
	at = _screen(pawn.place() + Vector3.UP * 0.8)
	_motion(at)
	_button(at, true)
	var dest := _screen(board.location_position(target))
	_motion(dest, true)
	_button(dest, false)
	assert(hero.location == target and not pawn.held)
	await _settle()
	await _rest()
	assert(_stands(pawn.place()) and pawn.position.distance_to(board.location_position(target)) < 3.5)


## Between many figures it is smaller: it grows into that on the way down.
func _check_crowd() -> void:
	await _moves(6)
	var target := (hero.location + 1) % g.locations.size()
	var dest := _screen(board.location_position(target))
	_take()
	var size := pawn.scale
	board._grab = null
	pawn.put_down(board.location_position(target), Vector3.ONE * 0.7)
	assert(pawn.scale == size and pawn.size_at_rest() == Vector3.ONE * 0.7)
	pawn._tween.custom_step(Puck.studio_profile.absetzen_dauer * 0.5)
	assert(pawn.scale.x < size.x and pawn.scale.x > 0.7)
	board._cancel()
	_button(dest, false)
	board.sync()
	await _rest()
	assert(_stands(pawn.place()) and pawn.scale.is_equal_approx(size))


## Off: it slides along below the pointer as before.
func _check_switch_off() -> void:
	WipSettings.set_enabled(WipSettings.PAWN_GRAB, false)
	await _moves(6)
	var at := _chest()
	_motion(at)
	await process_frame
	await process_frame
	assert(not pawn.is_lit())
	var seat := pawn.position
	_button(at, true)
	await process_frame
	assert(board._hand == null and not pawn.held and pawn.position == seat)
	var target := (hero.location + 1) % g.locations.size()
	var dest := _screen(board.location_position(target))
	_motion(dest, true)
	assert(is_equal_approx(pawn.position.y, 0.018 + 0.302) and _lean() == Vector2.ZERO)
	_button(dest, false)
	assert(hero.location == target)
	await _rest()
	assert(_stands(pawn.place()))
	WipSettings.set_enabled(WipSettings.PAWN_GRAB, true)
