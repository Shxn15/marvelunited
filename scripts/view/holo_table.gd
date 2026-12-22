extends Node3D
## The standard playmat. Its surface stays at the original contact height.
## Geometry, projected light and labels all disappear together in park mode.

static var studio_profile := preload("res://design/studio.tres")

const RIM := 14.85
const DEPTH := 0.46
const BLOCK := Vector2(1.32, 0.66)
const BEARING := 0.39
const SEAL := Vector2(-18.55, 5.3)
const SECURE := Color("#89efff")
const DANGER := Color("#ff797b")

var surface: ShaderMaterial
var buildings: ShaderMaterial
var labels: Array[Label3D] = []
## The environment of the board while this table is shown; it carries the bloom.
var environment: Environment
var _shades := false
var _bounce: OmniLight3D
var _threats := -1
var _alarm := 0.0
var _target := 0.0


func build(radius: float) -> void:
	position.y = -0.26
	surface = ShaderMaterial.new()
	buildings = ShaderMaterial.new()
	surface.shader = preload("res://scripts/view/playmat.gdshader")
	buildings.shader = preload("res://scripts/view/holo_buildings.gdshader")
	for mat: ShaderMaterial in [surface, buildings]:
		mat.set_shader_parameter("block_size", BLOCK)
		mat.set_shader_parameter("bearing", BEARING)
	buildings.set_shader_parameter("floor_height", position.y - DEPTH)
	surface.set_shader_parameter("seal", SEAL)
	surface.set_shader_parameter("radius", radius)
	surface.set_shader_parameter("rim", RIM)
	var ground := PlaneMesh.new()
	ground.size = Vector2(144,144)
	_part(ground, -DEPTH)
	var disc := CylinderMesh.new()
	disc.top_radius = RIM
	disc.bottom_radius = RIM + 0.23
	disc.radial_segments = 192
	disc.height = DEPTH
	disc.cap_bottom = false
	_part(disc, -DEPTH * 0.5)
	_skyline()
	# Light from the projector grazes the figures. Printed faces are unshaded.
	_bounce = OmniLight3D.new()
	_bounce.position.y = 0.6
	_bounce.omni_range = radius * 1.8
	_bounce.omni_attenuation = 0.45
	_bounce.light_energy = 0.85
	add_child(_bounce)
	refresh_light()
	WipSettings.notifier.changed.connect(_on_switch)
	studio_profile.changed.connect(refresh_light)
	visibility_changed.connect(_show_shades)
	_set_alarm(_target)


## Cards and boards bring their soft shadow along; it belongs to this table only.
func _show_shades() -> void:
	if is_inside_tree():
		for shade: MeshInstance3D in get_tree().get_nodes_in_group(BoardMesh.SHADES):
			shade.visible = _shades and visible


func _on_switch(_key: String) -> void:
	refresh_light()


## Bloom, haze, gloss and shadows (WipSettings.TABLE_LIGHT). Switched off, every value is 0
## and the table is drawn as before.
func refresh_light() -> void:
	var on := WipSettings.enabled(WipSettings.TABLE_LIGHT)
	var bloom: float = studio_profile.tisch_leuchten if on else 0.0
	surface.set_shader_parameter("bloom", bloom)
	surface.set_shader_parameter("gloss", studio_profile.tisch_glanz if on else 0.0)
	for mat: ShaderMaterial in [surface, buildings]:
		mat.set_shader_parameter("depth", studio_profile.tisch_tiefe if on else 0.0)
	_shades = on
	_show_shades()
	if environment == null:
		return
	environment.glow_enabled = bloom > 0.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	# White paper is exactly 1.0: only the lines of the table are brighter and glow.
	environment.glow_hdr_threshold = 1.05
	environment.glow_hdr_scale = 1.5
	environment.glow_bloom = 0.0
	environment.glow_intensity = 0.55
	environment.glow_strength = 1.0


func _part(shape: Mesh, y: float) -> void:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = surface
	part.position.y = y
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)


## Decks, paired pylons and stays at the four crossings beyond the rim.
## The anchor is in street-grid coordinates, the span includes both quays.
func _bridge(parts: Array[Transform3D], axes: Basis, anchor: Vector2, span: float) -> void:
	var local := Transform3D(axes, axes * Vector3(anchor.x, -DEPTH, anchor.y))
	parts.append(local * Transform3D(Basis.from_scale(Vector3(span,0.12,0.29)), Vector3.UP*0.12))
	for end in [-1,1]:
		var x: float = span*0.24*end
		var beam := Basis.from_scale(Vector3(0.08,0.07,0.41))
		parts.append(local * Transform3D(beam, Vector3(x,0.74,0)))
		for z in [-0.16,0.16]:
			var pier := Basis.from_scale(Vector3(0.08,0.88,0.08))
			parts.append(local * Transform3D(pier, Vector3(x,0.44,z)))
			for foot in [0.0,span*0.48*end]:
				var stay := Vector3(foot-x,-0.56,0)
				var cable := Basis(Vector3.BACK, atan2(stay.y,stay.x))
				parts.append(local * Transform3D(cable.scaled_local(Vector3(stay.length(),0.035,0.035)),
					Vector3(x,0.77,z) + stay*0.5))


