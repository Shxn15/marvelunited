class_name PreviewFeel
extends RefCounted
## WIP "Aktionsknöpfe mit Gefühl": from one hand card to the next the symbols of the preview
## change over instead of jumping. A symbol both cards have stays and slides to its row, a
## dropped one shrinks, a new one pops up. The rows themselves change at once; what is seen
## here are leftovers and offsets.

static var studio_profile := preload("res://design/studio.tres")
const ROW := 55.0
## Between two cards the preview is empty for a moment (milliseconds).
const GAP := 170

var _layer: Control
## Symbol -> what is left of its row: {row, y, total, at}.
var _left := {}


func _init(dock: Control, origin: Vector2) -> void:
	_layer = Control.new()
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.position = origin
	dock.add_child(_layer)


## The place of the first row in the dock.
func settle(origin: Vector2) -> void:
	_layer.position = origin


## The table was refreshed and the rows were taken away; the next ones just stand there.
func forget(rows: Array[Control]) -> void:
	for i in rows.size():
		if is_instance_valid(rows[i]):
			_left[rows[i].name] = {"row": null, "y": ROW * i, "total": rows[i].get_meta("total", 0), "at": Time.get_ticks_msec()}


func leave(rows: Array[Control]) -> void:
	for i in rows.size():
		var row := rows[i]
		if not is_instance_valid(row) or row.is_queued_for_deletion():
			continue
		_drop(row.name)
		row.get_parent().remove_child(row)
		_layer.add_child(row)
		row.position = Vector2(0, ROW * i)
		_left[row.name] = {"row": row, "y": ROW * i, "total": row.get_meta("total", 0), "at": Time.get_ticks_msec()}
		_move(row, Vector2.ZERO, 0.7, 0.0, studio_profile.vorschau_dauer * 0.55, 0.0, Tween.TRANS_QUAD).chain().tween_callback(row.queue_free)


func enter(row: Control, index: int) -> void:
	var old: Dictionary = _left.get(row.name, {})
	var time: float = studio_profile.vorschau_dauer
	if old.is_empty() or Time.get_ticks_msec() - int(old.at) > GAP:
		_drop(row.name)
		_pose(row, Vector2(-16, 0), 0.72, 0.0)
		_move(row, Vector2.ZERO, 1.0, 1.0, time, time * 0.3 + index * 0.012, Tween.TRANS_BACK)
		return
	var ghost: Control = old.row if is_instance_valid(old.row) else null
	var size := ghost.offset_transform_scale.x if ghost != null and ghost.offset_transform_enabled else 1.0
	_pose(row, Vector2(0, old.y - ROW * index), size, ghost.modulate.a if ghost != null else 1.0)
	_drop(row.name)
	_move(row, Vector2.ZERO, 1.0, 1.0, time, 0.0, Tween.TRANS_CUBIC)
	var count: Control = row.get_node_or_null("Count")
	if count != null and int(old.total) != int(row.get_meta("total", 0)):
		_pose(count, Vector2.ZERO, 1.6, 1.0)
		_move(count, Vector2.ZERO, 1.0, 1.0, time * 1.4, 0.0, Tween.TRANS_BACK)


func _drop(key: StringName) -> void:
	var old: Dictionary = _left.get(key, {})
	if not old.is_empty() and is_instance_valid(old.row):
		_layer.remove_child(old.row)
		old.row.queue_free()
	_left.erase(key)


static func _pose(node: Control, shift: Vector2, size: float, alpha: float) -> void:
	node.offset_transform_enabled = true
	node.offset_transform_visual_only = true
	node.offset_transform_pivot_ratio = Vector2(0.15, 0.5)
	node.offset_transform_position = shift
	node.offset_transform_scale = Vector2.ONE * size
	node.modulate.a = alpha


static func _move(node: Control, shift: Vector2, size: float, alpha: float, time: float, wait: float, kind: Tween.TransitionType) -> Tween:
	var old: Tween = node.get_meta("change") if node.has_meta("change") else null
	if old != null:
		old.kill()
	if not node.offset_transform_enabled:
		_pose(node, Vector2.ZERO, 1.0, node.modulate.a)
	var tween := node.create_tween().set_parallel().set_trans(kind).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "offset_transform_position", shift, time).set_delay(wait)
	tween.tween_property(node, "offset_transform_scale", Vector2.ONE * size, time).set_delay(wait)
	tween.tween_property(node, "modulate:a", alpha, time * 0.7).set_delay(wait).set_trans(Tween.TRANS_LINEAR)
	node.set_meta("change", tween)
	return tween
