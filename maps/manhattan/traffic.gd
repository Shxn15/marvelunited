@tool
extends Node3D
## Two concentric rounded loops. Equal speed within a lane keeps the gaps
## constant, including through the turns and over the loop boundary.

const Props = preload("props.gd")
const HALF_STRAIGHT := 14.15
const ROAD_Y := -0.352
const LANES := [15.02,15.78]
const SPEEDS := [-1.34,1.66]
const PALETTE := ["#e8ebfb","#bf4449","#67a9c2","#403f67","#ef8f62","#97aaa4"]
const VEHICLES := ["Cab","Sedan","Van"]

class Car:
	var lane: int
	var start: float
	var color: Color
	var batch: MultiMesh
	var slot: int

var cars: Array[Car] = []
var running := [0.0,0.0]
var movement_enabled := true


func set_movement_enabled(enabled: bool) -> void:
	movement_enabled = enabled
	set_process(enabled)


func build(props: Props, rng: RandomNumberGenerator) -> void:
	_markings(props)
	var types := [[],[],[]]
	for lane in 2:
		var count := 19 if lane == 0 else 23
		var spacing := _quarter(lane)*4.0/count
		for i in count:
			var kind := 0 if i%3 == 0 else (2 if i%7 == 0 else 1)
			var car := Car.new()
			car.lane = lane
			car.color = Color("#ffc335") if kind == 0 else Color(PALETTE[rng.randi()%PALETTE.size()])
			car.start = spacing*(i+rng.randf_range(-0.31,0.31)+lane*0.42)
			types[kind].append(car)
	for kind in VEHICLES.size():
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = _model(kind)
		batch.instance_count = types[kind].size()
		for i in batch.instance_count:
			var car: Car = types[kind][i]
			car.batch = batch
			car.slot = i
			car.color.a = Props.VEHICLE
			batch.set_instance_custom_data(i, car.color)
			cars.append(car)
		var group := MultiMeshInstance3D.new()
		group.name = VEHICLES[kind]
		group.multimesh = batch
		group.material_override = props.paint
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
	_move_cars()


func _quarter(lane: int) -> float:
	return 2.0*HALF_STRAIGHT + (LANES[lane]-HALF_STRAIGHT)*PI*0.5


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not movement_enabled:
		return
	for lane in 2:
		running[lane] = fposmod(running[lane]+SPEEDS[lane]*delta, 4.0*_quarter(lane))
	_move_cars()


func _move_cars() -> void:
	for car in cars:
		var pose := lane_pose(car.lane,car.start+running[car.lane])
		car.batch.set_instance_transform(car.slot,pose)


func lane_pose(lane: int, distance: float) -> Transform3D:
	var quarter := _quarter(lane)
	var position_on_loop := fposmod(distance, 4.0*quarter)
	var side := floorf(position_on_loop/quarter)
	var travel := position_on_loop-side*quarter
	var radius: float = LANES[lane]-HALF_STRAIGHT
	var turn := maxf(0.0,travel-2.0*HALF_STRAIGHT)/radius
	var x := minf(HALF_STRAIGHT,travel-HALF_STRAIGHT)+sin(turn)*radius
	var z := HALF_STRAIGHT+cos(turn)*radius
	var pos := Vector3(x,ROAD_Y,z).rotated(Vector3.UP,side*PI/2)
	var angle := side*PI/2 + turn + (PI if lane == 0 else 0.0)
	return Transform3D(Basis(Vector3.UP,angle),pos)


