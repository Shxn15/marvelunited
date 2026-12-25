extends TextureRect
## Concept: the stage of the main menu, the selection and the gallery. City, opponent as large as the sky, mist,
## holo table, heroes.
const DIR := "res://design/hauptmenue/szene/"
const HoloTable := preload("res://scripts/view/holo_table.gd")
const FIELD := 24.0
var view := SubViewport.new()
var cam := Camera3D.new()
var table: Node3D
var shaders := {}
## What can be set before it is added.
var hero := "spider_man"
var lamp := Color("#2f9bff")
var foe := "green_goblin"
var foe_at := Vector2(0.824, -0.012)
var foe_high := 1.10
var foe_eyes := 1.0
## [across, down, radius, colour] on its picture.
var foe_gems: Array = []
var hero_at := 0.520
var hero_high := 0.80
var hero_foot := 0.858
var red := 1.0
var middle := Vector3(0.0, 5.0, 4.0)
var pitch := 7.5
var far := 33.0
var guests: Array = []
## Free places: {"at", "high", "foot"}, and with "ghost" a hero that is only looked at.
var open_places: Array = []
## The drawn city lies so much lower than in the main menu.
var city := 0.0
## So much further down its foot and the mist reach, where the table does not hide them.
var low := 0.0
## Where the dark roofs below the drawn houses begin.
var roofs := 0.795
## How much of its light the opponent keeps.
var foe_light := 1.0
var team_light := 1.0
var table_red := 14.5
var table_dim := 0.52
## Red sparks over the city.
var embers := 90


func shader(file: String) -> Shader:
	if not shaders.has(file):
		var s := Shader.new()
		s.code = FileAccess.get_file_as_string(DIR + "sh/" + file + ".gdshader")
		shaders[file] = s
	return shaders[file]


static func paint(s: Shader, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	for key: String in values:
		var v: Variant = values[key]
		if v is Color:
			var lin: Color = v.srgb_to_linear()
			v = Vector3(lin.r, lin.g, lin.b)
		m.set_shader_parameter(key, v)
	return m


static func own(file: String) -> Texture2D:
	var image := Image.load_from_file(DIR + file)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.size = get_window().size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	texture = view.get_texture()
	cam.current = true
	cam.fov = FIELD
	cam.far = 400.0
	view.add_child(cam)
	var tilt := deg_to_rad(pitch)
	cam.look_at_from_position(middle + Vector3(0.0, sin(tilt), cos(tilt)) * far, middle)
	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("#02060f")
	world.environment = air
	view.add_child(world)
	table = HoloTable.new()
	table.environment = air
	view.add_child(table)
	table.build(BoardView.RING_RADIUS)
	table.layout(6, 0.0, BoardView.RING_RADIUS, 1.0)
	for label: Label3D in table.labels:
		label.hide()
	table.surface.set_shader_parameter("bloom", 0.75)
	table.surface.set_shader_parameter("gloss", 0.55)
	# Only the round table: the city around it is the drawn one here.
	(table.get_child(0) as Node3D).hide()
	(table.get_child(2) as Node3D).hide()
	table.divide(Vector3(10.5, 0.0, -15.0), table_red * red)
	_dim()
	_city()
	_opponent()
	_sparks(embers, Rect2(0.56, 0.05, 0.44, 0.72), Color(1.0, 0.30, 0.16), 120.0, 5)
	_sparks(46, Rect2(0.30, 0.20, 0.42, 0.62), Color(0.35, 0.80, 1.0), 26.0, 11)
	if not hero.is_empty():
		_hero(hero, hero_at, hero_high, hero_foot, lamp)
	for g: Dictionary in guests:
		_hero(g.id, g.at, g.high, g.foot, g.get("lamp", lamp), g.get("past", 0.10), false, team_light, g.get("marked", false))
	for f: Dictionary in open_places:
		_hero(f.get("ghost", ""), f.at, f.high, f.foot, f.get("lamp", lamp), 0.0, true, 1.0, f.get("marked", false))


## The table is quieter than in a match: a sheet of night lies on it, thin around the hero.
func _dim() -> void:
	var s := Shader.new()
	s.code = "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float most = 0.5;
void fragment() {
	vec2 d = (UV - vec2(0.505, 0.70)) * vec2(1.7, 1.0);
	float a = most * smoothstep(0.12, 0.62, length(d)) * (1.0 - smoothstep(14.6, 14.9, length((UV - 0.5) * 32.0)));
	ALBEDO = vec3(0.0004, 0.003, 0.010);
	ALPHA = a;
}"
	var plane := PlaneMesh.new()
	plane.size = Vector2(32.0, 32.0)
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.position.y = 0.01
	node.material_override = paint(s, {"most": table_dim})
	node.material_override.render_priority = -2
	view.add_child(node)


## Sparks in the air: over the city red ones, at the table blue ones.
func _sparks(count: int, part: Rect2, tint: Color, away: float, seed_value: int) -> void:
	var s := Shader.new()
	s.code = "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint; uniform float strength = 1.0;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = (tint * exp(-r * r * 5.0) + vec3(1.0, 0.92, 0.85) * exp(-r * r * 40.0)) * strength * (1.0 - smoothstep(0.7, 1.0, r));
	ALPHA = 1.0;
}"
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	for i in count:
		var at := part.position + part.size * Vector2(dice.randf(), 1.0 - pow(dice.randf(), 1.5))
		var dim := lerpf(0.004, 0.016, pow(dice.randf(), 3.0))
		sheet(Rect2(at.x, at.y, dim * 9.0 / 16.0, dim), away, paint(s, {"tint": tint, "strength": dice.randf_range(0.25, 1.1)}), 3)


