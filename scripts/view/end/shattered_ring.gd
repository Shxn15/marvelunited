class_name ShatteredRing
extends Control
## The beaten villain's picture at the end of the hero's flames: it trembles, the flames strike it,
## it stands cracked for a moment and bursts like glass. The pieces tumble out of the screen and
## nothing of it is left. Seconds; `struck` tells the end screen to shake.

signal struck
signal burst

const PAINT := preload("res://scripts/view/end/end_ring.gdshader")
const Art := preload("res://scripts/view/turn/turn_art.gd")
const RADIUS := 120.0
## Where the flames hit, as a part of the radius.
const HIT := Vector2(-0.93, 0.02)
const PIECES := 30
const STRIKE := 0.80
const BURST := 0.97
const GONE := 2.6
const FALL := 1050.0
const PLAIN := Vector2(2, 2)

var _age := 0.0
var _pieces: Array = []
var _dust: Array = []
var _paint := ShaderMaterial.new()


class Piece extends RefCounted:
	var shape: PackedVector2Array
	var uv: PackedVector2Array
	var middle: Vector2
	var speed: Vector2
	var spin: float
	var flip: float
	var phase: float
	## Above 0 it comes towards the viewer.
	var near: float


func _init(id: String) -> void:
	size = Vector2.ONE * RADIUS * 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TableStyle.portrait(id)
	var crop := Art.face_crop(id, picture)
	_paint.shader = PAINT
	_paint.set_shader_parameter("pic", picture)
	_paint.set_shader_parameter("crop_at", Vector2(crop.x, crop.y))
	_paint.set_shader_parameter("crop", Vector2(crop.z, crop.w))
	material = _paint
	_break()


## Cells around random points, small ones where the blow lands.
func _break() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var circle := PackedVector2Array()
	for i in 48:
		circle.append(Vector2.from_angle(TAU * i / 48.0) * RADIUS)
	var seeds: Array[Vector2] = []
	while seeds.size() < PIECES:
		var at := HIT + Vector2.from_angle(rng.randf_range(-1.5, 1.5)) * (0.12 + 1.8 * pow(rng.randf(), 1.25))
		if at.length() < 0.98:
			seeds.append(at * RADIUS)
	for own in seeds:
		var cell := circle
		for other in seeds:
			if other != own and not cell.is_empty():
				cell = _nearer(cell, own, other)
		if cell.size() < 3:
			continue
		var piece := Piece.new()
		for p in cell:
			piece.middle += p / cell.size()
		for p in cell:
			piece.shape.append(p - piece.middle)
			piece.uv.append(p / (RADIUS * 2.0) + Vector2(0.5, 0.5))
		var away := piece.middle - HIT * RADIUS
		var force := remap(away.length(), 0.0, RADIUS * 2.0, 620.0, 260.0) * rng.randf_range(0.75, 1.25)
		piece.speed = away.normalized() * force + Vector2(-120, -230)
		piece.spin = rng.randf_range(-6.0, 6.0)
		piece.flip = rng.randf_range(4.0, 13.0)
		piece.phase = rng.randf() * TAU
		piece.near = maxf(0.0, rng.randf_range(-0.5, 0.9))
		_pieces.append(piece)
	# The ones that come close fly in front.
	_pieces.sort_custom(func(a: Piece, b: Piece) -> bool: return a.near < b.near)
	for i in 34:
		_dust.append([Vector2.from_angle(rng.randf_range(-2.2, 2.2)) * rng.randf_range(180, 820), rng.randf_range(2.0, 7.0), rng.randf() * TAU])


## The part of a convex shape that is nearer to `own` than to `other`.
static func _nearer(cell: PackedVector2Array, own: Vector2, other: Vector2) -> PackedVector2Array:
	var middle := (own + other) * 0.5
	var way := other - own
	var result := PackedVector2Array()
	for i in cell.size():
		var a := cell[i - 1]
		var b := cell[i]
		var da := (a - middle).dot(way)
		var db := (b - middle).dot(way)
		if (da < 0.0) != (db < 0.0):
			result.append(a.lerp(b, da / (da - db)))
		if db < 0.0:
			result.append(b)
	return result


