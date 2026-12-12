class_name LocationView
extends Node3D
## Geschichtete Ortskarte mit versenkten Plätzen und herausnehmbaren Markern.

signal clicked(index: int)
signal hovered(index: int)
signal unhovered(index: int)

const SIZE := Vector3(4.96, 0.19, 4.64)
const ART := Rect2(0.048, 0.258, 0.904, 0.485)
const TOKENS := {
	Sym.CIVILIAN: preload("res://assets/textures/tokens/civilian.svg"),
	Sym.THUG: preload("res://assets/textures/tokens/thug.svg")
}
const FREE_TEXT := {
	"shield_hq": "Krise entfernen", "stark_labs": "Storyline tauschen",
	"central_park": "Marker verschieben", "avengers_mansion": "Hand auffüllen",
	"times_square": "Zivilist retten", "avengers_tower": "Deck durchsuchen",
	"helicarrier": "Ort wechseln", "nypd": "Handlanger entfernen"
}

var index := 0
var _rim: StandardMaterial3D
var _stripe: StandardMaterial3D
var _tokens: Array[MeshInstance3D] = []
var _threat_label: Label3D
var _progress: Label3D
var _icon: MeshInstance3D
var _check: MeshInstance3D
var hovered_now := false
var _target := false


func build(loc: LocationState) -> void:
	index = loc.index
	BoardMesh.contact(self, Vector2(SIZE.x,SIZE.z), Vector3(0.02,-0.249,0.12), 0.2, 0.42, 0.88)
	BoardMesh.plate(self, SIZE, Vector3(0,-0.157,0), 0.25, Color("#293953"))
	var frame := BoardMesh.plate(self, Vector3(4.94,0.043,4.62), Vector3(0,-0.04,0), 0.24, Color.WHITE)
	_rim = frame.get_surface_override_material(0)
	BoardMesh.plate(self, Vector3(4.82,0.024,4.50), Vector3(0,-0.012,0), 0.2, Color("#0a1626"))
	if loc.texture != "" and ResourceLoader.exists(loc.texture):
		BoardMesh.plate(self, Vector3(4.70,0.003,3.04), Vector3(0,0.004,-0.666), 0.04,
			Color.WHITE, load(loc.texture), ART)
	if loc.model != "" and ResourceLoader.exists(loc.model):
		var scene = load(loc.model)
		if scene is PackedScene:
			add_child(scene.instantiate())

	# Kopfstreifen und Ortsnummer bleiben beim Drehen lesbar.
	BoardMesh.plate(self, Vector3(4.70,0.01,0.63), Vector3(0,0.014,1.235), 0.095, Color("#caeaf6"))
	BoardMesh.plate(self, Vector3(0.55,0.01,0.52), Vector3(-2.01,0.025,1.235), 0.07, Color("#12314a"))
	BoardMesh.label(self, "%02d" % (index+1), Vector3(-2.01,0.04,1.215), 0.41, 0.46, Color("#94e4ff"))
	BoardMesh.label(self, loc.name.to_upper(), Vector3(0.30,0.035,1.21), 0.49, 3.91, Color("#081626"))

	for i in loc.slots:
		var x := (i - (loc.slots - 1) * 0.5) * 0.83
		BoardMesh.contact(self, Vector2(0.77,0.77), Vector3(x,0.009,0.48), 0.12, 0.11, 0.78)
		BoardMesh.plate(self, Vector3(0.77,0.014,0.77), Vector3(x,0.018,0.45), 0.096, Color("#d0e6f4"))
		BoardMesh.plate(self, Vector3(0.703,0.008,0.703), Vector3(x,0.031,0.45), 0.076, Color("#1b2c3c"))
		var token := BoardMesh.plate(self, Vector3(0.745,0.09,0.745), Vector3(x,0.086,0.45), 0.092, Color("#191626"))
		_tokens.append(token)

	var bar := BoardMesh.plate(self, Vector3(0.50,0.02,0.50), Vector3(-2.06,0.015,1.885), 0.065, Color.WHITE)
	_stripe = bar.get_surface_override_material(0)
	_icon = BoardMesh.decal(self, Vector2(0.37,0.37), Vector3(-2.06,0.04,1.885), preload("res://assets/textures/skull.svg"))
	_check = BoardMesh.decal(self, Vector2(0.37,0.37), Vector3(-2.06,0.04,1.885), preload("res://assets/textures/check.svg"))
	_threat_label = BoardMesh.label(self, "", Vector3(-1.68,0.026,1.86), 0.4, 2.90, Color("#eff8ff"))
	_threat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_progress = BoardMesh.label(self, "", Vector3(2.24,0.026,1.86), 0.39, 1.15, Color.WHITE)
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var area := Area3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(SIZE.x, 0.4, SIZE.z)
	shape.shape = bs
	area.add_child(shape)
	area.input_event.connect(_on_input_event)
	area.mouse_entered.connect(_set_hover.bind(true))
	area.mouse_exited.connect(_set_hover.bind(false))
	add_child(area)


func refresh(loc: LocationState) -> void:
	for i in _tokens.size():
		var marker := _tokens[i]
		marker.visible = i < loc.tokens.size()
		if marker.visible:
			var mat: StandardMaterial3D = marker.get_surface_override_material(0)
			mat.albedo_color = Color.WHITE
			mat.albedo_texture = TOKENS[loc.tokens[i]]
	var active := loc.has_active_threat()
	_icon.visible = active
	_check.visible = not active
	if active:
		var t := loc.threat
		_stripe.albedo_color = Color("#d13146") if t.henchman else Color("#bc651a")
		_threat_label.text = t.name.to_upper()
		_progress.modulate = Color("#ff8181") if t.henchman else Color("#ffcb68")
		if t.henchman:
			_progress.text = "%d LP" % t.remaining_health()
		else:
			var done := 0
			var total := 0
			for k in t.requirements:
				done += int(t.progress[k])
				total += int(t.requirements[k])
			_progress.text = "%d / %d" % [done, total]
	else:
		_stripe.albedo_color = Color("#29c494")
		_progress.modulate = Color("#64efd0")
		_progress.text = "ZUGENDE"
		_threat_label.text = str(FREE_TEXT.get(loc.id, "Ortsaktion")).to_upper()
	for l: Label3D in [_threat_label, _progress]:
		var max_width := 2.71 if l == _threat_label else 1.12
		l.pixel_size = minf(0.4 / 82, max_width / maxf(1, l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 82).x))


func _set_hover(on: bool) -> void:
	hovered_now = on
	set_highlight(_target)
	if on:
		hovered.emit(index)
	else:
		unhovered.emit(index)


func set_highlight(on: bool) -> void:
	_target = on
	_rim.albedo_color = Color("#73a0bb")
	if _target:
		_rim.albedo_color = Color("#4cfff1")
	if hovered_now:
		_rim.albedo_color = Color("#ffcf5b")
	scale = Vector3.ONE * (1.025 if _target else 1.0)


func _on_input_event(_camera, event: InputEvent, _pos, _normal, _shape) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(index)