## A sheet that covers this part of the picture (0 to 1, from the upper left), so far away.
func sheet(part: Rect2, away: float, material: Material, order := 0) -> MeshInstance3D:
	var high := 2.0 * away * tan(deg_to_rad(FIELD * 0.5))
	var wide := high * 16.0 / 9.0
	var quad := QuadMesh.new()
	quad.size = Vector2(part.size.x * wide, part.size.y * high)
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = material
	material.render_priority = order
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.add_child(node)
	node.transform = cam.transform * Transform3D(Basis(), Vector3((part.get_center().x - 0.5) * wide, (0.5 - part.get_center().y) * high, -away))
	return node


func _city() -> void:
	var art: Texture2D = load("res://assets/gui/selection/skyline.webp")
	var mask := own("haeuser.png")
	var part := Rect2(-0.02, -0.235 + city, 1.04, 1.04)
	var at := Vector2((foe_at.x - part.position.x) / part.size.x, (0.40 - part.position.y) / part.size.y)
	sheet(part, 190.0, paint(shader("himmel"), {"art": art, "mask": mask, "red_at": at, "red": red}), -20)
	sheet(part, 150.0, paint(shader("himmel"), {"art": art, "mask": mask, "red_at": at, "red": red, "houses": 1.0}), -10)
	# Below the drawn houses: dark roofs.
	var floor_paint := StandardMaterial3D.new()
	floor_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	floor_paint.albedo_color = Color("#02070f")
	sheet(Rect2(-0.05, roofs + city + low, 1.1, 0.66), 149.0, floor_paint, -9)


func _opponent() -> void:
	if foe.is_empty() or red <= 0.0:
		return
	var art := TableStyle.portrait(foe)
	var outline := HoloStand.mask_path(foe)
	var cut := ResourceLoader.exists(outline)
	var wide := foe_high * art.get_width() / art.get_height() * 9.0 / 16.0
	var values := {"art": HoloStand._with_mipmaps(art), "cut": 1.0 if cut else 0.0}
	if cut:
		values["mask"] = HoloStand._with_mipmaps(load(outline))
	values["eyes"] = foe_eyes
	values["strength"] = foe_light
	values["side_fade"] = 0.03 if not foe_gems.is_empty() else 0.10
	if not foe_gems.is_empty():
		values["gems"] = foe_gems.map(func(g: Array) -> Vector4: return Vector4(g[0], g[1], g[2], 0.0))
		values["gem_tints"] = foe_gems.map(func(g: Array) -> Vector3: return Vector3(g[3].r, g[3].g, g[3].b))
	sheet(Rect2(foe_at.x - wide * 0.5, foe_at.y, wide, foe_high), 170.0, paint(shader("riese"), values), -15)
	sheet(Rect2(foe_at.x - 0.38, 0.40 + city, 0.76, 0.34 + low), 160.0, paint(shader("nebel"), {"thick": 0.80, "seed": 3.0, "top": 0.72}), -12)
	sheet(Rect2(foe_at.x - 0.42, 0.47 + city, 0.84, 0.28 + low), 140.0, paint(shader("nebel"), {"thick": 0.85, "seed": 8.0, "top": 0.66, "size_in": Vector2(7.0, 2.0)}), -8)
	# It creeps over the rim of the table.
	sheet(Rect2(foe_at.x - 0.26, 0.565 + city, 0.60, 0.20), 40.0, paint(shader("nebel"), {"thick": 0.72, "seed": 14.0, "top": 0.70, "foot": 0.45, "size_in": Vector2(6.0, 1.3), "tint": Vector3(0.16, 0.003, 0.010), "glow": Vector3(0.75, 0.02, 0.035)}), 2)


