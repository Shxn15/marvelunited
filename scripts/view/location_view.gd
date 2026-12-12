class_name LocationView
extends Node3D
## 3D-Darstellung eines Ortes: Plattform, Name, Markerplaetze, Bedrohung/Zugende-Effekt.
## Optional: LocationState.texture (Bild auf der Plattform) oder .model (eigene 3D-Szene).

signal clicked(index: int)
signal hovered(index: int)
signal unhovered(index: int)

const SIZE := Vector3(3.6, 0.14, 2.8)
const CIV_COLOR := Color("#e8f1ff")
const THUG_COLOR := Color("#4a2b5e")

var index := 0
var _tile_mat := StandardMaterial3D.new()
var _base_color := Color("#3b4357")
var _slot_meshes: Array = []
var _slot_mats: Array = []
var _name_label: Label3D
var _threat_label: Label3D
var _threat_plate: MeshInstance3D
var _threat_mat := StandardMaterial3D.new()


func build(loc: LocationState) -> void:
	index = loc.index
	# Plattform
	var tile := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = SIZE
	tile.mesh = box
	tile.position.y = -SIZE.y * 0.5
	_tile_mat.albedo_color = _base_color
	_tile_mat.roughness = 0.8
	if loc.texture != "" and ResourceLoader.exists(loc.texture):
		_tile_mat.albedo_texture = load(loc.texture)
		_base_color = Color.WHITE
		_tile_mat.albedo_color = _base_color
	tile.material_override = _tile_mat
	add_child(tile)
	if loc.model != "" and ResourceLoader.exists(loc.model):
		var scene = load(loc.model)
		if scene is PackedScene:
			add_child(scene.instantiate())

	# Name
	_name_label = _flat_label(loc.name, 60, Vector3(0, 0.01, -1.04))
	_name_label.outline_size = 10
	add_child(_name_label)

	# Markerplaetze
	var spacing := 0.5
	var start_x := -spacing * (loc.slots - 1) * 0.5
	for i in loc.slots:
		var m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.17
		cyl.bottom_radius = 0.17
		cyl.height = 0.1
		m.mesh = cyl
		var mat := StandardMaterial3D.new()
		m.material_override = mat
		m.position = Vector3(start_x + i * spacing, 0.05, -0.58)
		add_child(m)
		_slot_meshes.append(m)
		_slot_mats.append(mat)

	# Bedrohungskarte / Zugende-Effekt
	_threat_plate = MeshInstance3D.new()
	var plate := BoxMesh.new()
	plate.size = Vector3(3.4, 0.02, 1.0)
	_threat_plate.mesh = plate
	_threat_plate.position = Vector3(0, 0.01, 0.84)
	_threat_plate.material_override = _threat_mat
	add_child(_threat_plate)
	_threat_label = _flat_label("", 44, Vector3(0, 0.03, 0.84))
	_threat_label.width = 660
	_threat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_threat_label)

	# Klickflaeche
	var area := Area3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(SIZE.x, 0.6, SIZE.z)
	shape.shape = bs
	area.add_child(shape)
	area.input_event.connect(_on_input_event)
	area.mouse_entered.connect(func(): hovered.emit(index))
	area.mouse_exited.connect(func(): unhovered.emit(index))
	add_child(area)


func _flat_label(text: String, size: int, pos: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.005
	l.rotation_degrees = Vector3(-90, 0, 0)
	l.position = pos
	l.outline_size = 6
	return l


func refresh(loc: LocationState) -> void:
	for i in _slot_meshes.size():
		var mat: StandardMaterial3D = _slot_mats[i]
		var m: MeshInstance3D = _slot_meshes[i]
		if i < loc.tokens.size():
			var t: String = loc.tokens[i]
			mat.albedo_color = CIV_COLOR if t == Sym.CIVILIAN else THUG_COLOR
			m.scale = Vector3(1, 2.2, 1)
		else:
			mat.albedo_color = Color(0, 0, 0, 1).lerp(_base_color, 0.5)
			m.scale = Vector3(1, 0.4, 1)
	if loc.has_active_threat():
		var t := loc.threat
		var kind := "SCHERGE" if t.henchman else "BEDROHUNG"
		_threat_label.text = "%s: %s\n%s" % [kind, t.name, t.progress_text()]
		_threat_mat.albedo_color = Color("#7a2626") if t.henchman else Color("#6b4a1c")
	else:
		_threat_label.text = "ZUGENDE:\n%s" % loc.end_of_turn_text
		_threat_mat.albedo_color = Color("#1f5a3a")


func set_highlight(on: bool) -> void:
	_tile_mat.albedo_color = Color("#4f7fb8") if on else _base_color
	if _tile_mat.albedo_texture != null:
		_tile_mat.albedo_color = Color("#a8d0ff") if on else Color.WHITE


func _on_input_event(_camera, event: InputEvent, _pos, _normal, _shape) -> void:
	# Klick erst beim Loslassen: so kann die Kamera mit gedrueckter Maustaste gedreht werden,
	# ohne versehentlich einen Ort anzuklicken (BoardView filtert Ziehbewegungen heraus).
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(index)
