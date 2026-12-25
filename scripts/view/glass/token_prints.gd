class_name TokenPrints
extends SubViewport
## WIP: the game pieces as small 3D pictures for lists. All kinds are drawn once into one
## picture; a list with fifty of them costs no more than fifty flat icons.

const KINDS := [Sym.THUG, Sym.CIVILIAN, Sym.DOOMBOT, "threat", Sym.MOVE, Sym.ATTACK, Sym.HEROIC, Sym.WILD, SymbolShape.CRISIS]
const CELL := 144
const COLUMNS := 3
const FIELD := 10.0
## How the pieces lie, in degrees: tipped towards the reader and a little turned.
const LEAN := Vector2(74, 20)

## They outlive the pieces, which still ask for them while they go.
var _materials: Array[Material] = []


func _init() -> void:
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_8X
	size = Vector2i(CELL * COLUMNS, CELL * ceili(float(KINDS.size()) / COLUMNS))
	render_target_update_mode = SubViewport.UPDATE_DISABLED


## Only once somebody looks: most matches never open the log.
func _build() -> void:
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = float(size.y) / CELL
	camera.position.z = 20.0
	add_child(camera)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#9fc4ff")
	world.environment.ambient_light_energy = 1.2
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 2.4
	add_child(sun)
	for i in KINDS.size():
		var kind: String = KINDS[i]
		var holder := Node3D.new()
		holder.position = Vector3(i % COLUMNS - (COLUMNS - 1) * 0.5, camera.size * 0.5 - 0.5 - i / COLUMNS, 0)
		holder.basis = Basis(Vector3.UP, deg_to_rad(LEAN.y)) * Basis(Vector3.RIGHT, deg_to_rad(LEAN.x))
		add_child(holder)
		if SymbolShape.OUTLINES.has(kind):
			var symbol := SymbolShape.piece(kind, 0.18)
			holder.add_child(symbol)
			_materials.append(symbol.get_surface_override_material(0))
			holder.scale = Vector3.ONE * 0.70
		else:
			var art: Texture2D = LocationView.TOKENS.get(kind, preload("res://assets/textures/tokens/threat.svg"))
			var piece := BoardMesh.plate(holder, Vector3(0.77, 0.16, 0.77), Vector3.ZERO, 0.09, Color("#5a2c86") if kind == "threat" else Color("#262038"), art)
			(piece.get_surface_override_material(0) as StandardMaterial3D).albedo_color = Color.WHITE
			_materials.append(piece.get_surface_override_material(0))


static func has(kind: String) -> bool:
	return kind in KINDS


func print_of(kind: String) -> Texture2D:
	if get_child_count() == 0:
		_build()
	var part := AtlasTexture.new()
	var i := KINDS.find(kind)
	part.atlas = get_texture()
	part.region = Rect2((i % COLUMNS) * CELL, (i / COLUMNS) * CELL, CELL, CELL)
	return part
