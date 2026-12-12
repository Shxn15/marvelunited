class_name Puck
extends Node3D
## Spielfigur. Ohne Modell: runder Stein (Puck) in der Figurenfarbe.
## Mit Modell (model_path, z.B. eine .glb): Das Modell wird automatisch auf
## MODEL_HEIGHT skaliert, mittig auf einen flachen Sockel in der Figurenfarbe gestellt
## und der Name schwebt darueber.

const MODEL_HEIGHT := 1.25      # Zielhoehe eines Modells in Welt-Einheiten
const BASE_HEIGHT_SCALE := 0.35  # Sockel = flachgedrueckter Puck

@onready var body: MeshInstance3D = $Body
@onready var name_label: Label3D = $NameLabel

var display_name := ""
var color := Color("#2f7bff")
var _material := StandardMaterial3D.new()
var _model_root: Node3D = null   # Drehpunkt fuer K.O. / Blickrichtung
var _model_meshes: Array = []
var _ko_overlay := StandardMaterial3D.new()
var _tween: Tween


func configure(p_name: String, p_color: Color, model_path := "", texture_path := "") -> void:
	display_name = p_name
	color = p_color
	name_label.text = p_name
	_material.albedo_color = p_color
	_material.roughness = 0.35
	_material.metallic = 0.1
	if texture_path != "" and ResourceLoader.exists(texture_path):
		_material.albedo_texture = load(texture_path)
		_material.albedo_color = Color.WHITE
	body.material_override = _material
	_ko_overlay.albedo_color = Color(0, 0, 0, 0.55)
	_ko_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ko_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if model_path != "" and ResourceLoader.exists(model_path):
		var scene = load(model_path)
		if scene is PackedScene:
			_attach_model(scene.instantiate())


func has_model() -> bool:
	return _model_root != null


func _attach_model(model: Node3D) -> void:
	_model_root = Node3D.new()
	_model_root.name = "ModelRoot"
	add_child(_model_root)
	_model_root.add_child(model)
	_collect_meshes(model)
	# Groesse normalisieren: Hoehe -> MODEL_HEIGHT, unten auf den Sockel, mittig
	var aabb := _combined_aabb(model)
	if aabb.size.y > 0.0:
		var s := MODEL_HEIGHT / aabb.size.y
		model.scale = Vector3.ONE * s
		var center := aabb.get_center()
		var base_top := body.mesh.get_aabb().size.y * BASE_HEIGHT_SCALE
		model.position = Vector3(-center.x * s, -aabb.position.y * s + base_top, -center.z * s)
	# Puck wird zum flachen Sockel in Figurenfarbe
	body.scale = Vector3(1.0, BASE_HEIGHT_SCALE, 1.0)
	body.position.y = body.mesh.get_aabb().size.y * BASE_HEIGHT_SCALE * 0.5
	name_label.position.y = MODEL_HEIGHT + 0.35


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_model_meshes.append(node)
	for c in node.get_children():
		_collect_meshes(c)


## Gemeinsame Bounding-Box aller Meshes im lokalen Raum von root.
func _combined_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for m in _model_meshes:
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := _relative_transform(root, mi)
		var box: AABB = xf * mi.mesh.get_aabb()
		if first:
			result = box
			first = false
		else:
			result = result.merge(box)
	return result


func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return root.transform * xf


func set_ko(ko: bool) -> void:
	# K.O.: Figur "hinlegen" und abdunkeln.
	if _model_root != null:
		_model_root.rotation.x = deg_to_rad(-80) if ko else 0.0
		_model_root.position.y = 0.25 if ko else 0.0
		for m in _model_meshes:
			(m as MeshInstance3D).material_overlay = _ko_overlay if ko else null
	else:
		body.rotation = Vector3(0, 0, deg_to_rad(80)) if ko else Vector3.ZERO
	_material.albedo_color = color.darkened(0.6) if ko else color
	name_label.text = display_name + (" (K.O.)" if ko else "")


func set_active(active: bool) -> void:
	name_label.outline_modulate = Color("#ffd54f") if active else Color.BLACK
	name_label.font_size = 50 if active else 40


## Laesst das Modell zur Kamera schauen (Blickrichtung um die Hochachse).
func face_yaw(yaw: float) -> void:
	rotation.y = yaw


func move_to(pos: Vector3, animate := true) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if not animate or position.distance_to(pos) < 0.01:
		position = pos
		return
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var mid := (position + pos) * 0.5 + Vector3(0, 1.2, 0)
	_tween.tween_property(self, "position", mid, 0.2)
	_tween.tween_property(self, "position", pos, 0.2)
