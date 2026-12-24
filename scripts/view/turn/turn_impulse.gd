extends Node2D
## Draw in the banner's local coordinates. Key times are exposure numbers
## at 60 Hz, sampled from elapsed time even on slower or faster displays.
const FPS := 60.0
const HIT := 5.0 / FPS
const RELEASE := 61.0 / FPS
const DURATION := 68.0 / FPS
# Map the entrance to the original portrait/lettering curves. Hold the
# impact for three exposures, then set the two lines in quick succession.
const ARRIVAL := [0.0, 0.044, 0.074, 0.098, 0.128, 0.165, 0.165, 0.165,
	0.22, 0.248, 0.248, 0.295, 0.295, 0.328, 0.35]
const CELS := [0, 2, 6, 9, 13, 15]
const CHARGE := {
	5: 0.94, 6: 0.94, 7: 0.94, 8: 0.68, 9: 0.5, 10: 0.5, 11: 0.23, 12: 0.23,
	27: 0.6, 28: 0.6, 29: 0.46, 30: 0.18, 45: 0.41, 46: 0.41, 47: 0.18,
	61: 0.83, 62: 0.60,
}
const COLD := [Color("#055bfd"), Color("#00eaff"), Color("#eaffff")]
const HOT := [Color("#d31241"), Color("#ff7623"), Color("#fff5d5")]
## WIP "Zugbanner im Comic-Takt" (WipSettings.TURN_BEAT): from the blow until the banner leaves
## everything on it changes together, once every so many exposures: 15 pictures a second.
const STEP := 4
var beat := -1
## The exposure all painted parts show: `beat` itself, or the last one on the common beat.
var shown := -1
var fleck_time := 0.0
## As the headline of the end screen the banner never leaves: after the blow flames and lightning
## go on in the same beat for as long as it is shown.
var endless := false
## Endless: beat of the round -> picture with a bolt or a glint in it. All others are calm.
const ROUND := 26
const BOLTS := {2: 26, 3: 28, 4: 30, 11: 45, 12: 47, 18: 28, 19: 30, 20: 12}
const CALM := [33, 37, 41]
var _colors := COLD


func pose(time: float, held: bool, edge: float, direction: float, paint: ShaderMaterial) -> float:
	transform = Transform2D(Vector2(direction, 0), Vector2.DOWN, Vector2(edge, 0))
	_colors = HOT if direction < 0 else COLD
	if endless and time * FPS >= 21.0:
		return _burn_on(paint, time)
	# A held announcement never enters the exit or loops the lightning.
	var tick := floori(time*FPS + 0.00001)
	beat = mini(tick, 60 if held else 67)
	var steady := WipSettings.enabled(WipSettings.TURN_BEAT)
	if steady:
		return _keep_time(paint, time)
	shown = beat
	var age: float
	if beat < ARRIVAL.size():
		age = ARRIVAL[beat]
	elif beat < 61:
		age = 0.36 + (time*FPS - 15.0)*0.0193
	else:
		age = 1.25 + 0.20*(time-RELEASE)/(DURATION-RELEASE)
	# Paint on fives during the reading pause. The ring glint keeps its own clock.
	var ink_time := age
	fleck_time = age
	if beat >= 15 and beat < 61:
		ink_time = 0.36 + floorf((beat-15)/5.0)*0.0965
		# End the radial burst as the title settles, then step the fine chips.
		fleck_time = ink_time + 0.26
	paint.set_shader_parameter("age", ink_time)
	paint.set_shader_parameter("charge", CHARGE.get(beat, 0.0))
	paint.set_shader_parameter("tile", float(CELS[floori(beat/2.0) % CELS.size()]))
	queue_redraw()
	return age


## One clock for flames, lightning, glints, portrait and lettering. Only the first dive and
## the flight out run smoothly.
func _keep_time(paint: ShaderMaterial, time: float) -> float:
	shown = on_beat(beat)
	var age: float
	if shown < ARRIVAL.size():
		age = ARRIVAL[shown]
	elif shown < 61:
		age = 0.36 + (shown - 15) * 0.0193
	else:
		age = 1.25 + 0.20*(time-RELEASE)/(DURATION-RELEASE)
	fleck_time = age
	paint.set_shader_parameter("age", age)
	paint.set_shader_parameter("charge", CHARGE.get(shown, 0.0))
	paint.set_shader_parameter("tile", float(CELS[posmod(floori((shown - 5) / float(STEP)), CELS.size())]))
	queue_redraw()
	return age


