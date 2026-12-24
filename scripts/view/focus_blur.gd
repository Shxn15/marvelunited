class_name FocusBlur
extends CanvasLayer
## WIP "Tiefenunschärfe beim Heranfahren" (WipSettings.FOCUS_BLUR): close to a location or the
## dashboard that one stays sharp and everything around it gets soft. In the view of the whole
## table, while a figure is moved, a target is chosen or the villain plays, all is sharp.
## Between the table and the HUD, so texts and cards of the HUD never blur.

static var studio_profile := preload("res://design/studio.tres")
## Zoom (BoardControls.zoom_amount()) at which it begins and is complete.
const FROM := 0.32
const FULL := 0.66
## How far the view may be centred beside a place that still counts as in focus.
const NEAR := 2.4
const FADE := 6.0
## What belongs to a location, from its middle: the tile, its threat card and the heads of the
## figures; and to the dashboard.
const LOCATION := [Vector3(-3.3, 0, -3.3), Vector3(3.3, 0, -3.3), Vector3(-3.3, 0, 3.3), Vector3(3.3, 0, 3.3),
	Vector3(-2.3, 0, 4.7), Vector3(2.3, 0, 4.7), Vector3(-2.9, 2.15, -0.5), Vector3(2.9, 2.15, -0.5)]
const TABLE := [Vector3(-4.0, 0, -3.3), Vector3(4.0, 0, -3.3), Vector3(-4.2, 0, 4.1), Vector3(4.2, 0, 4.1)]

var board: BoardView
var amount := 0.0
## The place in focus: a location, BoardControls.DASHBOARD or -1, and its points on the table.
var subject := -1
var _points := PackedVector3Array()
var _pane := ColorRect.new()
var _glass := ShaderMaterial.new()


func _init(on: BoardView) -> void:
	board = on
	layer = 0
	name = "FocusBlur"
	_glass.shader = preload("res://scripts/view/focus_blur.gdshader")
	_pane.material = _glass
	_pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pane.hide()
	add_child(_pane)


## The board has moved its camera already: a parent runs before its children.
func _process(delta: float) -> void:
	var next := _find()
	var wanted := smoothstep(FROM, FULL, board.zoom_amount()) if next != -1 else 0.0
	if next != -1:
		_pull_focus(next, delta)
	amount = move_toward(lerpf(amount, wanted, minf(1.0, delta * FADE)), wanted, delta * 0.1)
	_pane.visible = amount > 0.01 and _points.size() > 2
	if _pane.visible:
		_draw_outline()


## -1: everything is sharp.
func _find() -> int:
	var game := board.game
	if not WipSettings.enabled(WipSettings.FOCUS_BLUR) or board.zoom_amount() <= FROM or board.moving or board._grab != null \
			or not game.pending.is_empty() or game.phase == GameController.Phase.VILLAIN or game.game_over:
		return -1
	if board._inspect != -1:
		return board._inspect
	var best := -1
	var gap := NEAR
	for tile in board.location_views:
		var off := _flat(tile.position - board._focus)
		if off < gap:
			gap = off
			best = tile.index
	if _flat(board._core.position - board._focus) < gap:
		best = BoardControls.DASHBOARD
	return best


static func _flat(way: Vector3) -> float:
	return Vector2(way.x, way.z).length()


## From one place to the next the sharp part wanders over the table.
func _pull_focus(to: int, delta: float) -> void:
	subject = to
	var middle := board._core.position if to == BoardControls.DASHBOARD else board.location_position(to)
	var shape: Array = TABLE if to == BoardControls.DASHBOARD else LOCATION
	var sudden := _points.is_empty() or amount < 0.02
	for i in LOCATION.size():
		var goal: Vector3 = middle + shape[i % shape.size()]
		if sudden:
			if i == 0:
				_points.clear()
			_points.append(goal)
		else:
			_points[i] = _points[i].lerp(goal, minf(1.0, delta * 8.0))


func _draw_outline() -> void:
	var on_screen := PackedVector2Array()
	for point in _points:
		on_screen.append(board.camera.unproject_position(board.to_global(point)))
	var hull := Geometry2D.convex_hull(on_screen)
	# The last corner is the first one again.
	hull.remove_at(hull.size() - 1)
	_glass.set_shader_parameter("corners", hull.size())
	hull.resize(16)
	_glass.set_shader_parameter("outline", hull)
	_glass.set_shader_parameter("screen", board.get_viewport().get_visible_rect().size)
	_glass.set_shader_parameter("radius", studio_profile.tiefe_unschaerfe * 0.001)
	_glass.set_shader_parameter("reach", studio_profile.tiefe_verlauf * 0.01)
	_glass.set_shader_parameter("amount", amount)
