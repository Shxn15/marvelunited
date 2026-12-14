class_name Puck
extends Node3D
## Spielfigur. Ohne Modell: runder Stein (Puck) in der Figurenfarbe.
## Mit Modell (model_path, z.B. eine .glb): Das Modell wird automatisch auf
## MODEL_HEIGHT skaliert, mittig auf einen flachen Sockel in der Figurenfarbe gestellt
## und der Sockel zeigt den aktiven Helden an.

const MODEL_HEIGHT := 1.93      # Zielhoehe eines Modells in Welt-Einheiten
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
var _move_target := Vector3.ZERO
var _has_move_target := false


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
			_attach_model(scene.instantiate(), model_path.get_file() in ["iron_man.glb","black_widow.glb","ultron.glb"] or model_path in ["res://assets/heroes/iron_man/model.glb", "res://assets/heroes/black_widow/model.glb"])
	if _model_root == null:
		var portrait := TableStyle.portrait(p_name.to_lower().replace(" ", "_").replace("-", "_"))
		if portrait != null:
			var stand := Node3D.new()
			var panel := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(1.48, 1.48 * float(portrait.get_height()) / maxf(1.0, portrait.get_width()))
			panel.mesh = quad
			panel.position.y = quad.size.y * 0.5
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = portrait
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			panel.material_override = mat
			stand.add_child(panel)
			var border := MeshInstance3D.new()
			var card := BoxMesh.new()
			card.size = Vector3(quad.size.x+0.072,quad.size.y+0.072,0.050)
			border.mesh = card
			border.position = panel.position - Vector3(0,0,0.031)
			border.material_override = BoardMesh.ink(Color("#e1e9fa"))
			stand.add_child(border)
			# Etwas nach hinten neigen, damit die Illustration von oben lesbar ist.
			stand.rotation_degrees.x = -17
			_attach_model(stand, false)


func has_model() -> bool:
	return _model_root != null


func _attach_model(model: Node3D, centered_base: bool) -> void:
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
		# Die Figuren stehen auf einem kreisrunden, im GLB zentrierten Fuß.
		# Seitlich ausgestreckte Arme dürfen den Fuß nicht verschieben.
		var base_top := body.mesh.get_aabb().size.y * BASE_HEIGHT_SCALE
		var center := Vector3.ZERO if centered_base else aabb.get_center()
		model.position = Vector3(-center.x * s, -aabb.position.y * s + base_top, -center.z * s)
	# Puck wird zum flachen Sockel in Figurenfarbe
	body.scale = Vector3(1.86, BASE_HEIGHT_SCALE, 1.86)
	body.position.y = body.mesh.get_aabb().size.y * BASE_HEIGHT_SCALE * 0.5
	BoardMesh.contact(self, Vector2(1.46,1.46), Vector3(0,0.001,0), 0.73, 0.25, 0.86)
	BoardMesh.disc(self, 0.72, 0.026, 0.014, Color("#091322"))
	name_label.visible = false
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


## Manche Godot-Importer behalten COLOR_0 im Mesh, aktivieren es aber
## nicht am Material. Die Miniaturen verwenden es für Hauttöne und Schatten.
static func apply_paint(mi: MeshInstance3D) -> void:
	if not mi.mesh is ArrayMesh:
		return
	for i in mi.mesh.get_surface_count():
		var material := mi.get_active_material(i) as StandardMaterial3D
		if material and mi.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
			var paint := material.duplicate() as StandardMaterial3D
			paint.vertex_color_use_as_albedo = true
			mi.set_surface_override_material(i, paint)


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_model_meshes.append(node)
		apply_paint(node)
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
	if has_model():
		_material.albedo_color = Color("#ffda4c") if active else color
	name_label.outline_modulate = Color("#ffd54f") if active else Color.BLACK
	name_label.font_size = 50 if active else 40


## Laesst das Modell zur Kamera schauen (Blickrichtung um die Hochachse).
func face_yaw(yaw: float) -> void:
	rotation.y = yaw


func is_moving() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


func move_to(pos: Vector3, animate := true) -> void:
	# Several changed signals can refer to the same destination. Never
	# restart an in-flight animation just because the HUD was refreshed.
	if animate and _has_move_target and _move_target.is_equal_approx(pos) and is_moving():
		return
	var was_moving := is_moving()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_move_target = pos
	_has_move_target = true
	if not animate or position.distance_to(pos) < 0.01:
		position = pos
		return
	var origin := position
	var planar_distance := Vector2(pos.x - origin.x, pos.z - origin.z).length()
	var height := clampf(planar_distance * 0.14, 0.0, 0.85)
	# If redirected while in the air, continue from the current pose
	# without stacking another full jump on top of it.
	if was_moving:
		height = minf(height, 0.22)
	var duration := clampf(0.18 + planar_distance * 0.033, 0.22, 0.58)
	_tween = create_tween()
	# One continuous curve: no stop at the apex, exact landing.
	_tween.tween_method(func(t: float):
		position = origin.lerp(pos, t) + Vector3.UP * (sin(PI * t) * height),
		0.0, 1.0, duration).set_trans(Tween.TRANS_LINEAR)
	_tween.tween_callback(func(): position = pos)