func _process(delta: float) -> void:
	var before := _age
	_age += delta
	if before < STRIKE and _age >= STRIKE:
		struck.emit()
	if before < BURST and _age >= BURST:
		burst.emit()
	if _age >= GONE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var middle := size * 0.5
	if _age < BURST:
		_draw_whole(middle)
		return
	var t := _age - BURST
	var drag := (1.0 - exp(-2.2 * t)) / 2.2
	for d: Array in _dust:
		var fade := 1.0 - t / 0.7
		if fade > 0.0:
			var at: Vector2 = middle + HIT * RADIUS * 0.6 + d[0] * drag * 1.2 + Vector2(0, FALL * 0.35 * t * t)
			var tip: Vector2 = Vector2.from_angle(d[2] + t * 9.0) * d[1]
			_shape(PackedVector2Array([at + tip, at + tip.orthogonal() * 0.5, at - tip]), Color(0.75, 0.97, 1.0, fade))
	for piece: Piece in _pieces:
		var at := middle + piece.middle + piece.speed * drag * 1.5 + Vector2(0, FALL * 0.5 * t * t)
		var turned := cos(piece.flip * t + piece.phase * minf(1.0, t * 4.0) * 0.4)
		var big := 1.0 + piece.near * t * 1.6
		var pose := Transform2D(piece.spin * t, Vector2(big, big * (signf(turned) * maxf(0.08, absf(turned)))), 0.0, at)
		# Glass flashes in the moment it faces the light.
		var shine := 0.62 + 0.4 * absf(turned) + 1.5 * pow(maxf(0.0, turned), 24.0) * smoothstep(0.03, 0.2, t)
		var points: PackedVector2Array = pose * piece.shape
		_shape(_grown(points, 2.2), Color(0.72, 0.95, 1.0, 0.9))
		draw_polygon(points, PackedColorArray([Color(shine, shine, shine * 1.04)]), piece.uv)


func _draw_whole(middle: Vector2) -> void:
	# It feels the flames coming.
	var fear := smoothstep(STRIKE - 0.45, STRIKE, _age) * 2.6
	var hit := _age >= STRIKE
	var off := Vector2(sin(_age * 91.0), cos(_age * 77.0)) * fear
	if hit:
		off = Vector2(13.0 * exp(-(_age - STRIKE) * 16.0) + 4.0, 0) + Vector2(sin(_age * 130.0), cos(_age * 111.0)) * 2.0
	var light := 1.7 if hit and _age < STRIKE + 0.034 else 1.0
	for piece: Piece in _pieces:
		var gap := piece.middle * 0.035 if hit else Vector2.ZERO
		var points: PackedVector2Array = Transform2D(0.0, middle + piece.middle + off + gap) * piece.shape
		if hit:
			_shape(_grown(points, 1.0), Color(0.85, 1.0, 1.0))
		draw_polygon(points, PackedColorArray([Color(light, light, light)]), piece.uv)
	if hit:
		var star := PackedVector2Array()
		var swell := 1.0 + 5.0 * (_age - STRIKE)
		for i in 28:
			star.append(middle + HIT * RADIUS + Vector2.from_angle(TAU * i / 28.0 + 0.1) * ([92.0, 26.0, 55.0, 23.0][i % 4] * (1.4 if i % 8 == 0 else 1.0)) * swell)
		_shape(star, Color("#eafcff"))


func _shape(points: PackedVector2Array, color: Color) -> void:
	var uv := PackedVector2Array()
	uv.resize(points.size())
	uv.fill(PLAIN)
	draw_polygon(points, PackedColorArray([color]), uv)


static func _grown(points: PackedVector2Array, by: float) -> PackedVector2Array:
	var middle := Vector2.ZERO
	for p in points:
		middle += p / points.size()
	var result := PackedVector2Array()
	for p in points:
		result.append(p + (p - middle).normalized() * by)
	return result