func _burn_on(paint: ShaderMaterial, time: float) -> float:
	beat = floori(time * FPS + 0.00001)
	var step := floori((beat - 5) / float(STEP))
	shown = BOLTS.get(step % ROUND, CALM[step % CALM.size()])
	fleck_time = 0.36 + (time * FPS - 15.0) * 0.0193
	var age := 0.36 + (5 + step * STEP - 15) * 0.0193
	paint.set_shader_parameter("age", age)
	paint.set_shader_parameter("charge", heat(time))
	paint.set_shader_parameter("tile", float(CELS[step % CELS.size()]))
	queue_redraw()
	return age


## How strongly the endless flames burn at this moment (0 to 1): the light on the heroes follows.
static func heat(time: float) -> float:
	var step := floori((time * FPS - 5.0) / STEP)
	return maxf(CHARGE.get(BOLTS.get(posmod(step, ROUND), 0), 0.0), 0.24 + 0.10 * sin(step * 1.9) + 0.07 * sin(step * 0.61))


static func on_beat(at: int) -> int:
	return at if at < 5 or at >= 61 else 5 + floori((at - 5) / float(STEP)) * STEP


func _slash(a: Vector2, b: Vector2, w: float, c: Color) -> void:
	var dir := (b-a).normalized()
	var ortho := dir.orthogonal()*w
	var m := a.lerp(b, 0.36)
	draw_colored_polygon(PackedVector2Array([a, m-ortho, b, m+ortho]), c)


func _spark(p: Vector2, a: float) -> void:
	for j in 6:
		draw_circle(p, 3.0+j*3.0, Color(_colors[1], 0.095*a))
	_slash(p-Vector2(53, -6), p+Vector2(91, -10), 2.6, Color(Color.WHITE, a))
	_slash(p-Vector2(4, 17), p+Vector2(5, 20), 1.9, Color(Color.WHITE, a))


func _snap(x: float, y: float, length: float, dir: float, s: float, alpha: float) -> void:
	var path := PackedVector2Array()
	for v in [Vector2(0, 0), Vector2(0.32, 1), Vector2(0.245, -0.36), Vector2(0.62, 0.42), Vector2(0.565, -0.74), Vector2(1, 0)]:
		var dx: float = v.x*length
		path.append(Vector2(x+dx, y+dx*dir+s*v.y))
	for j in 3:
		var col: Color = _colors[j]
		col.a = alpha*[0.24, 0.85, 1.0][j]
		draw_polyline(path, col, [13.0, 6.0, 2.4][j], true)
	_slash(path[4], path[5]+Vector2(38.0, dir*38.0), 2.3, Color(Color.WHITE, alpha))
	if alpha > 0.85:
		_spark(path[3], alpha*0.83)


func _draw() -> void:
	match shown:
		1, 2, 3, 4:
			var x: float = [0.0, 327.0, 796.0, 1160.0, 1310.0][beat]
			_slash(Vector2(x-650, 0), Vector2(x+50, 0), 5.0, _colors[2])
			_slash(Vector2(x-375, -18), Vector2(x-5, -8), 2.6, _colors[1])
			_spark(Vector2(x, 0), 0.92)
		5, 6, 7:
			_snap(305, -119, 305, 0.096, -14, 1.0)
			_snap(346, 103, 198, -0.063, 8, 0.96)
			for j in 17:
				var vec := Vector2.from_angle(2.4*j)
				var p := Vector2(238, 0)+vec*166.0
				if p.x < 362 or absf(p.y) > 80:
					_slash(p, p+vec*(18.0+(j*31)%35), 3.7, _colors[2])
		8, 9:
			_snap(535, -96, 310, 0.125, -13, 1.0)
			_snap(454, 98, 233, -0.095, 10, 0.76)
		10, 11:
			_snap(808, -50, 287, 0.136, -9, 0.98)
			_snap(690, 74, 242, -0.16, 10, 0.79)
		12, 13, 14:
			_snap(1004, -21, 224, 0.089, -6, 0.62)
			_spark(Vector2(1224, 0), 0.77)
		26, 27:
			_snap(365, 104, 224, -0.085, 9, 0.68)
		28, 29:
			_snap(637, 77, 264, -0.144, 12, 0.99)
		30, 31:
			_snap(925, 32, 220, -0.10, 7, 0.66)
		45, 46:
			_snap(397, -114, 250, 0.09, -12, 0.81)
		47, 48:
			_snap(766, -63, 220, 0.145, -9, 0.8)
		61, 62, 63:
			_snap(814, -29, 235, 0.081, -7, 0.93)
		64, 65, 66:
			_spark(Vector2(1220+(beat-64)*155, 0), 0.9)
