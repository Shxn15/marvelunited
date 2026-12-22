extends MissionDashboard
## One continuous hexagonal insert. Positions are fractions of the print
## width, independent of the importer's texture resolution.
const Print := preload("res://scripts/view/sentinels/print.gd")
const WIDTH := 11.12
const HEARTS := [Vector2(-0.267,-0.103),Vector2(-0.012,-0.103),Vector2(0.243,-0.103),Vector2(-0.194,0.368)]
var stacks: Array = []
var markers := {}
var pile: Array = []
var reveal: Array = []


func build(g: GameController) -> void:
	name = "FuturePastDashboard"
	insert = Print.dashboard(self, load(g.villain.dashboard), WIDTH)
	insert.name = "DaysOfFuturePast"
	insert.position.y = -0.024
	for i in g.sentinels.units.size():
		stacks.append(_stack(i))
	health = _stack(3)
	for step in g.villain.plot_max + 1:
		plot_positions.append(Vector3((-0.373 + 0.0497 * step) * WIDTH, 0.2, 0.047 * WIDTH))
	_make_cube()
	_targets(g)
	refresh(g)


func _stack(index: int) -> Label3D:
	var p: Vector2 = HEARTS[index] * WIDTH
	var root := Node3D.new()
	root.name = "HealthPile%d" % index
	insert.add_child(root)
	root.position = Vector3(p.x,0.006,p.y)
	var size := 0.81 if index < 3 else 0.94
	BoardMesh.contact(root,Vector2.ONE*size,Vector3(0.035,0,0.046),0.035,0.095,0.78)
	for layer in 3:
		var chip := BoardMesh.plate(root, Vector3(size,0.042,size), Vector3(0,0.024+layer*0.044,0),
			0.035,Color.WHITE,preload("res://assets/textures/tokens/life.svg"))
		chip.rotation.y = [0.03,-0.025,0.0][layer]
		chip.get_surface_override_material(0).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var label := BoardMesh.label(root,"12",Vector3(-0.27,0.16,-0.255),0.45,0.6,Color.WHITE)
	label.outline_size = 23
	label.outline_modulate = TableStyle.INK
	return label


func _targets(g: GameController) -> void:
	var protocol := g.sentinels
	if g.solo_mode():
		for i in protocol.units.size():
			var back := Print.token(self,i,true)
			back.position = Vector3(-5.3,-0.13+i*0.12,10.06)
			back.rotation.y = 0.07 * (i-1)
			pile.append(back)
			var front := Print.token(self,i,false)
			front.position = Vector3(5.3,-0.13,10.06)
			reveal.append(front)
	else:
		for i in protocol.units.size():
			var token := Print.token(self,i,false)
			token.name = "Target" + SentinelProtocol.NUMBERS[i]
			token.position = Vector3([-5.1,5.1,7.92][i],-0.13,10.06)
			var label := BoardMesh.label(token,g.heroes[i].name.to_upper(),Vector3(0,0.02,1.26),0.37,2.52,TableStyle.GOLD)
			label.outline_size = 20
			label.outline_modulate = TableStyle.INK
			markers[i] = token


func _update_pile(label: Label3D, count: int) -> void:
	label.text = str(count)
	var root := label.get_parent() as Node3D
	root.visible = count > 0
	for i in 3:
		root.get_child(i+1).visible = count > i
	label.position.y = 0.028 + mini(count,3)*0.044


func refresh(g: GameController) -> void:
	var protocol := g.sentinels
	for i in stacks.size():
		_update_pile(stacks[i], protocol.units[i].health)
	_update_pile(health,g.villain.health)
	set_plot(g.villain.plot_value)
	for i in markers:
		markers[i].visible = protocol.targets.has(i)
	for i in pile.size():
		pile[i].visible = g.hunting() and i < protocol.pile.size()
		reveal[i].visible = g.hunting() and protocol.units[i] == protocol.revealed
