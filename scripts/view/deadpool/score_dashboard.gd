extends RefCounted
## Die-cut insert. Preserve the aspect ratio of the scan, with the point legend
## on the empty wings of the regular mission tray.
const GOLD := Color("#ffe173")
const PAPER := Color("#fff4d2")
const DARK := Color("#161423")
const TAPE := preload("res://assets/gui/deadpool/tape.svg")


static func build(root: Node3D, art: Texture2D) -> MeshInstance3D:
	var ratio := float(art.get_height()) / art.get_width()
	_hex(root, ratio, 3.80, -0.035, DARK)
	_hex(root, ratio, 3.76, -0.008, GOLD)
	var insert := _hex(root, ratio, 3.70, 0.026, Color.WHITE, art)
	for side: int in [-1, 1]:
		var x := 2.81 * side
		BoardMesh.plate(root, Vector3(1.81,0.07,3.05), Vector3(x,-0.01,-1.47), 0.12, DARK)
		var tape := BoardMesh.decal(root, Vector2(1.92,0.49), Vector3(x,0.045,-2.61), TAPE)
		tape.rotation.y = side * 0.043
		BoardMesh.label(tape, "UNSTERBLICH" if side < 0 else "EURE PUNKTE", Vector3(0,0.02,0), 0.24,1.52,DARK)
	BoardMesh.decal(root, Vector2.ONE*0.71, Vector3(-2.81,0.054,-1.99), preload("res://assets/gui/deadpool/mask.svg"))
	BoardMesh.label(root,"0 LP? VOLLE LP!\n+1 HELDENKARTE\nBIS ZUM ZUG",Vector3(-2.81,0.062,-1.23),0.195,1.55,PAPER)
	BoardMesh.label(root,"LP",Vector3(-2.26,0.08,-0.39),0.26,0.5,GOLD)
	var counter := BoardMesh.label(insert,"−100",Vector3(2.81,0.042,-1.92),0.66,1.46,GOLD)
	counter.name = "Total"
	for i in 4:
		var z := -1.32 + i*0.33
		BoardMesh.label(root,["+1","+5","+10","−10"][i],Vector3(2.26,0.062,z),0.235,0.44,GOLD if i < 3 else Color("#ff7479"))
		BoardMesh.label(root,["FIGUR","BEDROHUNG","JOKERKARTE","HELD RAUS"][i],Vector3(3.06,0.062,z),0.185,0.99,PAPER)
	return insert


static func _hex(parent: Node3D, ratio: float, width: float, y: float, tint: Color, art: Texture2D = null) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,5):
		for n: int in [0,i,i+1]:
			var p := Vector2.RIGHT.rotated(n * TAU / 6) * 0.496
			surface.set_normal(Vector3.UP)
			surface.set_uv(Vector2(p.x,p.y / ratio) + Vector2.ONE * 0.5)
			surface.add_vertex(Vector3(p.x * width, 0, p.y * width))
	var piece := MeshInstance3D.new()
	piece.mesh = surface.commit()
	piece.position = Vector3(0,y,-1.47)
	piece.set_surface_override_material(0, BoardMesh.ink(tint,art))
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece
