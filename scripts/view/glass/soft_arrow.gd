class_name SoftArrow
extends Control
## WIP: the arrow of the storyline without a box. It fades with what is hidden on its side,
## glows below the pointer and gives way when it is clicked. The button it lies on takes the click.

var _button: BaseButton
var _way := 1.0
var _near := 0.0
var _push := 0.0
var _show := 0.0


func _init(button: BaseButton, way: float) -> void:
	_button = button
	_way = way
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.add_child(self)
	button.pressed.connect(func() -> void: _push = 1.0)


func _process(delta: float) -> void:
	var on := 0.0 if _button.disabled else 1.0
	var over := 1.0 if on > 0.0 and _button.is_hovered() else 0.0
	if is_equal_approx(_show, on) and is_equal_approx(_near, over) and _push <= 0.0:
		return
	_show = move_toward(_show, on, delta * 5.0)
	_near = move_toward(_near, over, delta * 7.0)
	_push = maxf(0.0, _push - delta * 4.5)
	queue_redraw()


func _draw() -> void:
	if _show <= 0.0:
		return
	var middle := _button.size * 0.5 + Vector2(_way * (3.0 * _near + 5.0 * _push), 0)
	var glow := _show * (0.05 + 0.10 * _near + 0.12 * _push)
	for i in 5:
		draw_circle(middle, 9.0 + i * 5.5, Color(0.45, 0.85, 1.0, glow * 0.42), true, -1.0, true)
	var half := Vector2(5.5, 12.0) * (1.0 + 0.10 * _near - 0.10 * _push)
	draw_polyline(PackedVector2Array([middle + Vector2(-half.x * _way, -half.y), middle + Vector2(half.x * _way, 0), middle + Vector2(-half.x * _way, half.y)]),
		Color(Color("#9fe4ff").lerp(Color.WHITE, maxf(_near, _push)), _show), 4.4, true)
