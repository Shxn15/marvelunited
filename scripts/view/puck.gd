class_name Puck
extends Node3D
## Spielfigur-Platzhalter: runder Stein (Puck) mit Namen darueber.
## Spaeter: model_path auf eine .glb/.tscn setzen -> ersetzt den Puck durch ein 3D-Modell,
## texture_path setzt eine Textur auf den Puck.

@onready var body: MeshInstance3D = $Body
@onready var name_label: Label3D = $NameLabel

var display_name := ""
var color := Color("#2f7bff")
var _material := StandardMaterial3D.new()
var _model: Node3D = null
var _tween: Tween


func configure(p_name: String, p_color: Color, model_path := "", texture_path := "") -> void:
	display_name = p_name
	color = p_color
	name_label.text = p_name
	name_label.modulate = Color.WHITE
	_material.albedo_color = p_color
	_material.roughness = 0.35
	_material.metallic = 0.1
	if texture_path != "" and ResourceLoader.exists(texture_path):
		_material.albedo_texture = load(texture_path)
		_material.albedo_color = Color.WHITE
	body.material_override = _material
	if model_path != "" and ResourceLoader.exists(model_path):
		var scene = load(model_path)
		if scene is PackedScene:
			_model = scene.instantiate()
			add_child(_model)
			body.visible = false


func set_ko(ko: bool) -> void:
	# K.O.: Figur "hinlegen" (Puck kippen) und abdunkeln.
	var target := Vector3(0, 0, deg_to_rad(80)) if ko else Vector3.ZERO
	var node: Node3D = _model if _model != null else body
	node.rotation = target
	_material.albedo_color = color.darkened(0.6) if ko else color
	name_label.text = display_name + (" (K.O.)" if ko else "")


func set_active(active: bool) -> void:
	name_label.outline_modulate = Color("#ffd54f") if active else Color.BLACK
	name_label.font_size = 50 if active else 40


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
