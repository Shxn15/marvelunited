class_name TableSetup
extends Control
## WIP "Spielaufbau zum Start" (WipSettings.TABLE_SETUP): a new match lays out its table in
## sight. Everything falls from above: the locations as a wave round the ring, civilians and
## thugs patter onto them, the heroes land, the villain crashes down, and the hand of cards
## slides in from below. Turn banner and playback wait until all of it lies.
##
## Purely visual and on one clock: every piece is lifted off its place and ends exactly
## there. finish() puts everything down at once; a click, Space, Enter, Escape and every
## change of the match do that. This control lies over the table but below the HUD: a click
## on the falling pieces only skips, a click on a button skips and still reaches it.
## Duration, height and camera: design/studio.tres, group "Spielaufbau".

## Everything lies at its place and the match goes on.
signal done

static var studio_profile := preload("res://design/studio.tres")
const CONTACT := preload("res://scripts/view/contact.gdshader")
## Moments of touching down, for the default length; another length stretches all of them.
const LENGTH := 3.0
const CENTRE_AT := 0.44
const TILES_AT := 0.54
const TILES_SPREAD := 0.66
## Markers come down on a location from this long after it until RAIN later.
const RAIN_AFTER := 0.26
const RAIN := 0.62
const HEROES_AT := 1.80
const HEROES_SPREAD := 0.36
const GUARDS_AT := 2.18
const VILLAIN_AT := 2.46
const HAND_FROM := 2.32
const HAND_TO := 2.96
## The jolt of the villain's crash runs through everything that lies near by.
const THUMP := 0.34
const THUMP_TIME := 0.2
## The wave of the crash runs over the villain's location (table units, seconds).
const WAVE_REACH := 4.2
const WAVE_RUN := 0.36
const HAND_DROP := 260.0
## The first piece falls when this part of the projection has started up.
const BOOTED := 0.62
## Quick ticks of the patter, never more than one per this time.
const TICK := 0.05


## A contact shadow lying on the ground below a piece; `rest` is relative to the piece.
class Shade:
	var mesh: MeshInstance3D
	var ink: ShaderMaterial
	var local: Transform3D
	var rest: Transform3D
	var half: Vector2
	var falloff: float
	var strength: float


class Piece:
	var node: Node3D
	var pawn: Puck
	var rest: Transform3D
	var shades: Array[Shade] = []
	## Height of the start, moment of touching down and time of the fall.
	var from := 0.0
	var lands := 0.0
	var fall := 0.4
	## Share of the speed that is left for the bounce.
	var spring := 0.16
	## Attitude in the air: tilt around X and Z, twist around Y.
	var tilt := Vector2.ZERO
	var twist := 0.0
	## How far the shadow spreads and blurs while the piece is up.
	var blur := 1.0
	var sound := ""
	var loud := 0.0
	var pitch := 1.0
	var heavy := false
	var down := false


var _board: BoardView
var _hud: Hud
var _pieces: Array[Piece] = []
var _time := 0.0
var _last_tick := -1.0
## Seconds since the projection began to start up, and how long it takes; 0: it stands.
var _boot_time := 0.0
var _boot_length := 0.0
var _crash := -1.0
var _crash_at := Vector3.ZERO
var _wave: ShockWave
var _over := false
## The mouse button that ended it, until it is let go: only then a button of the HUD acts.
var _held := MOUSE_BUTTON_NONE
## The first frames after loading are long; the clock starts after them.
var _loading := 2


static func play(board: BoardView, hud: Hud) -> TableSetup:
	var setup := TableSetup.new()
	setup.name = "TableSetup"
	setup._board = board
	setup._hud = hud
	setup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud._root.add_child(setup)
	hud._root.move_child(setup, 0)
	hud.hand_view.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	board.lens.point = board._focus
	board.lens.closer = -studio_profile.aufbau_kamera
	board.lens.push = 1.0
	board._process(0.0)  # the camera stands before the heights are measured
	setup._collect()
	if board._table.visible and WipSettings.enabled(WipSettings.TABLE_LIFE):
		setup._boot_length = studio_profile.tisch_hochfahren
		# Blue until the villain crashes down; the red runs out from there.
		board._table.turn(false, false)
		setup._start_up(0.0)
	setup._show(0.0)
	return setup


