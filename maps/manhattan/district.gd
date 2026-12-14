@tool
extends RefCounted

const Props = preload("props.gd")
const KIT = preload("midtown.glb")
const LOW := ["Chrome", "Emerald", "Copper", "Plaza", "Arch", "Broadway", "SoHo", "Court", "CastIron"]
const MEDIUM := ["Atelier", "Brick", "ParkAve", "Rotunda", "Deco", "Crown", "Brooklyn", "River",
	"Lobby", "Arcade", "Madison", "Terrace", "Glass", "Flatiron"]
const HIGH := ["West", "Gold", "Mansard", "Ice", "North", "Prism"]
# The two avenues framing the park are wider than side streets.
const STREETS := [-35.0,-26.5,-20.4,-15.4,-8.7,0.0,8.7,15.4,20.4,26.5,35.0]
const ROAD_Y := -0.36
const WALK_Y := -0.295
const BOARD_HALF_EXTENT := 12.65

var rng := RandomNumberGenerator.new()
var models := {}
var instances := {}
var props: Props
var tower_scale: float


func build(parent: Node3D, scenery: Props, seed_value: int, scale: float) -> void:
	props = scenery
	rng.seed = seed_value
	tower_scale = scale
	var kit := KIT.instantiate()
	for part in kit.get_children():
		models[part.name] = part.mesh
	kit.free()
	props.box(Vector3(0,ROAD_Y-0.42,0), Vector3(72,0.84,72), Color("#484563"), Props.FLAT)
	for x in STREETS.size()-1:
		for z in STREETS.size()-1:
			var start := Vector2(STREETS[x],STREETS[z])
			var end := Vector2(STREETS[x+1],STREETS[z+1])
			if start.x >= -15.4 and end.x <= 15.4 and start.y >= -15.4 and end.y <= 15.4:
				continue
			var lot := Rect2(start+_margin(start), end-start-_margin(start)-_margin(end))
			_block(lot)
	_roads_and_harbor()
	_place_models(parent)


func _margin(corner: Vector2) -> Vector2:
	return Vector2(1.0 if is_equal_approx(absf(corner.x),15.4) else 0.55,
		1.0 if is_equal_approx(absf(corner.y),15.4) else 0.55)


func _block(lot: Rect2) -> void:
	var c := lot.get_center()
	props.box(Vector3(c.x,WALK_Y-0.04,c.y), Vector3(lot.size.x,0.08,lot.size.y),
		Color("#918093"),Props.FLAT)
	var inner := lot.grow(-0.18)
	# Reserve entire lots for the two stepped skyscrapers and a glass spire.
	var landmark := ""
	if lot.has_point(Vector2(30,-12)):
		landmark = "EmpireState"
	elif lot.has_point(Vector2(-12,-30)):
		landmark = "Chrysler"
	elif lot.has_point(Vector2(-30,4)):
		landmark = "Prism"
	if not landmark.is_empty():
		_building(landmark,c,Vector2.ONE*2.88,1.0)
		for side in [-1,1]:
			for i in 6:
				_street_tree(Vector2(c.x+side*(inner.size.x*0.5-0.36), c.y+(i-2.5)*0.71))
		return

	var distance := maxf(absf(c.x),absf(c.y))
	var span := 2.0 if distance < 20.0 else rng.randf_range(2.35,3.8)
	var cols := maxi(1,roundi(inner.size.x/span))
	var rows := maxi(1,roundi(inner.size.y/span))
	var cell := inner.size / Vector2(cols,rows)
	for x in cols:
		for z in rows:
			var center := inner.position + (Vector2(x,z)+Vector2(0.5,0.5))*cell
			if rng.randf() < 0.075:
				_square(center,cell)
				continue
			var group := LOW
			if distance > 25.0 and rng.randf() < 0.43:
				group = HIGH
			elif distance > 20.0 or rng.randf() < 0.21:
				group = MEDIUM
			var model: String = group[rng.randi_range(0,group.size()-1)]
			var footprint := cell * Vector2(rng.randf_range(0.69,0.97),rng.randf_range(0.7,0.96))
			var shift := Vector2(rng.randf_range(-0.4,0.4),rng.randf_range(-0.4,0.4))
			_building(model,center+shift*(cell-footprint),footprint,rng.randf_range(0.72,1.08))


