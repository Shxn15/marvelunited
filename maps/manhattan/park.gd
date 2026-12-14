@tool
extends Node3D
## The park's local origin is the centre of its two ring roads. The board
## offsets this scene one unit south to include the threat cards.

const Props = preload("props.gd")
const District = preload("district.gd")
const Traffic = preload("traffic.gd")
const GRASS_Y := -0.28
const GREENS := ["#396840","#528538","#366950","#547d3b","#638c3d","#30705a"]

@export var city_seed := 718
@export_range(0.5,1.4) var tower_scale := 1.0
@export_range(50,550) var tree_count := 209

var rng := RandomNumberGenerator.new()
var paths: Array[PackedVector2Array] = []
var tiles: Array[Rect2] = []
var arrows := PackedVector2Array()


func _ready() -> void:
	var scenery := Props.new()
	rng.seed = city_seed
	_ground("Hudson",560.0,-0.83,true)
	_ground("CentralPark",28.36,GRASS_Y,false)
	scenery.box(Vector3(0,-0.35,0),Vector3(28.8,0.12,28.8),Color("#be9980"),Props.FLAT)
	_walks()
	_board_footprint()
	_gardens(scenery)
	_footbridge(scenery)
	var city := Node3D.new()
	city.name = "Midtown"
	add_child(city)
	District.new().build(city,scenery,city_seed,tower_scale)
	var traffic := Traffic.new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.build(scenery,rng)
	scenery.build(self)


func _ground(label: String, width: float, y: float, river: bool) -> void:
	var surface := MeshInstance3D.new()
	surface.name = label
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*width
	var paint := ShaderMaterial.new()
	paint.shader = preload("landscape.gdshader")
	paint.set_shader_parameter("river",river)
	plane.material = paint
	surface.mesh = plane
	surface.position.y = y
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)


func _walks() -> void:
	var path := SurfaceTool.new()
	path.begin(Mesh.PRIMITIVE_TRIANGLES)
	var perimeter: Array[Vector2] = []
	var plaza: Array[Vector2] = []
	for i in 4:
		var a := i*PI*0.5
		for point in [Vector2(-11.4,11.4),Vector2(-8.7,12.66),Vector2(-4.3,12.95),
				Vector2(0,12.77),Vector2(4.6,13.04),Vector2(8.7,12.66)]:
			perimeter.append(point.rotated(-a))
		for gate in [-8.7,0.0,8.7]:
			_ribbon(path,[Vector2(gate,12.61),Vector2(gate,14.24)],a,0.45)
		_ribbon(path,[Vector2(-8.7,12.66),Vector2(-9.2,10.1),Vector2(-7.3,6.32),
			Vector2(-5.4,5.9),Vector2(-4.24,2.4)],a,0.24)
	for i in 24:
		plaza.append(Vector2(4.9,4.8)*Vector2.from_angle(i*TAU/24))
	_ribbon(path,perimeter,0.0,0.33,true)
	_ribbon(path,plaza,0.0,0.24,true)
	for side in [-1,1]:
		_ribbon(path,[Vector2(1.25*side,-10.65),Vector2(2.6*side,-10.76),
			Vector2(4.44*side,-13.02)],0.0,0.34)
	var mesh := path.commit()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,material)
	var walks := MeshInstance3D.new()
	walks.name = "Footpaths"
	walks.mesh = mesh
	walks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(walks)


func _ribbon(mesh: SurfaceTool, points: Array, angle: float, width: float, closed := false) -> void:
	var curve := Curve2D.new()
	curve.bake_interval = 0.12
	var count := points.size()
	for i in range(count+1 if closed else count):
		var next := (i+1)%count if closed else mini(i+1,count-1)
		var prev := (i-1+count)%count if closed else maxi(i-1,0)
		var tangent: Vector2 = (points[next]-points[prev])/6.0
		curve.add_point(points[i%count].rotated(angle),-tangent.rotated(angle),tangent.rotated(angle))
	var samples := curve.get_baked_points()
	paths.append(samples)
	var previous: Array[Vector3] = []
	for i in samples.size():
		var tangent := samples[mini(i+1,samples.size()-1)]-samples[maxi(i-1,0)]
		if closed and (i == 0 or i == samples.size()-1):
			tangent = samples[1]-samples[-2]
		var normal := tangent.normalized().orthogonal()
		var strip: Array[Vector3] = []
		for edge in [-0.66,-0.46,0.46,0.66]:
			var v: Vector2 = samples[i]+normal*edge*width
			strip.append(Vector3(v.x,GRASS_Y+0.004+(0.005 if absf(edge)<0.5 else 0.0),v.y))
		if i > 0:
			for band in 2:
				var opposite := 3-band
				mesh.set_color(Color("#c5a376") if band == 1 else Color("#8d8056"))
				for pt in [previous[band],strip[band],strip[opposite],previous[band],strip[opposite],previous[opposite]]:
					mesh.add_vertex(pt)
		previous = strip


