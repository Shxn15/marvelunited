@tool
extends Node3D

@export var city_seed := 718
@export_range(0.5, 1.4) var tower_scale := 1.0
@export_range(50, 900) var tree_count := 510

const WALLS := ["#b57978", "#967590", "#8e86a6", "#d99b83", "#757baa", "#c99086"]
const LEAVES := ["#386743", "#5d883e", "#326353", "#719745", "#446e38"]
var rng := RandomNumberGenerator.new()
var batches := {}
var material := ShaderMaterial.new()

func _ready() -> void:
	rng.seed = city_seed
	material.shader = preload("ink.gdshader")
	_park()
	_blocks()
	_avenues()
	for kind in batches:
		_draw_batch(kind)
	batches.clear()

func _part(kind: String, pos: Vector3, size: Vector3, color: String, style := Color(0,0,0,0), angle := 0.0) -> void:
	if not batches.has(kind):
		batches[kind] = []
	var basis := Basis(Vector3.UP, angle) * Basis.from_scale(size)
	batches[kind].append([Transform3D(basis,pos), Color(color),style])

func _draw_batch(kind: String) -> void:
	var mesh: PrimitiveMesh = BoxMesh.new()
	if kind == "Canopy":
		mesh = SphereMesh.new()
		mesh.radial_segments = 8
		mesh.rings = 4
		mesh.height = 1
	elif kind == "Tank" or kind == "Cap":
		mesh = CylinderMesh.new()
		mesh.height = 1
		mesh.radial_segments = 12
		if kind == "Cap":
			mesh.top_radius = 0
	mesh.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = batches[kind].size()
	for i in mm.instance_count:
		var part: Array = batches[kind][i]
		mm.set_instance_transform(i,part[0])
		mm.set_instance_color(i,part[1])
		mm.set_instance_custom_data(i,part[2])
	var group := MultiMeshInstance3D.new()
	group.name = kind
	group.multimesh = mm
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(group)

func _park() -> void:
	var flat := Color(0,0,-2,0)
	_part("River",Vector3(0,-1.62,0),Vector3(140,.1,140),"#324d79",flat)
	_part("Streets",Vector3(0,-.8,0),Vector3(56,1,86),"#494563",flat)
	_part("Lawn",Vector3(0,-.28,1),Vector3(27,.04,28),"#355840",flat)
	for i in 240:
		var p := Vector3(rng.randf_range(-12,12),-.258,rng.randf_range(-11,13))
		_part("Canopy",p,Vector3(2.8,.008,1.8),["#416544","#395c39","#386144"][i%3],flat)
	for side in [-1,1]:
		for i in 100:
			var z := i*.27-12.5
			var x: float = side*(9.6+1.65*sin(z*.55))
			_part("Paths",Vector3(x,-.25,z),Vector3(.32,.01,.46),"#958262",flat)
			_part("Lines",Vector3(side*14.23,-.286,z),Vector3(.035,.01,.14),"#f3bf80",flat)
			_part("Lines",Vector3(z-1,-.286,1+side*14.75),Vector3(.14,.01,.035),"#f3bf80",flat)
	for i in 13:
		var z := -10.8+i*.55
		_part("Canopy",Vector3(sin(z*1.1)*.52,-.248,z),Vector3(2.26,.012,1.54),"#387384",flat)
		_part("Ripples",Vector3(sin(z*1.1)*.52,-.238,z),Vector3(rng.randf_range(.15,.83),.004,.035),"#92b7b2",flat)
	for i in tree_count:
		var x := rng.randf_range(-13.1,13.1)
		var z := rng.randf_range(-12.6,14.6)
		var edge: bool = abs(x)>12.8 or abs(z-1)>13.15
		if abs(x)<1.9 and z < -3 or abs(Vector2(x,z).length()-9.4)<.62:
			continue
		var r := rng.randf_range(.33,.86)
		var p := Vector3(x,-.244,z)
		_part("Canopy",p+Vector3(.14,0,.09),Vector3(r*1.26,.008,r),"#233f39",flat)
		_part("Canopy",p,Vector3(r,r if edge else .36,r),LEAVES[rng.randi()%5],Color(0,0,-1,0))
		if edge and i%3==0:
			_part("Lamp",p+Vector3.UP*.23,Vector3(.04,.48,.04),"#342d46")
			_part("Canopy",p+Vector3.UP*.51,Vector3.ONE*.15,"#ffdf84",flat)

func _blocks() -> void:
	for i in range(-9,9):
		for j in range(-14,14):
			var x := (i+.5)*3.1
			var z := (j+.5)*3.1+1
			if abs(x)<15 and abs(z-1)<15:
				continue
			var p := Vector3(x,-.29,z)
			_part("Pavement",p,Vector3(2.68,.09,2.68),"#b89391")
			var h := rng.randf_range(1.4,4.7)
			if abs(x)>20 or abs(z-1)>21:
				h *= 1.9
			var landmark := i==6 and j==-3
			if landmark:
				h = 6.8
			h *= tower_scale
			var width := rng.randf_range(1.65,2.38)
			var wall: String = WALLS[rng.randi()%WALLS.size()]
			var roof := p
			for level in (4 if landmark else 1):
				_part("Facades",roof+Vector3.UP*h*.5,Vector3(width,h,width),wall,Color(round(width*2.6),round(h*2.6),1,rng.randf()))
				roof.y += h
				_part("Cornice",roof,Vector3(width+.09,.12,width+.09),"#f6b496")
				_part("Roof",roof+Vector3.UP*.067,Vector3(width-.16,.045,width-.16),"#745e79")
				width *= .76
				h = 1.25
			_part("Utilities",roof+Vector3(-.25,.25,-.22),Vector3(.58,.34,.52),"#ad8b99")
			if landmark:
				_part("Spire",roof+Vector3.UP,Vector3(.105,2,.105),"#ffca91")
			elif rng.randf()<.23:
				for side in [-1,1]:
					_part("Supports",roof+Vector3(.36+side*.22,.29,.34),Vector3(.06,.48,.08),"#382c45")
				_part("Tank",roof+Vector3(.36,.78,.34),Vector3(.69,.67,.69),"#a46152")
				_part("Cap",roof+Vector3(.36,1.26,.34),Vector3(.8,.32,.8),"#483453")

func _avenues() -> void:
	var flat := Color(0,0,-2,0)
	for axis in 2:
		var along := Vector3.RIGHT if axis == 0 else Vector3.BACK
		var across := Vector3.BACK if axis == 0 else Vector3.RIGHT
		for side in [-1,1]:
			var center: Vector3 = Vector3(0,-.282,1) + across*side*(14.75 if axis == 0 else 14.23)
			for i in range(-4,5):
				var crossing: Vector3 = center + along*i*3.1
				for stripe in range(-3,4):
					_part("Crossings",crossing+across*stripe*.13,along*.46+across*.065+Vector3.UP*.009,"#e8c7ab",flat)
				var car: Vector3 = crossing + along*rng.randf_range(.72,2.4) + across*.29*side
				_part("Traffic",car+Vector3.UP*.06,along*.43+across*.21+Vector3.UP*.12,["#f0a537","#dad6d4","#606486"][rng.randi()%3])
				_part("Traffic",car+Vector3.UP*.14,along*.22+across*.18+Vector3.UP*.073,"#414669")
	for i in 420:
		var p := Vector3(rng.randf_range(28.1,49.0),-1.55,rng.randf_range(-42,42))
		if i%2 == 0:
			p.x *= -1
		_part("Reflections",p,Vector3(rng.randf_range(.17,1.52),.01,.047),"#996b88" if p.x<0 else "#557097",flat)