func _collect() -> void:
	var tiles := _board.location_views
	_add(_board._core, CENTRE_AT, 0.42, 3.2, {"spring": 0.12, "tilt": 0.05, "twist": 0.08, "blur": 1.9, "sound": "hit", "loud": -13.0, "pitch": 1.05})
	for tile: LocationView in tiles:
		var at := TILES_AT + TILES_SPREAD * tile.index / maxf(1.0, tiles.size() - 1)
		_add(tile, at, 0.44, 4.6, {"spring": 0.17, "tilt": 0.2, "twist": 0.3, "blur": 1.8, "sound": "hit", "loud": -14.0, "pitch": 1.4})
		for i in tile._tokens.size():
			var drop := at + RAIN_AFTER + RAIN * randf()
			for part: Node3D in [tile._tokens[i], tile._marks.get(i), tile._blocks.get(i)]:
				if part != null and part.visible:
					_add(part, drop, 0.36, 0.4, {"spring": 0.2, "tilt": 0.8, "twist": 1.4, "blur": 0.4, "sound": "tick", "loud": -19.0, "pitch": 1.25})
	var heroes := _board.hero_pucks.filter(func(p: Puck) -> bool: return p.visible)
	for i in heroes.size():
		_figure(heroes[i], HEROES_AT + HEROES_SPREAD * i / maxf(1.0, heroes.size() - 1), false)
	var guards := (_board.companion_pucks.values() + _board.rider_pucks.values() + _board.six_pucks.values()).filter(
		func(p: Puck) -> bool: return p.visible)
	if _board.villain_puck.visible:
		guards.append(_board.villain_puck)
	for i in guards.size():
		# The last one is the villain or stands for the whole gang.
		var last: bool = i == guards.size() - 1
		_figure(guards[i], VILLAIN_AT if last else lerpf(GUARDS_AT, VILLAIN_AT, float(i) / guards.size()), last)


func _figure(pawn: Puck, lands: float, heavy: bool) -> void:
	if heavy:
		_add(pawn, lands, 0.34, 0.8, {"spring": 0.07, "blur": 0.9, "sound": "bam", "loud": -1.0, "pitch": 0.72, "heavy": true})
		# Drawn from the first frame on, still invisible: nothing has to load in the crash.
		_crash_at = pawn.global_position * Vector3(1, 0, 1)
		_wave = ShockWave.spread(_board, _crash_at, pawn.color, WAVE_REACH)
		_wave.run(-1.0, 0.0)
	else:
		_add(pawn, lands, 0.42, 0.8, {"spring": 0.16, "tilt": 0.16, "blur": 0.8, "sound": "click", "loud": -11.0, "pitch": 0.66})


## `front` is how far the piece reaches towards the viewer.
func _add(node: Node3D, lands: float, fall: float, front: float, manner: Dictionary) -> void:
	var piece := Piece.new()
	piece.node = node
	piece.pawn = node as Puck
	piece.rest = node.transform
	piece.lands = lands
	piece.fall = fall
	piece.from = _height_over(node.global_position + Vector3.BACK * front)
	piece.spring = manner.spring
	var lean: float = manner.get("tilt", 0.0)
	piece.tilt = Vector2.from_angle(randf() * TAU) * lean * randf_range(0.6, 1.0)
	piece.twist = randf_range(-1.0, 1.0) * float(manner.get("twist", 0.0))
	piece.blur = manner.blur
	piece.sound = manner.sound
	piece.loud = manner.loud
	piece.pitch = manner.pitch
	piece.heavy = manner.get("heavy", false)
	piece.shades = _shades(node)
	_pieces.append(piece)


## Just high enough to come in over the upper edge of the picture.
func _height_over(edge: Vector3) -> float:
	var height: float = studio_profile.aufbau_hoehe
	while height < 70.0:
		var at := edge + Vector3.UP * height
		if _board.camera.is_position_behind(at) or _board.camera.unproject_position(at).y < 0.0:
			break
		height += 1.0
	return height


## The shadows a piece throws on the ground it lies on, not those of its own parts.
func _shades(node: Node3D) -> Array[Shade]:
	var found: Array[Shade] = []
	var ground := INF
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var ink := mesh.material_override as ShaderMaterial
		if ink == null or ink.shader != CONTACT:
			continue
		var shade := Shade.new()
		shade.mesh = mesh
		shade.ink = ink
		shade.local = mesh.transform
		shade.rest = node.global_transform.affine_inverse() * mesh.global_transform
		shade.half = ink.get_shader_parameter("half_size")
		shade.falloff = ink.get_shader_parameter("falloff")
		shade.strength = ink.get_shader_parameter("strength")
		ground = minf(ground, shade.rest.origin.y)
		found.append(shade)
	return found.filter(func(shade: Shade) -> bool: return shade.rest.origin.y < ground + 0.03)


func _process(delta: float) -> void:
	if _over:
		return
	if _loading > 0:
		_loading -= 1
		return
	# A stutter makes it longer instead of swallowing a part.
	var step := minf(delta, 0.05 * maxf(1.0, Engine.time_scale))
	if _boot_time < _boot_length:
		_start_up(step)
		if _boot_time < _boot_length * BOOTED:
			return
	_time += step * LENGTH / maxf(0.1, studio_profile.aufbau_dauer)
	if _time >= LENGTH:
		finish()
	else:
		_show(_time)


func _start_up(step: float) -> void:
	if _boot_length > 0.0:
		_boot_time += step
		_board.set_boot(_boot_time / _boot_length)


func _show(t: float) -> void:
	# Slowly in, and at the player's own view exactly at the end.
	_board.lens.push = 1.0 - smoothstep(0.0, LENGTH, t)
	for piece in _pieces:
		if t >= piece.lands and not piece.down:
			piece.down = true
			_land(piece, t)
		_put(piece, t)
	if _crash >= 0.0:
		var run := (t - _crash) / WAVE_RUN
		_wave.run(WAVE_REACH * (1.0 - pow(1.0 - minf(1.0, run), 1.9)), run)
	var u := clampf((t - HAND_FROM) / (HAND_TO - HAND_FROM), 0.0, 1.0)
	_shift_hand(HAND_DROP * pow(1.0 - u, 3.5))