## One instanced mesh for the low relief outside the glass. Use a private seed
## so restarting a match or changing the number of locations never moves a block.
func _skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	var axes := Basis(Vector3.UP, BEARING)
	var blocks: Array[Transform3D] = []
	_bridge(blocks, axes, Vector2(-6.26,-14.52), 2.45)
	_bridge(blocks, axes, Vector2(-7.37,17.16), 3.60)
	_bridge(blocks, axes, Vector2(5.19,-16.50), 3.15)
	_bridge(blocks, axes, Vector2(6.13,15.18), 3.00)
	buildings.set_shader_parameter("bridge_parts", blocks.size())
	for x in range(-26,26):
		for z in range(-52,52):
			var p := (Vector2(x,z) + Vector2(0.5,0.5)) * BLOCK
			var r := p.length()
			if r < RIM + 1.2 or r > 34.0 or p.rotated(-BEARING).distance_to(SEAL) < 4.65:
				continue
			if rng.randf() < 0.33:
				continue
			var base := axes * Vector3(p.x,-DEPTH,p.y)
			var h := (0.08 + 1.75 * pow(rng.randf(), 5.0)) * smoothstep(16.0,20.0,r)
			var size := Vector3(rng.randf_range(0.5,1.12), h, rng.randf_range(0.32,0.52))
			blocks.append(Transform3D(axes.scaled_local(size), base + Vector3.UP*h*0.5))
			if h > 1.0:
				blocks.append(Transform3D(axes.scaled_local(size*Vector3(0.65,0.23,0.72)), base + Vector3.UP*h*1.115))
			if h > 1.58:
				var mast := axes.scaled_local(Vector3(0.065,0.55,0.065))
				blocks.append(Transform3D(mast, base + Vector3.UP * (h*1.23+0.27)))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = BoxMesh.new()
	batch.instance_count = blocks.size()
	for i in blocks.size():
		batch.set_instance_transform(i, blocks[i])
	var skyline := MultiMeshInstance3D.new()
	skyline.multimesh = batch
	skyline.material_override = buildings
	skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skyline)


func layout(count: int, first: float, radius: float, stretch: float) -> void:
	_threats = -1
	surface.set_shader_parameter("sectors", count)
	surface.set_shader_parameter("first_angle", first)
	surface.set_shader_parameter("stretch", stretch)
	while labels.size() > count:
		var old: Label3D = labels.pop_back()
		old.hide()
		old.queue_free()
	for i in count:
		var a := first + TAU*i/count
		var p := Vector3(sin(a)*radius*stretch, 0.045, -cos(a)*radius)
		if absf(p.x) < 0.1:
			p.z += 5.35 if p.z > 0 else -4.25
		else:
			p.x += signf(p.x) * (4.72 if absf(p.z) < 0.1 else 4.93)
			p.z -= 0.92 if absf(p.z) < 0.1 else 0.56
		if i >= labels.size():
			var label := BoardMesh.label(self, "SEKTOR 00\nGESICHERT", p, 0.49, 2.28, SECURE)
			label.outline_modulate = Color("#031020")
			label.outline_size = 15
			labels.append(label)
		labels[i].position = p


## Playback may keep a beaten threat on the table until its cue lands.
## Follow the actual green checks, including during skipped and rewound actions.
func _sectors(tiles: Array) -> void:
	var mask := 0
	for tile: LocationView in tiles:
		labels[tile.index].visible = tile.visible
		if not tile._check.visible:
			mask |= 1 << tile.index
	if mask == _threats:
		return
	_threats = mask
	surface.set_shader_parameter("threats", mask)
	for i in labels.size():
		var secured := (mask & (1 << i)) == 0
		labels[i].text = "SEKTOR %02d\n%s" % [i+1, "GESICHERT" if secured else "BEDROHT"]
		labels[i].modulate = SECURE if secured else DANGER


func turn(hostile: bool, animate: bool) -> void:
	_target = 1.0 if hostile else 0.0
	if surface and (not animate or not visible):
		_set_alarm(_target)


func advance(delta: float, tiles: Array) -> void:
	_show_shades()
	_sectors(tiles)
	if _alarm != _target:
		_set_alarm(move_toward(_alarm, _target, delta / 0.42))


func _set_alarm(value: float) -> void:
	_alarm = value
	_bounce.light_color = Color("#58dbff").lerp(Color("#ff5368"), value)
	for mat: ShaderMaterial in [surface, buildings]:
		mat.set_shader_parameter("alarm", smoothstep(0.0,1.0,value))
