class_name FrontCard
extends RefCounted
## One picture taken off the wall of the gallery: it comes to the front, the rest gets dark behind it,
## and it leans towards the pointer. All places are parts of the 1600 x 900 canvas in pixels.

const SHADER := preload("res://scripts/view/gallery/front_card.gdshader")
const VEIL := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
uniform float most = 0.0;
void fragment() { ALBEDO = vec3(0.0010, 0.0055, 0.0180); ALPHA = most; }"
const PAD := 60.0
const AWAY := 24.0
const COME := 0.34
const DARK := 0.84
## Largest lean in radians.
const LEAN := 0.24

## 0: on the wall, 1: in front.
var way := 0.0
var wanted := 0.0
var _stage: MenuStage
var _sheet: MeshInstance3D
var _veil: MeshInstance3D
var _paint: ShaderMaterial
var _dark: ShaderMaterial
var _from := Rect2()
var _to := Rect2()
var _tilt := Vector2.ZERO
var _most := LEAN


func _init(stage: MenuStage) -> void:
	_stage = stage
	var night := Shader.new()
	night.code = VEIL
	_dark = GlassKit.paint(night, {})
	_veil = stage.sheet(_dark, 20)
	_paint = GlassKit.paint(SHADER, {})
	_sheet = stage.sheet(_paint, 21)
	_show()


## `from`: where it hangs, `to`: where it goes. Another one while one is in front takes its place there.
## `calm`: a board, which hardly moves; `bare`: it has an outline of its own.
func take(art: Texture2D, from: Rect2, to: Rect2, calm := false, bare := false) -> void:
	_from = from if way <= 0.0 else Rect2(to.get_center() - to.size * 0.46, to.size * 0.92)
	way = 0.0 if way <= 0.0 else 0.72
	_to = to
	wanted = 1.0
	_most = 0.05 if calm else LEAN
	_paint.set_shader_parameter("art", art)
	_paint.set_shader_parameter("dim", to.size)
	_paint.set_shader_parameter("radius", 8.0 if calm else 20.0)
	_paint.set_shader_parameter("foil_of", 0.35 if calm else 1.0)
	_paint.set_shader_parameter("bare", float(bare))
	_tilt = Vector2.ZERO


## Back onto the wall, to this place.
func put_back(to: Rect2) -> void:
	_from = to
	wanted = 0.0


func rect() -> Rect2:
	return _to


func give(art: Texture2D) -> void:
	_paint.set_shader_parameter("art", art)


func advance(delta: float, pointer: Vector2, at_once := false) -> void:
	if way == 0.0 and wanted == 0.0:
		return
	way = wanted if at_once else move_toward(way, wanted, delta / COME)
	var off := ((pointer - _to.get_center()) / _to.size * 2.0).clamp(-Vector2.ONE, Vector2.ONE)
	_tilt = _tilt.lerp(Vector2(off.x, off.y) * _most * way, 1.0 if at_once else 1.0 - exp(-delta * 10.0))
	_show()


func _show() -> void:
	_sheet.visible = way > 0.0
	_veil.visible = way > 0.0
	if way <= 0.0:
		return
	var t := smoothstep(0.0, 1.0, way)
	var middle := _from.get_center().lerp(_to.get_center(), t)
	var size := _from.size.lerp(_to.size, t)
	var room := size * (_to.size + Vector2.ONE * PAD * 2.0) / _to.size
	_sheet.basis = Basis.IDENTITY
	_stage.lay(_sheet, Rect2((middle - room * 0.5) / Vector2(1600, 900), room / Vector2(1600, 900)), AWAY)
	_sheet.basis = Basis(Vector3.UP, _tilt.x) * Basis(Vector3.RIGHT, _tilt.y) * _sheet.basis
	_paint.set_shader_parameter("tilt", _tilt)
	_paint.set_shader_parameter("fade", smoothstep(0.0, 0.25, way))
	_stage.lay(_veil, Rect2(-0.5, -0.5, 2.0, 2.0), AWAY + 2.0)
	_dark.set_shader_parameter("most", DARK * t)


func free_sheets() -> void:
	_sheet.queue_free()
	_veil.queue_free()
