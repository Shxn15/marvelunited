class_name SymbolThrow
extends Control
## WIP "Treffer aus Licht" (WipSettings.HOLO_HIT): the symbol that pays for a blow flies from
## its button in the ActionDock to the enemy and arrives together with the hero. Only a
## picture above the HUD; it takes no input and ends by itself.

const STEPS := 14
const TAIL := 0.55
const SIZE := 58.0
const BULGE := 0.16
var _texture: Texture2D
var _from: Vector2
## Callable() -> Vector2: where the enemy is on the screen, also while the camera moves.
var _aim: Callable
var _to: Vector2
var _seconds := 0.2
var _elapsed := 0.0


## `paid` comes from ActionDock.paid() at the moment of the action; empty shows nothing.
static func fly(parent: Control, paid: Dictionary, aim: Callable, seconds: float) -> SymbolThrow:
	if paid.is_empty() or not HoloMoves.on():
		return null
	var flyer := SymbolThrow.new()
	flyer._texture = paid.texture
	flyer._from = paid.at
	flyer._aim = aim
	flyer._to = aim.call()
	flyer._seconds = maxf(0.05, seconds)
	flyer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flyer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	flyer.z_index = 40
	parent.add_child(flyer)
	return flyer


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _seconds:
		queue_free()
		hide()
		return
	_to = _aim.call()
	queue_redraw()


func _way(t: float) -> Vector2:
	# The way bulges upwards, whichever side the enemy stands on.
	var bend := (_to - _from).orthogonal() * BULGE
	return _from.lerp(_to, t) + (bend if bend.y < 0.0 else -bend) * sin(PI * t)


func _draw() -> void:
	var raw := clampf(_elapsed / _seconds, 0.0, 1.0)
	# Off with a jerk, then ever faster into the enemy.
	var head := lerpf(raw, raw * raw, 0.7)
	_draw_tail(maxf(0.0, head - TAIL * raw), head)
	var side := SIZE * lerpf(1.0, 0.8, head)
	draw_set_transform(_way(head), -0.5 * sin(PI * head))
	draw_texture_rect(_texture, Rect2(-Vector2.ONE * side * 0.5, Vector2.ONE * side), false)
	draw_set_transform(Vector2.ZERO)


## A soft ribbon of light: clear at both edges, brightest in the middle and at the symbol.
func _draw_tail(tail: float, head: float) -> void:
	if head - tail < 0.01:
		return
	var middle := PackedVector2Array()
	var above := PackedVector2Array()
	var below := PackedVector2Array()
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var way := lerpf(tail, head, t)
		var here := _way(way)
		var side := (_way(way + 0.01) - _way(way - 0.01)).normalized().orthogonal() * SIZE * 0.34 * t
		middle.append(here)
		above.append(here + side)
		below.append(here - side)
	for i in STEPS:
		var a := float(i) / STEPS
		var b := float(i + 1) / STEPS
		var inner_a := Color(HoloHit.BLUE.lerp(HoloHit.ICE, a), 0.85 * a * a)
		var inner_b := Color(HoloHit.BLUE.lerp(HoloHit.ICE, b), 0.85 * b * b)
		for edge: PackedVector2Array in [above, below]:
			# The first pair begins in one point and would be no polygon.
			if i == 0:
				draw_primitive(PackedVector2Array([middle[0], middle[1], edge[1]]),
					PackedColorArray([inner_a, inner_b, Color(inner_b, 0.0)]), PackedVector2Array())
				continue
			draw_primitive(PackedVector2Array([middle[i], middle[i + 1], edge[i + 1], edge[i]]),
				PackedColorArray([inner_a, inner_b, Color(inner_b, 0.0), Color(inner_a, 0.0)]), PackedVector2Array())
