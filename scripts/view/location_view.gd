class_name LocationView
extends Node3D
## Geschichtete Ortskarte mit versenkten Plätzen und herausnehmbaren Markern.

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
var threat_card: MeshInstance3D
var _stamps: Array[MeshInstance3D] = []
var _life: Label3D
var _threat_glow: MeshInstance3D
var _rim: StandardMaterial3D
var _stripe: StandardMaterial3D
var _tokens: Array[MeshInstance3D] = []
var _threat_label: Label3D
var _progress: Label3D
var _icon: MeshInstance3D
var _check: MeshInstance3D
var _glows: Array[MeshInstance3D] = []
var _outline: MeshInstance3D
var _cost: Label3D
const TOKEN_Y := 0.131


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

	# Schrift, Marker und Plättchen verwenden dasselbe lokale Koordinatensystem.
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
		_glows.append(BoardMesh.glow(self,Vector2(0.75,0.75),Vector3(x,TOKEN_Y+0.006,0.45),0.095,0.043,0.28))

	if loc.threat and not loc.threat.art.is_empty() and ResourceLoader.exists(loc.threat.art):
		_build_threat(loc.threat)
	var bar := BoardMesh.plate(self, Vector3(0.58,0.063,0.58), Vector3(-2.06,0.039,1.885), 0.065, Color.WHITE)
	_stripe = bar.get_surface_override_material(0)
	_icon = BoardMesh.decal(self, Vector2(0.58,0.58), Vector3(-2.06,0.074,1.885), preload("res://assets/textures/tokens/threat.svg"))
	_check = BoardMesh.decal(self, Vector2(0.37,0.37), Vector3(-2.06,0.074,1.885), preload("res://assets/textures/check.svg"))
	_threat_label = BoardMesh.label(self, "", Vector3(-1.68,0.026,1.86), 0.4, 2.90, Color("#eff8ff"))
	_threat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_progress = BoardMesh.label(self, "", Vector3(2.24,0.026,1.86), 0.39, 1.15, Color.WHITE)
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_outline = BoardMesh.glow(self,Vector2(SIZE.x,SIZE.z),Vector3(0,0.008,0),0.25,0.052,0.38)
	_cost = BoardMesh.label(self, "", Vector3(-1.91,0.04,-1.79),0.55,0.72,Color.WHITE)
	_cost.outline_size = 24
	_cost.outline_modulate = Color("#042337")
	_cost.visible = false


func _build_threat(t: ThreatCard) -> void:
	threat_card = BoardMesh.plate(self, Vector3(3.80,0.075,2.70), Vector3(0,-0.095,3.56),
		0.07, Color.WHITE, load(t.art))
	BoardMesh.contact(threat_card, Vector2(3.80,2.70), Vector3(0,-0.15,0.07),0.07,0.21,0.85)
	_threat_glow = BoardMesh.glow(threat_card,Vector2(3.80,2.70),Vector3(0,0.05,0),0.07,0.035,0.20)
	_threat_glow.material_override.set_shader_parameter("tint", Color("#e177ff"))
	if t.henchman:
		var life := BoardMesh.decal(threat_card,Vector2(0.71,0.71),Vector3(-1.39,0.06,0.84),
			preload("res://assets/textures/tokens/life.svg"))
		life.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_life = BoardMesh.label(threat_card,"",Vector3(-1.62,0.08,0.57),0.39,0.46,Color.WHITE)
		_life.outline_size = 16
		_life.outline_modulate = TableStyle.INK
		return
	var actions := []
	for sym in t.requirements:
		for i in int(t.requirements[sym]):
			actions.append(sym)
	var width := 3.70 / maxf(actions.size(),1)
	for i in actions.size():
		var marker := BoardMesh.decal(threat_card,Vector2(width*0.94,0.96),
			Vector3((i-(actions.size()-1)*0.5)*width,0.068,0.81),ActionArt.ICONS[actions[i]])
		_stamps.append(marker)


func refresh(loc: LocationState) -> void:
	for i in _tokens.size():
		var marker := _tokens[i]
		marker.visible = i < loc.tokens.size()
		if marker.visible:
			var mat: StandardMaterial3D = marker.get_surface_override_material(0)
			mat.albedo_color = Color.WHITE
			mat.albedo_texture = TOKENS[loc.tokens[i]]
	var active := loc.has_active_threat()
	if threat_card:
		threat_card.visible = active
	_icon.visible = active
	_check.visible = not active
	if active:
		var t := loc.threat
		_stripe.albedo_color = Color("#221126")
		_threat_label.text = t.name.to_upper()
		_progress.modulate = Color("#ff8181") if t.henchman else Color("#ffcb68")
		if t.henchman:
			_progress.text = "%d LP" % t.remaining_health()
			if _life:
				_life.text = str(t.remaining_health())
		else:
			var done := 0
			var total := 0
			for k in t.requirements:
				for j in int(t.requirements[k]):
					if total+j < _stamps.size():
						_stamps[total+j].visible = j < int(t.progress[k])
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


## Auch bei gedrehter Kamera das tatsächlich getroffene Feld prüfen.
func contains(point: Vector3) -> bool:
	var p := to_local(point).abs()
	return p.x < SIZE.x * 0.5 and p.z < SIZE.z * 0.5 and p.x + p.z <= (SIZE.x + SIZE.z) * 0.5 - 0.25


func marker_at(point: Vector3) -> int:
	var p := to_local(point)
	for i in _tokens.size():
		var delta := (p - _tokens[i].position).abs()
		if _tokens[i].visible and maxf(delta.x,delta.z) < 0.4:
			return i
	return -1


func show_actions(loc: LocationState, allowed: Array) -> void:
	if _threat_glow:
		_threat_glow.visible = "threat" in allowed and loc.has_active_threat()
	for i in _glows.size():
		var token: String = loc.tokens[i] if i < loc.tokens.size() else ""
		_glows[i].visible = token in allowed
		if _glows[i].visible:
			var tint := Color("#25dfff") if token == Sym.CIVILIAN else Color("#ff3027")
			_glows[i].material_override.set_shader_parameter("tint",tint)


func set_highlight(target: bool, hover := false, cost := 0) -> void:
	var color := Color("#ffcf5b") if hover else Color("#3dffdd")
	_rim.albedo_color = color if target or hover else Color("#73a0bb")
	_outline.visible = target
	if target:
		_outline.material_override.set_shader_parameter("tint",color)
	_cost.visible = target and cost > 0
	if _cost.visible:
		_cost.text = "×%d" % cost
		_cost.modulate = color

func over_threat(point: Vector3) -> bool:
	var p := to_local(point)
	return threat_card != null and threat_card.visible and absf(p.x) < 1.9 and p.z >= 2.21 and p.z <= 4.91