func _hero(id: String, at: float, high: float, foot: float, light: Color, past := 0.20, open := false, bright := 1.0, marked := false) -> void:
	var portrait := TableStyle.portrait(id) if not id.is_empty() else null
	var outline := HoloStand.mask_path(id)
	# Where on the table the foot stands: the ray of the camera through that point of the picture.
	var way := cam.basis * Vector3((at - 0.5) * 2.0 * tan(deg_to_rad(FIELD * 0.5)) * 16.0 / 9.0, (0.5 - foot) * 2.0 * tan(deg_to_rad(FIELD * 0.5)), -1.0)
	var spot := cam.position + way * (-cam.position.y / way.y)
	var away := (spot - cam.position).dot(-cam.basis.z)
	var unit := 2.0 * away * tan(deg_to_rad(FIELD * 0.5))
	var tall := high * unit
	var zoom := tall * 0.7045 / 1.75
	var base := HoloStand.empty(light, GlassKit.paint(preload("res://scripts/view/online/lobby_bay.gdshader"), {}))
	base.position = spot
	base.scale = Vector3.ONE * zoom
	view.add_child(base)
	base._turn.hide()
	for m in base._materials:
		m.set_shader_parameter("power", 1.6 * bright)
	var floor_of := Node3D.new()
	view.add_child(floor_of)
	BoardMesh.contact(floor_of, Vector2.ONE * 1.75 * zoom, spot + Vector3(0, 0.004, 0.02), 0.87 * zoom, 0.30 * zoom, 0.90)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 3.1 * zoom
	var ring := MeshInstance3D.new()
	ring.mesh = plane
	ring.position = spot + Vector3(0, 0.02, 0)
	ring.material_override = GlassKit.paint(preload("res://scripts/view/online/lobby_ring.gdshader"), {"tint": Color("#ffb21e") if marked else light, "strength": 2.0 if marked else 1.3 * bright})
	view.add_child(ring)
	var wide := high * 0.7045 * 9.0 / 16.0
	var lift := -0.005 * high
	sheet(Rect2(at - wide * 0.62, foot - high * 0.62 - lift * 0.4, wide * 1.24, high * 0.62), away + 0.3, paint(shader("kegel"), {"lamp": light, "strength": 0.9}), 4)
	if id.is_empty():
		var tall_plus := high * 0.44
		sheet(Rect2(at - tall_plus * 9.0 / 32.0, foot - high * 0.62, tall_plus * 9.0 / 16.0, tall_plus), away, paint(shader("plus"), {"lamp": light}), 6)
		return
	var values := {"art": HoloStand._with_mipmaps(portrait), "mask": HoloStand._with_mipmaps(load(outline)), "lamp": light}
	if open:
		sheet(Rect2(at - wide * 0.5, foot - high - lift, wide, high), away, paint(shader("geist"), values), 6)
		return
	if red <= 0.0:
		values["foe"] = Color("#2f9bff")
	values["past"] = past
	values["bright"] = bright
	values["side_from"] = 0.13 * past / 0.20
	sheet(Rect2(at - wide * (0.5 + past), foot - high - lift, wide * (1.0 + 2.0 * past), high), away, paint(shader("held"), values), 6)
	sheet(Rect2(at - wide * 0.56, foot - high * 0.30 - lift * 0.5, wide * 1.12, high * 0.30), away - 0.3, paint(shader("kegel"), {"lamp": light, "strength": 0.55}), 8)