func _markings(props: Props) -> void:
	for i in 4:
		var a := i*PI*0.5
		var along := Vector3.RIGHT.rotated(Vector3.UP,a)
		var out := Vector3.BACK.rotated(Vector3.UP,a)
		var mid := out*15.4+Vector3.UP*ROAD_Y
		for j in range(-19,20):
			var x := j*0.72
			if absf(x)<0.6 or absf(absf(x)-8.7)<0.69:
				continue
			props.box(mid+along*x,Vector3(0.39,0.005,0.044),Color("#f8c677"),Props.FLAT,a)
		for gate in [-8.7,0.0,8.7]:
			for stripe in range(-4,5):
				props.box(mid+along*gate+out*stripe*0.185,Vector3(0.58,0.006,0.092),
					Color("#e3cabb"),Props.FLAT,a)
			for side in [-1,1]:
				props.lamp(out*14.23+along*(gate+side*0.66)+Vector3.DOWN*0.28)


# Local +X is the hood. White panels receive the individual car's body color.
func _model(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var van := kind == 2
	var length := 0.77 if van else 0.65
	var glass := Color("#2a3656")
	var tire := Color("#1c192a")
	_box(st,Vector3(0,0.005,0),Vector3(length,0.006,0.31),Color("#322c48"))
	_box(st,Vector3(0,0.089,0),Vector3(length,0.084,0.292),Color.WHITE)
	_box(st,Vector3(0,0.144,0),Vector3(length-0.046,0.045,0.284),Color.WHITE)
	var roof := 0.312 if van else 0.248
	var rear := -0.34 if van else -0.21
	var offset := 0.015 if van else 0.054
	var front := 0.125 if van else 0.093
	# Sloping windscreen and rear glass, separate painted roof and B pillars.
	var lower := [Vector3(rear,0.16,-0.133),Vector3(rear,0.16,0.133),
		Vector3(0.189,0.16,0.133),Vector3(0.189,0.16,-0.133)]
	var upper := [Vector3(rear+offset,roof,-0.115),Vector3(rear+offset,roof,0.115),
		Vector3(front,roof,0.115),Vector3(front,roof,-0.115)]
	for i in 4:
		var j := (i+1)%4
		_quad(st,lower[i],lower[j],upper[j],upper[i],glass)
	_box(st,Vector3((front+rear+offset)*0.5,roof,0),Vector3(front-rear-offset,0.023,0.24),Color.WHITE)
	for side in [-1,1]:
		_box(st,Vector3(-0.04,roof*0.5+0.08,side*0.126),Vector3(0.023,roof-0.16,0.018),Color.WHITE)
		for end in [-1,1]:
			var axle := Vector3(length*0.31*end,0.062,0.143*side)
			_wheel(st,axle,0.064,0.04,tire)
			_wheel(st,axle+Vector3.BACK*0.019*side,0.031,0.012,Color("#a4a4b9"))
			var light := Color("#fff4b6") if end == 1 else Color("#ff3534")
			_box(st,Vector3(length*0.50*end,0.108,0.096*side),Vector3(0.015,0.044,0.065),light)
	if kind == 0:
		_box(st,Vector3(-0.037,roof+0.03,0),Vector3(0.066,0.04,0.147),Color("#fff5d5"))
	return st.commit()


func _quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	st.set_normal((b-a).cross(c-a).normalized())
	st.set_color(color)
	for point in [a,c,b,a,d,c]:
		st.add_vertex(point)


func _box(st: SurfaceTool,p: Vector3,size: Vector3,color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	_append(st,box,Transform3D(Basis.IDENTITY,p),color)


func _wheel(st: SurfaceTool,p: Vector3,r: float,width: float,color: Color) -> void:
	var wheel := CylinderMesh.new()
	wheel.radial_segments = 10
	wheel.top_radius = r
	wheel.bottom_radius = r
	wheel.height = width
	_append(st,wheel,Transform3D(Basis(Vector3.RIGHT,PI/2),p),color)


func _append(st: SurfaceTool,mesh: PrimitiveMesh,pose: Transform3D,color: Color) -> void:
	var arrays := mesh.get_mesh_arrays()
	st.set_color(color)
	for index in arrays[Mesh.ARRAY_INDEX]:
		st.set_normal(pose.basis*arrays[Mesh.ARRAY_NORMAL][index])
		st.add_vertex(pose*arrays[Mesh.ARRAY_VERTEX][index])
