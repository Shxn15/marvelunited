class_name MissionDashboard
extends Node3D
## Die Missionen haben feste Ablageplätze. Die Belohnungen darüber werden
## unabhängig von der Reihenfolge der Karten von links nach rechts aktiv.

const TOKENS := {
	Sym.THUG: preload("res://assets/textures/tokens/thug.svg"),
	Sym.CIVILIAN: preload("res://assets/textures/tokens/civilian.svg"),
	"threat": preload("res://assets/textures/tokens/threat.svg")
}
const ORDER := [Sym.THUG, Sym.CIVILIAN, "threat"]
const TITLES := ["HANDLANGER", "ZIVILISTEN", "BEDROHUNGEN"]
const REWARDS := ["2 HELDENKARTEN", "VERWUNDBAR", "+1 HANDKARTE"]
const PRINT := Color(1, 1, 1, 0.22)
var cards := {}
var slots := {}
var health: Label3D
var rewards: Array[Label3D] = []
var insert: MeshInstance3D


func build(game: GameController) -> void:
	BoardMesh.contact(self, Vector2(8.6,6.20), Vector3(0,-0.245,0.12), 0.65,0.32,0.9)
	var frame := BoardMesh.plate(self,Vector3(8.64,0.14,6.04),Vector3(0,-0.13,0),0.50,
		Color.WHITE,preload("res://assets/textures/dashboard/frame.svg"))
	frame.get_surface_override_material(0).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var v := game.villain
	if not v.dashboard.is_empty() and ResourceLoader.exists(v.dashboard):
		insert = BoardMesh.plate(self,Vector3(7.46,0.08,3.28),Vector3(0,-0.01,-1.47),
			0.07,Color.WHITE,load(v.dashboard))
	else:
		BoardMesh.label(self, v.name.to_upper(), Vector3(0,0,-1.6), 0.85,6.0,Color.WHITE)
	var life := BoardMesh.decal(self,Vector2(0.86,0.86),Vector3(-3.16,0.07,-0.35),
		preload("res://assets/textures/tokens/life.svg"))
	life.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	health = BoardMesh.label(self, "11", Vector3(-3.44,0.105,-0.63),0.48,0.65,Color.WHITE)
	health.outline_size = 20
	health.outline_modulate = TableStyle.INK
	for col in ORDER.size():
		var x := (col-1)*2.5
		rewards.append(BoardMesh.label(self,REWARDS[col],Vector3(x,-0.035,0.68),0.31,1.98,TableStyle.INK))
		BoardMesh.plate(self,Vector3(1.95,0.02,0.78),Vector3(x,-0.035,2.1),0.09,Color("#279556"))
		BoardMesh.label(self,"ERFÜLLT",Vector3(x,0,2.1),0.39,1.8,Color.WHITE)
	for m in game.missions:
		if m.counter in ORDER:
			_build_mission(m)
	refresh(game)


func _build_mission(m: Dictionary) -> void:
	var col := ORDER.find(m.counter)
	var card := Node3D.new()
	add_child(card)
	card.position = Vector3((col-1)*2.50,0.02,2.67)
	cards[m.counter] = card
	BoardMesh.contact(card,Vector2(2.42,3.21),Vector3(0.02,-0.075,0.07),0.08,0.12,0.75)
	BoardMesh.plate(card,Vector3(2.42,0.072,3.23),Vector3.ZERO,0.09,Color.WHITE,
		load("res://assets/textures/dashboard/%s.svg" % m.counter))
	BoardMesh.label(card,TITLES[col],Vector3(0,0.052,-0.88),0.31,1.97,TableStyle.INK)
	var columns := 2 if m.slots == 4 else 3
	var markers := []
	var step := 0.84 if columns == 2 else 0.635
	var side := 0.69 if columns == 2 else 0.575
	for i in m.slots:
		var at := Vector3((i%columns-(columns-1)*0.5)*step,0.055,
			(-0.15 if columns == 2 else -0.33)+floori(float(i)/columns)*step)
		BoardMesh.plate(card,Vector3(side,0.012,side),at,0.065,Color("#fffdf8"))
		markers.append(BoardMesh.decal(card,Vector2.ONE*side,at+Vector3.UP*0.02,TOKENS[m.counter]))
	slots[m.counter] = markers


func refresh(game: GameController) -> void:
	health.text = str(game.villain.health)
	for i in rewards.size():
		rewards[i].modulate = Color("#008045") if i < game.missions_completed else TableStyle.INK
	for m in game.missions:
		if not cards.has(m.counter):
			continue
		cards[m.counter].visible = not m.complete
		for i in m.slots:
			var marker: MeshInstance3D = slots[m.counter][i]
			marker.material_override.albedo_color = Color.WHITE if i < m.progress else PRINT
