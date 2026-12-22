extends RefCounted
## WIP "BAM! als Schlag des Schurken": one blow on one clock, the same for every villain.
## The figure draws back and stamps; in the impact the picture stands still for a blink
## while the symbol bursts out; then a wave in the villain's colour runs over the table
## and throws back exactly the heroes who are hit. Times and strengths: design/studio.tres.

static var studio_profile := preload("res://design/studio.tres")
const WAVE := preload("res://scripts/view/shock_wave.gdshader")
const STOMP := 0.055
const RISE := 0.8
const SQUASH := 0.2
## Heads tip away from the camera while drawing back and towards it in the stamp.
const BACK := Vector2(-0.24, 0.0)
const FORTH := Vector2(0.17, 0.0)
## The wave crosses the villain's location (table units, seconds); a hero hit further away
## is thrown back when it gets there.
const REACH := 4.9
const RUN := 0.40
const KNOCK_TIME := 0.62
## Above cards and tokens, so that the wave runs over the whole location.
const WAVE_HEIGHT := 0.15

var _stage: PlaybackStage
var _pawn: Puck
var _tint: Color
var _visual := ""
## Puck -> distance from the villain, for everybody not yet thrown.
var _waiting := {}
var _reach := REACH
var _wave: MeshInstance3D
var _struck := false
var _released := false


## Runs from drawing back until everything stands again; `hit` are the pucks thrown back.
static func play(stage: PlaybackStage, pawn: Puck, tint: Color, visual: String, hit: Array) -> void:
	var blow := new()
	blow._stage = stage
	blow._pawn = pawn
	blow._tint = tint
	blow._visual = visual
	pawn.settle()
	for puck: Puck in hit:
		var far := _way(pawn, puck).length()
		blow._waiting[puck] = far
		blow._reach = maxf(blow._reach, far + 1.6)
	var seconds: float = studio_profile.bam_dauer
	var clock := stage.create_tween()
	clock.tween_method(blow._frame, 0.0, seconds, seconds)
	await stage._play(clock)
	pawn.pose()
	if is_instance_valid(blow._wave):
		blow._wave.queue_free()


static func _way(pawn: Puck, puck: Puck) -> Vector3:
	var way := puck.global_position - pawn.global_position
	return Vector3(way.x, 0.0, way.z)


## Also for a hit that was only decided after the blow.
static func throw_back(pawn: Puck, puck: Puck) -> void:
	puck.knock(_way(pawn, puck), studio_profile.bam_rueckstoss, KNOCK_TIME)


func _frame(t: float) -> void:
	var out: float = studio_profile.bam_ausholen
	var size := _pawn.scale.x
	if t < out:
		var u := 1.0 - pow(1.0 - t / out, 2.0)
		_pawn.pose(RISE * size * u, BACK * u, -0.07 * u)
		return
	if t < out + STOMP:
		var u := (t - out) / STOMP
		_pawn.pose(RISE * size * (1.0 - u * u), BACK.lerp(FORTH, u), lerpf(-0.07, 0.04, u))
		return
	if not _struck:
		_struck = true
		_impact()
	var free: float = t - out - STOMP - studio_profile.bam_standbild
	if free <= 0.0:
		_pawn.pose(0.0, FORTH, SQUASH)
		return
	if not _released:
		_released = true
		if not _stage.skipping:
			_stage.board.lens.shake(0.24)
	_recover(free)
	var run := RUN * sqrt(_reach / REACH)
	var front := _reach * (1.0 - pow(1.0 - minf(1.0, free / run), 1.9))
	_run_wave(front, free / run)
	for puck: Puck in _waiting.keys():
		if front >= float(_waiting[puck]) - 0.7:
			_waiting.erase(puck)
			if not _stage.skipping:
				throw_back(_pawn, puck)


func _impact() -> void:
	if _stage.skipping:
		return
	var board := _stage.board
	var pace: float = (studio_profile.bam_dauer - studio_profile.bam_ausholen - STOMP) / 0.795
	BamSymbol.burst(_stage.hud._root, board.camera, _pawn.global_position + Vector3.UP * 1.9 * _pawn.scale.x,
		_tint, _visual, _stage.hud.screen_margins()["top"], pace)
	_stage._punch()
	var session := ReleaseSessionService.lookup(_stage)
	if session != null:
		session.sound("bam", 3.0, 0.82)
	_wave = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * _reach * 2.0
	_wave.mesh = plane
	_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := ShaderMaterial.new()
	ink.shader = WAVE
	ink.render_priority = 4
	ink.set_shader_parameter("tint", _tint.lightened(0.18))
	ink.set_shader_parameter("reach", _reach)
	_wave.material_override = ink
	board.add_child(_wave)
	_wave.global_position = Vector3(_pawn.global_position.x, WAVE_HEIGHT, _pawn.global_position.z)
	_run_wave(0.55, 0.0)


func _run_wave(front: float, done: float) -> void:
	if not is_instance_valid(_wave):
		return
	var ink := _wave.material_override as ShaderMaterial
	ink.set_shader_parameter("front", front)
	ink.set_shader_parameter("width", lerpf(0.95, 0.35, clampf(done, 0.0, 1.0)))
	ink.set_shader_parameter("strength", 1.0 - smoothstep(0.55, 1.25, done))
	_wave.visible = done < 1.25


## The flattened figure springs back up and straightens.
func _recover(seconds: float) -> void:
	var calm := exp(-11.0 * seconds)
	if calm < 0.01:
		_pawn.pose()
		return
	_pawn.pose(0.0, FORTH * calm * cos(seconds * 15.0), SQUASH * calm * cos(seconds * 24.0))
