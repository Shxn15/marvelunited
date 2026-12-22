class_name ShockWave
extends MeshInstance3D
## The wave a heavy impact sends over the table: the BAM! of a villain (BamBlow) and the
## landing of the villain's figure at the start (TableSetup). The caller's clock drives it.

const INK := preload("res://scripts/view/shock_wave.gdshader")
## Above cards and tokens, so that the wave runs over the whole location.
const HEIGHT := 0.15


static func spread(board: Node3D, at: Vector3, tint: Color, reach: float) -> ShockWave:
	var wave := ShockWave.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * reach * 2.0
	wave.mesh = plane
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := ShaderMaterial.new()
	ink.shader = INK
	ink.render_priority = 4
	ink.set_shader_parameter("tint", tint.lightened(0.18))
	ink.set_shader_parameter("reach", reach)
	wave.material_override = ink
	board.add_child(wave)
	wave.global_position = Vector3(at.x, HEIGHT, at.z)
	return wave


## `front`: how far it has come; `done`: 1 when it has covered its way, then it fades.
func run(front: float, done: float) -> void:
	var ink := material_override as ShaderMaterial
	ink.set_shader_parameter("front", front)
	ink.set_shader_parameter("width", lerpf(0.95, 0.35, clampf(done, 0.0, 1.0)))
	ink.set_shader_parameter("strength", 1.0 - smoothstep(0.55, 1.25, done))
	visible = done < 1.25
