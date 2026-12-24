class_name PickArrow
extends Node3D
## One arrow of light over something the player can choose (TablePick), with a small circle of
## light on the table below it. The node itself lies on that spot. All arrows move in the same
## beat, slow and soft; the one below the mouse comes down and lights up, the chosen one stabs
## the table.

static var studio_profile := preload("res://design/studio.tres")
## The same colours as everywhere: gold moves, red harms, ice blue helps.
const TINTS := {ChoiceSpots.MOVE: Color("#ffc53d"), ChoiceSpots.HARM: Color("#ff3a2e"), ChoiceSpots.HELP: Color("#79dcff")}
## The tip in the square the arrow is drawn in, as part of half its height below the middle.
const TIP := 0.735
## The arrow grows in this long; one after the other they come in a wave.
const GROW := 0.26
const STAB := 0.085
const FADE := 0.3

var spot: ChoiceMap.Spot
var gone := false
## The one token of several it stands over, and how far it stands beside it (TablePick).
var slot := -1
var aside := 0.0
var _ink := ShaderMaterial.new()
var _body := MeshInstance3D.new()
var _light: MeshInstance3D
var _born := 0.0
var _near := 0.0
var _struck := -1.0
var _from := 0.0
## Height of the figure or token the arrow stands over.
var _rise := 0.0
var _beside := NAN
var _ring := 0.0


func _init(p_spot: ChoiceMap.Spot, delay := 0.0) -> void:
	spot = p_spot
	_born = -delay
	var tint: Color = TINTS[spot.deed]
	_ink.shader = preload("res://scripts/view/choice/pick_arrow.gdshader")
	_ink.set_shader_parameter("tint", tint)
	_ink.render_priority = 12
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	_body.mesh = quad
	_body.material_override = _ink
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Drawn upright whatever the camera does, so its box must not be culled too early.
	_body.extra_cull_margin = 2.0
	add_child(_body)
	_light = BoardMesh.glow(self, Vector2.ONE, Vector3(0, 0.03, 0), 0.0, 0.04, 0.34)
	_light.material_override.set_shader_parameter("tint", tint)
	_light.material_override.set_shader_parameter("disc", true)
	_light.material_override.render_priority = 3
	_light.show()


## On the table at `at`, over something `rise` high; the circle of light has the radius `ring`.
func seat(at: Vector3, rise := 0.0, ring := 0.31) -> void:
	position = at
	_rise = rise
	if not is_equal_approx(ring, _ring):
		_ring = ring
		_light.material_override.set_shader_parameter("half_size", Vector2.ONE * ring)
		(_light.mesh as PlaneMesh).size = Vector2.ONE * (ring + 0.34) * 2.0


## Half the height of the arrow in the world.
func half_height() -> float:
	return studio_profile.pfeil_groesse * 0.5


## Where its tip is between up and down.
func tip() -> Vector3:
	return position + Vector3.UP * (_rise + studio_profile.pfeil_hoehe)


## `beat` runs from -1 (down) to 1 (up), the same for all arrows; `time` moves the lines.
func advance(delta: float, beat: float, time: float, near: bool) -> void:
	_born += delta
	# It does not jump to its other side while the table turns.
	_beside = aside if is_nan(_beside) else lerpf(_beside, aside, 1.0 - exp(-12.0 * delta))
	var size := half_height() / TIP
	if _struck >= 0.0:
		_struck += delta
		var fall := minf(1.0, _struck / STAB)
		var fade := clampf((_struck - STAB) / FADE, 0.0, 1.0)
		gone = fade >= 1.0
		_draw(lerpf(_from, -0.05, fall * fall), size, (2.0 - fade * 0.6) * (1.0 - fade), time)
		_light.scale = Vector3.ONE * (1.0 + 2.1 * (1.0 - pow(1.0 - fade, 3.0)))
		_light.material_override.set_shader_parameter("strength", 2.2 * (1.0 - fade) * fall)
		return
	_near = move_toward(_near, 1.0 if near else 0.0, delta / 0.12)
	var ease_near := _near * _near * (3.0 - 2.0 * _near)
	var here := clampf(_born / GROW, 0.0, 1.0)
	var pop := 1.0 - pow(1.0 - here, 3.0)
	var high: float = studio_profile.pfeil_hoehe + studio_profile.pfeil_schweben * beat
	high = lerpf(high, 0.1, ease_near) + (1.0 - pop) * 0.9
	_draw(high, size * (1.0 + 0.1 * ease_near), pop * (0.94 + 0.7 * ease_near), time)
	_light.scale = Vector3.ONE * (1.0 + 0.1 * beat + 0.25 * ease_near)
	_light.material_override.set_shader_parameter("strength", pop * (1.0 - 0.2 * beat + 0.8 * ease_near))


func _draw(high: float, size: float, strength: float, time: float) -> void:
	_from = high
	_body.scale = Vector3.ONE * size
	# The tip is as high above the spot as said, whatever the angle of the camera.
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var view := camera.global_basis if camera != null else Basis.IDENTITY
	_body.position = global_basis.inverse() * (Vector3.UP * (_rise + high) + view.y * size * TIP + view.x * _beside)
	_ink.set_shader_parameter("strength", strength)
	_ink.set_shader_parameter("scan", time)


## Middle of the arrow in the world, for the mouse.
func middle() -> Vector3:
	return _body.global_position


## It is chosen: down onto the table, then only light is left.
func stab() -> void:
	if _struck < 0.0:
		_struck = 0.0


func struck() -> bool:
	return _struck >= 0.0