func _building(model: String, center: Vector2, width: Vector2, factor: float) -> void:
	var mesh: Mesh = models[model]
	var source := mesh.get_aabb().size
	var turn := rng.randi_range(0,3)
	var sides := width if turn%2 == 0 else Vector2(width.y,width.x)
	var height := source.y * minf(width.x,width.y) * factor * tower_scale
	# A fixed height envelope clears the 28 degree sight line from every
	# edge of the board. The camera never deforms a building.
	var clearance := center.abs()-width*0.5-Vector2.ONE*BOARD_HALF_EXTENT
	var gap := Vector2(maxf(clearance.x,0.0),maxf(clearance.y,0.0)).length()
	height = minf(height, 0.47*gap+0.20)
	var size := Vector3(sides.x, height, sides.y) / source
	var basis := Basis(Vector3.UP, turn*PI*0.5)*Basis.from_scale(size)
	var pos := Vector3(center.x,WALK_Y,center.y)
	var warmth := rng.randf_range(-0.12,0.12)
	var hue := Color(1.0+warmth,0.98+warmth*0.4,1.02-warmth*0.7)
	if not instances.has(model):
		instances[model] = []
	instances[model].append([Transform3D(basis,pos),hue])
	props.shadow(pos+Vector3(width.x*0.15,0.008,width.y*0.11),width.x*1.72,width.y*1.58,0.59)


func _place_models(parent: Node3D) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("ink.gdshader")
	paint.set_shader_parameter("facades",preload("facades.webp"))
	for model in instances:
		var entries: Array = instances[model]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = models[model]
		batch.instance_count = entries.size()
		for i in entries.size():
			batch.set_instance_transform(i,entries[i][0])
			batch.set_instance_custom_data(i,entries[i][1])
		var group := MultiMeshInstance3D.new()
		group.name = model
		group.multimesh = batch
		group.material_override = paint
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(group)


func _street_tree(p: Vector2) -> void:
	props.tree(Vector3(p.x,WALK_Y,p.y),rng.randf_range(0.58,0.93),Color("#477446"),rng)


func _square(center: Vector2, size: Vector2) -> void:
	props.box(Vector3(center.x,WALK_Y,center.y),Vector3(size.x*0.83,0.012,size.y*0.78),
		Color("#486058"),Props.FLAT)
	for side in [-1,1]:
		_street_tree(center+Vector2(0.22,0.16)*size*side)
	var fountain := Vector3(center.x,WALK_Y,center.y)
	props.add("Poles",fountain+Vector3.UP*0.057,Vector3(0.62,0.11,0.62),Color("#c79d85"))
	props.add("Poles",fountain+Vector3.UP*0.113,Vector3(0.51,0.02,0.51),Color("#58b8c5"),Props.FLAT)
	props.add("Poles",fountain+Vector3.UP*0.19,Vector3(0.12,0.24,0.12),Color("#f8c58b"))
	props.lamp(Vector3(center.x,WALK_Y,center.y-size.y*0.38))


func _roads_and_harbor() -> void:
	for i in 4:
		var along := Vector3.RIGHT.rotated(Vector3.UP,i*PI/2)
		var out := Vector3.BACK.rotated(Vector3.UP,i*PI/2)
		var a := i*PI/2
		for street in STREETS:
			for j in 17:
				var distance := 16.8+j*1.1
				if absf(distance-20.4)<0.74 or absf(distance-26.5)<0.74:
					continue
				var p: Vector3 = along*street+out*distance
				p.y = ROAD_Y+0.006
				props.box(p,Vector3(0.031,0.006,0.48),Color("#ba9992"),Props.FLAT,a)
		props.box(out*35.68+Vector3.DOWN*0.34,Vector3(72,0.12,0.63),Color("#d59989"),Props.FLAT,a)
		for j in range(-5,6):
			var pier := out*37.32+along*(j*6.28+0.74)
			props.box(pier+Vector3.DOWN*0.66,Vector3(1.23,0.34,3.3),Color("#795577"),Props.SHADED,a)
			for side in [-1,1]:
				props.box(pier+along*side*0.52+out*1.41+Vector3.DOWN*0.64,
					Vector3(0.12,0.63,0.12),Color("#513954"))
		# A second shoreline beyond the river closes the view at low angles.
		props.box(out*65+Vector3.DOWN*0.58,Vector3(105,0.57,24),Color("#735775"),Props.FLAT,a)
		for j in range(-14,15):
			var p := out*rng.randf_range(55.2,58.4)+along*(j*3.55)
			var model: String = ["Ice","North","Brooklyn","Glass","Atelier"][rng.randi()%5]
			_building(model,Vector2(p.x,p.z),Vector2.ONE*rng.randf_range(2.1,3.5),rng.randf_range(0.78,1.37))
