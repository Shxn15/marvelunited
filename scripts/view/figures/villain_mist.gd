class_name VillainMist
extends Node3D
## WIP "Schurken im Nebel" (WipSettings.VILLAIN_MIST): dark red mist creeps out from under the
## figure of every enemy and up behind it. So he is found at once, also when the same character
## stands on the table as a hero. A child of the figure, of whatever kind that one is.

static var studio_profile := preload("res://design/studio.tres")
const SHADER := preload("res://scripts/view/figures/villain_mist.gdshader")
const EDGE := Color("#c8101c")
const WIDTH := 2.6
## The standing parts lean back like the frame: one around it, one before and one behind its foot.
const SHEET := Vector2(2.4, 2.6)
const AROUND := Vector3(0.0, 0.10, -0.02)
const VEIL := Vector2(2.0, 0.9)
const BEFORE := Vector3(0.0, 0.20, 0.17)
const BEHIND := Vector3(0.0, 0.20, -0.26)

static var _smoke: WeakRef


## Gives the figure of an enemy its mist, or takes it away.
static func sync(figure: Puck) -> void:
	var wanted := figure.enemy and WipSettings.enabled(WipSettings.VILLAIN_MIST)
	var there := figure.get_node_or_null("Mist")
	if wanted and there == null:
		figure.add_child(VillainMist.new())
	elif not wanted and there != null:
		figure.remove_child(there)
		there.queue_free()
	if figure.stand != null:
		figure.stand.set_backlight(EDGE if wanted else Color.BLACK)


func _init() -> void:
	name = "Mist"
	var smoke := _texture()
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * WIDTH
	_add(ground, smoke, 0).position.y = 0.022
	_stand(SHEET, 0.2, AROUND, 1, smoke)
	_stand(VEIL, 0.0, BEFORE, 2, smoke)
	_stand(VEIL, 0.0, BEHIND, 2, smoke)


func _stand(size: Vector2, below: float, at: Vector3, part: int, smoke: Texture2D) -> void:
	var wall := QuadMesh.new()
	wall.size = size
	wall.center_offset = Vector3(0.0, size.y * 0.5 - below, 0.0)
	var up := _add(wall, smoke, part)
	up.position = at
	up.rotation_degrees.x = HoloStand.LEAN


func _add(mesh: Mesh, smoke: Texture2D, part: int) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("smoke", smoke)
	material.set_shader_parameter("part", part)
	material.set_shader_parameter("strength", studio_profile.nebel_staerke)
	# Below everything else that is see-through; the wisps in front over the figure.
	material.render_priority = HoloStand.PRIORITY + 1 if part == 2 else -1
	var sheet := MeshInstance3D.new()
	sheet.mesh = mesh
	sheet.material_override = material
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	return sheet


## Seamless smoke, shared by all enemies on the table.
static func _texture() -> Texture2D:
	var known: Texture2D = _smoke.get_ref() if _smoke != null else null
	if known != null:
		return known
	var image := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var layers: Array[Image] = []
	for i in 2:
		var noise := FastNoiseLite.new()
		noise.seed = 11 + i
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.022
		noise.fractal_octaves = 4
		layers.append(noise.get_seamless_image(128, 128))
	for y in 128:
		for x in 128:
			# More contrast: the noise keeps close to its middle.
			image.set_pixel(x, y, Color(smoothstep(0.18, 0.82, layers[0].get_pixel(x, y).r), smoothstep(0.18, 0.82, layers[1].get_pixel(x, y).r), 0.0))
	image.generate_mipmaps()
	var made := ImageTexture.create_from_image(image)
	_smoke = weakref(made)
	return made
