class_name PawnLight
extends Node3D
## WIP "Figuren anfassen": the figure that can be taken lights up below the pointer. A ring
## around its foot and a warm edge on the figure itself, both faded in and out.

static var studio_profile := preload("res://design/studio.tres")
const TINT := Color("#ffe7a6")
const FADE := 0.1

var on := false
var _held := false
var _amount := 0.0
var _ink := ShaderMaterial.new()
var _ring: MeshInstance3D
var _tween: Tween


func _init() -> void:
	_ink.shader = preload("res://scripts/view/pawn_light.gdshader")
	_ink.set_shader_parameter("tint", TINT)
	_ring = BoardMesh.glow(self, Vector2.ONE * 1.68, Vector3(0, 0.012, 0), 0.0, 0.035, 0.42)
	_ring.material_override.set_shader_parameter("tint", TINT)
	_ring.material_override.set_shader_parameter("disc", true)


## `held`: in the hand the figure keeps its edge light, the ring stays off the table.
func turn(p_on: bool, held := false) -> void:
	if p_on == on and held == _held:
		return
	_ring.visible = p_on and not held
	on = p_on
	_held = held
	_ink.set_shader_parameter("tint", TINT)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_shine, _amount, _goal(), FADE)


## A blow in this colour, then what was before.
func flash(tint: Color) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_ink.set_shader_parameter("tint", tint)
	_tween = create_tween()
	_tween.tween_method(_shine, 2.6, _goal(), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void: _ink.set_shader_parameter("tint", TINT))


func _goal() -> float:
	return 0.0 if not on else studio_profile.greif_leuchten * (0.6 if _held else 1.0)


func _shine(amount: float) -> void:
	_amount = amount
	_ink.set_shader_parameter("strength", amount)
	(get_parent() as Puck).refresh_ink()


func amount() -> float:
	return _amount


func tint() -> Color:
	return _ink.get_shader_parameter("tint")


## What lies over the paint of the figure while it is lit.
func ink() -> Material:
	return _ink if _amount > 0.0 else null