func _put(piece: Piece, t: float) -> void:
	var u := (t - piece.lands) / piece.fall + 1.0
	var height := piece.from
	var loose := 1.0
	var squash := 0.0
	if u >= 1.0:
		var since := t - piece.lands
		var bounce := minf(1.0, since / (2.0 * piece.spring * piece.fall))
		height = piece.from * piece.spring * piece.spring * 4.0 * bounce * (1.0 - bounce) + _thump(piece, t)
		loose = -0.2 * sin(PI * bounce)
		squash = (0.24 if piece.heavy else 0.08) * exp(-since * 13.0) * cos(since * 26.0)
	elif u > 0.0:
		height = piece.from * (1.0 - u * u)
		loose = 1.0 - u * u
	if piece.pawn != null:
		piece.pawn.pose(height, piece.tilt * loose, squash)
	else:
		var turn := Basis.from_euler(Vector3(piece.tilt.x, piece.twist, piece.tilt.y) * loose)
		piece.node.transform = Transform3D(piece.rest.basis * turn, piece.rest.origin + Vector3.UP * height)
	_cast(piece, clampf(height / piece.from, 0.0, 1.0))


## The shadow waits on the ground: wide, soft and faint first, small and sharp in the end.
func _cast(piece: Piece, up: float) -> void:
	var ground: Transform3D = (piece.node.get_parent() as Node3D).global_transform * piece.rest
	for shade in piece.shades:
		var half := shade.half * (1.0 + 0.3 * up)
		var soft := shade.falloff + piece.blur * up
		var grow := (half + Vector2.ONE * soft) / (shade.half + Vector2.ONE * shade.falloff)
		shade.mesh.global_transform = ground * shade.rest * Transform3D(Basis.from_scale(Vector3(grow.x, 1.0, grow.y)))
		shade.ink.set_shader_parameter("half_size", half)
		shade.ink.set_shader_parameter("falloff", soft)
		shade.ink.set_shader_parameter("strength", shade.strength * pow(1.0 - up, 0.7))


## Markers and figures hop when the villain hits the table, less the farther away they are.
func _thump(piece: Piece, t: float) -> float:
	if _crash < 0.0 or piece.heavy or not (piece.pawn != null or piece.sound == "tick"):
		return 0.0
	var way := piece.node.global_position.distance_to(_crash_at)
	var u := (t - _crash - way * 0.008) / THUMP_TIME
	return THUMP * exp(-way / 4.5) * sin(PI * u) if u > 0.0 and u < 1.0 else 0.0


func _land(piece: Piece, t: float) -> void:
	if piece.heavy:
		_crash = t
		_board.lens.shake(0.3)
		_board.light_turn(true)
		_noise("hit", -5.0, 0.62)
	if piece.sound == "tick":
		if t - _last_tick < TICK:
			return
		_last_tick = t
		_noise("click", piece.loud, piece.pitch, 0.22)
	else:
		_noise(piece.sound, piece.loud, piece.pitch)


## Quiet, and a little different every time.
func _noise(key: String, loud: float, pitch: float, spread := 0.1) -> void:
	var session := ReleaseSessionService.lookup(self)
	if session != null:
		session.sound(key, loud + randf_range(-2.0, 0.5), pitch * randf_range(1.0 - spread, 1.0 + spread))


func _shift_hand(down: float) -> void:
	var hand := _hud.hand_view
	hand.offset_transform_enabled = down > 0.0
	hand.offset_transform_visual_only = true
	hand.offset_transform_position = Vector2(0.0, down)


## The player wants to go on. A press from before the first picture does not count: that is
## the second half of a double click in the menu.
func skip() -> void:
	if _loading == 0:
		finish()


## Everything at its place at once. The match goes on after the current input event, so
## that the press which ends the layout cannot hit the banner or a card not seen before.
func finish() -> void:
	if _over:
		return
	_over = true
	for piece in _pieces:
		if piece.pawn != null:
			piece.pawn.pose()
		piece.node.transform = piece.rest
		for shade in piece.shades:
			shade.mesh.transform = shade.local
			shade.ink.set_shader_parameter("half_size", shade.half)
			shade.ink.set_shader_parameter("falloff", shade.falloff)
			shade.ink.set_shader_parameter("strength", shade.strength)
	if _wave != null:
		_wave.queue_free()
	_board.set_boot(1.0)
	_board.light_turn(true)
	_shift_hand(0.0)
	_board.lens.clear()
	_go_on.call_deferred()


func _go_on() -> void:
	# The click that skipped may open the menu; the first turn waits until it closes.
	while _held != MOUSE_BUTTON_NONE or _hud.covered():
		await get_tree().process_frame
	_hud.hand_view.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_hud.table_ready()
	done.emit()
	queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_held = MOUSE_BUTTON_NONE


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == _held and not event.pressed:
		_held = MOUSE_BUTTON_NONE
	if _over or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		skip()
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		_held = event.button_index
		skip()
