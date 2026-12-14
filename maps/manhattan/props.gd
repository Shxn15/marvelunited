@tool
extends RefCounted
## Assemble static scenery once, with a draw call per primitive and layer.

enum { SHADED, FLAT, LEAF, VEHICLE }

var paint := ShaderMaterial.new()
var shapes := {}
var batches := {}


func _init() -> void:
	paint.shader = preload("paint.gdshader")
	var ball := SphereMesh.new()
	ball.height = 1.0
	ball.radial_segments = 9
	ball.rings = 5
	var pole := CylinderMesh.new()
	pole.height = 1.0
	pole.radial_segments = 8
	var shadow := PlaneMesh.new()
	shadow.size = Vector2.ONE
	var glow := QuadMesh.new()
	glow.size = Vector2.ONE * 1.02
	shapes = {"Blocks": BoxMesh.new(), "Foliage": ball, "Poles": pole, "Shadows": shadow, "Glow": glow}
	for shape in shapes.values():
		shape.material = paint
	var shade := ShaderMaterial.new()
	shade.shader = preload("ground_shadow.gdshader")
	shadow.material = shade
	var warm := ShaderMaterial.new()
	warm.shader = preload("lamp.gdshader")
	glow.material = warm


func add(kind: String, p: Vector3, size: Vector3, color: Color, style := SHADED, angle := 0.0) -> void:
	if not batches.has(kind):
		batches[kind] = []
	var basis := Basis(Vector3.UP, angle) * Basis.from_scale(size)
	batches[kind].append([Transform3D(basis,p), color, Color(0,0,0,style)])


func box(p: Vector3, size: Vector3, color: Color, style := SHADED, angle := 0.0) -> void:
	add("Blocks", p, size, color, style, angle)


func shadow(p: Vector3, width: float, depth: float, opacity: float) -> void:
	add("Shadows", p, Vector3(width,1,depth), Color(opacity,0,0))


func lamp(p: Vector3) -> void:
	add("Poles", p + Vector3.UP*0.34, Vector3(0.046,0.68,0.046), Color("#302641"))
	add("Poles", p + Vector3.UP*0.08, Vector3(0.10,0.16,0.10), Color("#443553"))
	add("Poles", p + Vector3.UP*0.65, Vector3(0.15,0.055,0.15), Color("#654253"))
	add("Foliage", p + Vector3.UP*0.755, Vector3(0.16,0.21,0.16), Color("#ffed9a"), FLAT)
	add("Poles", p + Vector3.UP*0.85, Vector3(0.17,0.046,0.17), Color("#664352"))
	add("Glow", p + Vector3.UP*0.755, Vector3.ONE, Color.WHITE)


func tree(p: Vector3, height: float, tint: Color, rng: RandomNumberGenerator) -> void:
	shadow(p + Vector3(0.26,0.012,0.13)*height, height*1.72, height*1.04, 0.55)
	add("Poles", p+Vector3.UP*height*0.29, Vector3(0.105,0.58,0.105)*height, Color("#57404a"))
	var top := p+Vector3.UP*height*0.70
	add("Foliage",top, Vector3(0.82,0.72,0.82)*height,tint,LEAF)
	var start := rng.randf_range(0,TAU)
	for i in 5:
		var angle := start + TAU*i/5.0
		var offset := Vector3(cos(angle)*0.29,rng.randf_range(-0.15,0.08),sin(angle)*0.29)
		var scale := rng.randf_range(0.42,0.62)
		add("Foliage",top+offset*height,Vector3(scale,scale*0.91,scale)*height,tint,LEAF)
	add("Foliage",top+Vector3(-0.11,0.24,0.04)*height,Vector3(0.55,0.46,0.55)*height,tint.lightened(0.065),LEAF)


func build(parent: Node3D) -> void:
	for kind in batches:
		var entries: Array = batches[kind]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.use_custom_data = true
		batch.mesh = shapes[kind]
		batch.instance_count = entries.size()
		for i in entries.size():
			batch.set_instance_transform(i, entries[i][0])
			batch.set_instance_color(i, entries[i][1])
			batch.set_instance_custom_data(i, entries[i][2])
		var group := MultiMeshInstance3D.new()
		group.name = kind
		group.multimesh = batch
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(group)
	batches.clear()