func _near_walk(p: Vector2, gap: float) -> bool:
	for samples in paths:
		for i in range(0,samples.size(),2):
			if samples[i].distance_squared_to(p)<gap*gap:
				return true
	return false


func _board_footprint() -> void:
	var origin := Vector2(position.x,position.z)
	var size := Vector2(LocationView.SIZE.x,LocationView.SIZE.z)
	for i in 6:
		var center := BoardView.ring_point(TAU*(i+0.5)/6.0,true)-origin
		tiles.append(Rect2(center-size*0.5,size))
		var threat := center+Vector2(0,LocationView.THREAT_Z)
		tiles.append(Rect2(threat-LocationView.THREAT_SIZE*0.5,LocationView.THREAT_SIZE))
		arrows.append(BoardView.ring_point(TAU*i/6.0,true)-origin)


func _clearance(p: Vector2) -> float:
	# Leave the dashboard, pond, location tiles and arrows unobstructed.
	var d := maxf(absf(p.x)-4.5,absf(p.y)-4.17)
	d = minf(d,maxf(absf(p.x)-1.44,absf(p.y+8.6)-3.36))
	for tile in tiles:
		var diff := (p-tile.get_center()).abs()-tile.size*0.5
		d = minf(d,maxf(diff.x,diff.y))
	for arrow in arrows:
		d = minf(d,p.distance_to(arrow)-0.55)
	return d


func _gardens(props: Props) -> void:
	var planted: Array[Vector2] = []
	for attempt in tree_count*9:
		if planted.size() >= tree_count:
			break
		var p := Vector2(rng.randf_range(-13.85,13.85),rng.randf_range(-13.85,13.85))
		var d := _clearance(p)
		if d < 0.39 or _near_walk(p,0.48):
			continue
		var occupied := false
		for other in planted:
			if p.distance_squared_to(other)<0.57:
				occupied = true
				break
		if occupied:
			continue
		planted.append(p)
		var h := minf(1.30,0.22+0.55*d)*rng.randf_range(0.58,1.0)
		var pos := Vector3(p.x,GRASS_Y,p.y)
		var tint := Color(GREENS[rng.randi()%GREENS.size()])
		props.tree(pos,h,tint,rng)
		for j in rng.randi_range(1,3):
			var offset := Vector2.from_angle(rng.randf_range(0,TAU))*minf(0.37,d*0.45)
			var bush := pos+Vector3(offset.x,0.09,offset.y)
			props.add("Foliage",bush,Vector3(0.36,0.29,0.34),tint,Props.LEAF)
			if j == 1:
				props.add("Foliage",bush+Vector3.UP*0.14,Vector3(0.12,0.06,0.09),Color("#efa25c"),Props.FLAT)
	for i in 4:
		for x in [-10.4,-5.7,-2.1,2.1,5.7,10.4]:
			var p := Vector2(x,13.5).rotated(i*PI*0.5)
			props.lamp(Vector3(p.x,GRASS_Y,p.y))


func _footbridge(props: Props) -> void:
	# Follow the same irregular shoreline as the water material.
	for i in 54:
		var a := i*TAU/54.0
		var z := sin(a)*3.19
		var x := cos(a)*(1.20+0.12*sin(z*2.9))-0.21*sin(z*1.65)-0.09*cos(z*3.08)
		if absf(z+2.05)<0.4 or absf(x)>1.34:
			continue
		var p := Vector3(x,GRASS_Y,z-8.6)
		var stone := rng.randf_range(0.08,0.22)
		props.add("Foliage",p,Vector3(1.3,0.88,1.0)*stone,Color("#ab9382"))
		if i%6 < 3:
			props.add("Foliage",p+Vector3(x*0.075,0.066,z*0.041),
				Vector3(0.29,0.36,0.29),Color("#678542"),Props.LEAF)
	# A small arched timber footbridge crosses the narrow end of the lake.
	for i in range(-9,10):
		var x := i*0.143
		var y := GRASS_Y + 0.046 + 0.175*(1.0-pow(x/1.29,2.0))
		var p := Vector3(x,y,-10.65)
		props.box(p,Vector3(0.14,0.062,0.48),Color("#c28559"))
		for side in [-1,1]:
			var at: Vector3 = p+Vector3.BACK*0.22*side
			props.box(at+Vector3.UP*0.17,Vector3(0.15,0.042,0.035),Color("#814b48"))
			if i%3 == 0:
				props.box(at,Vector3(0.043,0.4,0.043),Color("#653744"))
