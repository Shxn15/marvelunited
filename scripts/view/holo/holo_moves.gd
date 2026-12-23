class_name HoloMoves
extends RefCounted
## WIP "Treffer aus Licht" (WipSettings.HOLO_HIT): the moves of PlaybackActions in light. A
## beaten token is thrown up, glows, and is driven into its mission; a rescued civilian is led
## there gently. All of it moves in the tweens of the playback, so a skip ends at the same
## place; only the light itself fades away on its own.

static var studio_profile := preload("res://design/studio.tres")
const HOT := Color(0.9, 1.6, 3.0)
const COOL := Color(1.7, 2.3, 2.5)
## Where a beaten token hangs when the flight to its mission begins.
const THROWN := Vector3(0.0, 1.0, 0.0)
const SMALL := 0.72
const RISE := 0.1
const SETTLE := 0.12


static func on() -> bool:
	return WipSettings.enabled(WipSettings.HOLO_HIT)


## A blow. `figure` is the enemy when it is one.
static func blow(stage: PlaybackStage, at: Vector3, foot: float, power: float, text := "", figure: Puck = null, tint := HoloHit.BLUE) -> HoloHit:
	if figure != null:
		figure.flash(tint)
	stage.board.lens.shake(studio_profile.treffer_wackeln * power)
	return HoloHit.play(stage.board, at, foot, power, tint, text)


static func _heat(token: MeshInstance3D, color: Color) -> void:
	var ink := token.get_surface_override_material(0) as StandardMaterial3D
	if ink != null:
		ink.albedo_color = color


## The beaten token flies up and turns into light, as part of the strike.
static func throw_up(tween: Tween, token: MeshInstance3D, from: Vector3) -> void:
	tween.tween_method(func(t: float) -> void:
		var up := 1.0 - (1.0 - t) * (1.0 - t)
		token.global_position = from + THROWN * up
		token.rotation = Vector3(0.5, 0.0, -0.7) * sin(PI * t)
		token.scale = Vector3.ONE * lerpf(1.0, SMALL, t)
		_heat(token, Color.WHITE.lerp(HOT, minf(1.0, t * 1.6))), 0.0, 1.0, 0.17)


## From there straight and fast into the mission.
static func drive(stage: PlaybackStage, token: MeshInstance3D, from: Vector3, dest: MeshInstance3D, thrown: bool) -> Tween:
	var start := from + (THROWN if thrown else Vector3.ZERO)
	var end := dest.global_position + Vector3.UP * 0.055
	var size: float = dest.mesh.size.x / LocationView.TOKEN_SIDE
	var arc := 0.55 if thrown else 1.6
	var way := func(t: float) -> Vector3: return start.lerp(end, t) + Vector3.UP * sin(PI * t) * arc
	var trail := LightTrail.along(stage.board, way, HoloHit.BLUE, 0.72, 0.75)
	var tween := stage.create_tween()
	tween.tween_method(func(t: float) -> void:
		token.global_position = way.call(t)
		token.scale = Vector3.ONE * lerpf(SMALL if thrown else 1.0, size, t)
		_heat(token, HOT.lerp(Color.WHITE, t * t))
		trail.at(t), 0.0, 1.0, studio_profile.spur_dauer * (1.0 if thrown else 1.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(trail.land)
	return tween


## The mission answers: the field lights up, a small ring runs over the card.
static func arrive(stage: PlaybackStage, dest: MeshInstance3D, gentle: bool) -> void:
	if stage.skipping:
		return
	var tint := HoloHit.ICE if gentle else HoloHit.BLUE
	var at := dest.global_position + Vector3.UP * 0.05
	HoloHit.play(stage.board, at, at.y, 0.5 if gentle else 0.62, tint, "", gentle)
	var side: Vector2 = dest.mesh.size * 0.94
	var field := BoardMesh.glow(dest, side, Vector3.UP * 0.02, side.x * 0.1, side.x * 0.07, side.x * 0.5)
	field.material_override.set_shader_parameter("tint", tint)
	field.show()
	var fade := field.create_tween()
	fade.tween_method(func(left: float) -> void:
		field.material_override.set_shader_parameter("strength", left), 1.6, 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade.tween_callback(field.queue_free)


## Seconds until a rescued civilian has reached the mission.
static func rescue_time() -> float:
	return RISE + studio_profile.rettung_dauer


## One single step, like MissionEffects.rescue(): what goes on meanwhile runs parallel to it.
static func rescue(stage: PlaybackStage, token: MeshInstance3D, dest: MeshInstance3D) -> Tween:
	var from := token.global_position
	if not stage.skipping:
		HoloHit.play(stage.board, from + Vector3.UP * 0.1, from.y + 0.06, 0.62, HoloHit.ICE, "", true)
	var tween := stage.create_tween()
	if dest == null:
		tween.tween_method(_dissolve.bind(token, from), 0.0, 1.0, RISE + 0.3)
		return tween
	var lifted := from + Vector3.UP * 0.5
	var end := dest.global_position + Vector3.UP * 0.045
	var bend := Vector3.UP.cross(end - lifted).normalized() * 0.55 + Vector3.UP * 1.5
	var way := func(t: float) -> Vector3: return lifted.lerp(end, t) + bend * sin(PI * t)
	var trail := LightTrail.along(stage.board, way, HoloHit.ICE, 0.4, 0.5)
	# The light goes out by itself while the marker still settles.
	var light: WeakRef = weakref(trail)
	var length := rescue_time() + SETTLE
	tween.tween_method(func(seconds: float) -> void:
		if seconds < rescue_time():
			_lead(seconds, token, from, dest.mesh.size.x / LocationView.TOKEN_SIDE, light.get_ref())
			return
		if token.visible:
			token.hide()
			var ended: LightTrail = light.get_ref()
			if ended != null:
				ended.land()
			dest.material_override.albedo_color = Color.WHITE
			arrive(stage, dest, true)
		# It settles into its field.
		var t := clampf((seconds - rescue_time()) / SETTLE, 0.0, 1.0)
		dest.scale = Vector3.ONE * (1.0 + 0.25 * (1.0 - t) * cos(PI * 0.75 * t)) if t < 1.0 else Vector3.ONE, 0.0, length, length)
	return tween


static func _lead(seconds: float, token: MeshInstance3D, from: Vector3, size: float, trail: LightTrail) -> void:
	var up := 1.0 - pow(1.0 - minf(1.0, seconds / RISE), 3.0)
	if seconds < RISE:
		token.global_position = from + Vector3.UP * 0.5 * up
		token.scale = Vector3.ONE * (1.0 + 0.2 * up)
		_heat(token, Color.WHITE.lerp(COOL, 0.45 * up))
		return
	var t := smoothstep(0.0, 1.0, (seconds - RISE) / studio_profile.rettung_dauer)
	token.global_position = trail.path.call(t)
	token.scale = Vector3.ONE * lerpf(1.2, size * 1.25, t)
	token.rotation.y = 0.35 * sin(PI * t)
	_heat(token, Color.WHITE.lerp(COOL, 0.45 * (1.0 - t)))
	trail.at(t)


## No mission counts it: it rises and becomes light.
static func _dissolve(t: float, token: MeshInstance3D, from: Vector3) -> void:
	token.global_position = from + Vector3.UP * 1.4 * (1.0 - (1.0 - t) * (1.0 - t))
	token.scale = Vector3.ONE * maxf(0.01, 1.2 * (1.0 - t * t))
	_heat(token, Color.WHITE.lerp(COOL, t))
