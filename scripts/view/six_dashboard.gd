extends MissionDashboard
## The 1000-unit source defines UVs and the die cut. Type and ink sit on
## separate surfaces so the original scan never determines the font resolution.
const U := 0.00855
const DARK := Color("#211b20")
const AGENT := Color("#e0dfe5")
const FACE := [
	"Place 1 Crisis token in Doctor Octopus'\nLocation. Then, deal 1 damage to each\nHero in all Locations with any Crisis tokens.",
	"Give 1 Crisis token to each Hero\nin Mysterio's Location.",
	"Deal 2 damage to the first lone Hero, going\nclockwise from Kraven's Location. If there are no\nlone Heroes, add 2 Civilians to Kraven's Location instead.",
	"Sandman gains 1 Health\n(may go above his starting value).\nDeal 1 damage to each Hero in his Location.",
	"Deal 1 damage to each Hero in\nboth Locations adjacent to Electro.",
	"If there are any Civilian / Thug tokens in Vulture's\nLocation, move all of them to his Dashboard."
]
const CROPS := [Rect2(0,0.13,1,0.42), Rect2(0,0.08,1,0.43), Rect2(0,0.095,1,0.46),
	Rect2(0,0.025,1,0.41),Rect2(0,0.14,1,0.43),Rect2(0,0.12,1,0.57)]
var sectors := {}
var hp := {}
var highlights := {}
var storage: Label3D
var _body := HudSkin.count_font
var _bold := TableStyle._font("OpenSans-ExtraBold")


func build(game: GameController, print_only := false) -> void:
	name = "Sinister_Six_Dashboard"
	_hex(load(game.villain.dashboard))
	_center_print()
	for m in game.six.members.values():
		_sector(m, print_only)
	if not print_only:
		refresh(game)


func _hex(scan: Texture2D) -> void:
	var shape := PackedVector2Array()
	for i in 6:
		shape.append(Vector2.RIGHT.rotated(i * TAU / 6) * 497.0)
	var base := _face(self, shape, -0.035, Color.WHITE, scan)
	base.name = "DieCut"
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := Vector3(shape[i].x*U,-0.035,shape[i].y*U)
		var b := Vector3(shape[(i+1)%6].x*U,-0.035,shape[(i+1)%6].y*U)
		for point in [b,a,a+Vector3.DOWN*0.215,a+Vector3.DOWN*0.215,b+Vector3.DOWN*0.215,b]:
			wall.set_normal((b-a).cross(Vector3.UP).normalized())
			wall.add_vertex(point)
	wall.commit(base.mesh)
	base.mesh.surface_set_material(1,BoardMesh.ink(Color("#2e3442")))
	_face(self,shape,-0.251,Color("#060c1b")).scale = Vector3(1.025,1,1.025)


## Draw a convex printed polygon in tabletop coordinates. Artwork can use
## its own atlas coordinates instead of a copy of the dashboard pixels.
func _face(parent: Node3D, points: PackedVector2Array, y: float, tint: Color,
		art: Texture2D = null, uv: PackedVector2Array = [], dots := false) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,points.size()-1):
		for n in [0,i,i+1]:
			var p := points[n]
			surface.set_normal(Vector3.UP)
			surface.set_uv(uv[n] if not uv.is_empty() else p/1000.0 + Vector2.ONE*0.5)
			surface.add_vertex(Vector3(p.x*U,y,p.y*U))
	var piece := MeshInstance3D.new()
	piece.mesh = surface.commit()
	if dots:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/view/board_print.gdshader")
		mat.set_shader_parameter("paper",tint)
		piece.material_override = mat
	else:
		var ink := BoardMesh.ink(tint,art)
		ink.cull_mode = BaseMaterial3D.CULL_DISABLED
		piece.set_surface_override_material(0, ink)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece


func _type(parent: Node3D, text: String, x: float, z: float, height: float, width: float, bold := false) -> Label3D:
	var l := BoardMesh.label(parent,text,Vector3(x*U,0.016,z*U),height*U,width*U,DARK)
	l.font = _bold if bold else _body
	l.font_size = 88
	l.line_spacing = -6
	var longest := 1.0
	for line in text.split("\n"):
		longest = maxf(longest,l.font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,88).x)
	l.pixel_size = height * U / l.font.get_height(88)
	l.scale = Vector3(minf(1.0,width*U/(longest*l.pixel_size)),1,1)
	return l


func _center_print() -> void:
	_face(self,[Vector2(-172,0),Vector2(-86,-149),Vector2(86,-149),Vector2(172,0),
		Vector2(86,149),Vector2(-86,149)],-0.029,DARK)
	_face(self,[Vector2(-80,-144),Vector2(80,-144),Vector2(124,-66),Vector2(-124,-66)],-0.022,Color("#ffb44d"),null,[],true)
	_face(self,[Vector2(-126,-63),Vector2(126,-63),Vector2(161,-3),Vector2(-161,-3)],-0.022,AGENT,null,[],true)
	_type(self,"OVERFLOW",0,-126,19,136,true)
	_type(self,"If 1 or more Civilians / Thugs can't be\nadded to a Location, draw another Master\nPlan card and add it facedown in the Storyline.",0,-91,15,197)
	_type(self,"SPECIAL RULES",0,-47,18,172,true)
	_type(self,"When a Hero is KO'd, no BAM! effect is activated.\nInstead, add 1 Master Plan card facedown in the Storyline.",0,-20,15,267)
	_face(self,[Vector2(-161,1),Vector2(-2,1),Vector2(-2,140),Vector2(-80,140)],-0.022,Color("#e069af"),null,[],true)
	_face(self,[Vector2(2,1),Vector2(161,1),Vector2(80,140),Vector2(2,140)],-0.022,Color("#abe055"),null,[],true)
	var left := ["Mysterio: Heroes with any","Crisis tokens must play","their Hero card randomly","on their turn. Then, they","discard 1 Crisis token."]
	var right := ["Vulture: When he would take","damage, if he has any Civilian /","Thug tokens, ignore any","damage he would take","this turn and move","those tokens to","his Location."]
	for side in [-1,1]:
		var lines := left if side < 0 else right
		for i in lines.size():
			var w := 135.0 - i*8.6
			_type(self,lines[i],side*(w/2+9),16+i*15,14.7,w)
	storage = _type(self,"",47,123,15,69,true)


func _health_key(root: Node3D) -> void:
	for j in 3:
		var x := -166.0 + j*55
		var amount := str(j+2)
		_type(root,amount,x,352,17,10,true)
		var head := PackedVector2Array()
		for i in 12:
			head.append(Vector2(x+10.5,348)+Vector2.RIGHT.rotated(TAU*i/12.0)*4.5)
		_face(root,head,0.004,DARK)
		_face(root,[Vector2(x+4,355),Vector2(x+8,351),Vector2(x+13,351),Vector2(x+17,355),
			Vector2(x+17,357),Vector2(x+4,357)],0.004,DARK)
		_type(root,":",x+20,351,18,6,true)
		_face(root,[Vector2(x+25,345),Vector2(x+29,341),Vector2(x+43,341),Vector2(x+43,355),
			Vector2(x+39,359),Vector2(x+25,359)],0.005,DARK)
		_type(root,amount,x+34,350,15,12,true).modulate = Color.WHITE


func _sector(m: SixEncounter.Member, print_only: bool) -> void:
	var root := Node3D.new()
	add_child(root)
	root.name = m.name
	root.rotation.y = -m.index * TAU/6
	sectors[m.id] = root
	_face(root,[Vector2(-87,149),Vector2(87,149),Vector2(181,313),Vector2(-181,313)],-0.025,DARK)
	var art := TableStyle.portrait(m.id)
	var crop: Rect2 = CROPS[m.index]
	# The central band uses a constant texel scale down the entire face.
	# Only the outer edges of the background widen with the sector.
	var top := [-85,-82,52,85]
	var bottom := [-142,-82,52,142]
	var uv := [0.0,0.059,0.854,1.0]
	for k in 3:
		var u: float = uv[k]
		var v: float = uv[k+1]
		_face(root,[Vector2(top[k],151),Vector2(top[k+1],151),Vector2(bottom[k+1],249),Vector2(bottom[k],249)],
			-0.018,Color.WHITE,art,[Vector2(u,crop.position.y),Vector2(v,crop.position.y),Vector2(v,crop.end.y),Vector2(u,crop.end.y)])
	_face(root,[Vector2(13,225),Vector2(130,225),Vector2(144,251),Vector2(6,251),Vector2(6,233)],-0.011,DARK)
	_face(root,[Vector2(14,227),Vector2(129,227),Vector2(141,249),Vector2(8,249),Vector2(8,234)],-0.006,m.color)
	_type(root,m.name.to_upper(),72,238,19,114,true)
	_face(root,[Vector2(-143,252),Vector2(143,252),Vector2(180,316),Vector2(-180,316)],-0.015,m.color,null,[],true)
	BoardMesh.decal(root,Vector2(67,48)*U,Vector3(-116*U,0.01,278*U),preload("res://assets/textures/tokens/bam.svg"))
	_type(root,FACE[m.index],34,278,17,222)
	_face(root,[Vector2(-179,319),Vector2(-168,305),Vector2(168,305),Vector2(179,319),
		Vector2(179,432),Vector2(-179,432)],-0.008,DARK)
	_face(root,[Vector2(-176,319),Vector2(-166,308),Vector2(166,308),Vector2(176,319),
		Vector2(176,432),Vector2(-176,432)],-0.003,AGENT,null,[],true)
	_health_key(root)
	_face(root,[Vector2(-176,363),Vector2(160,363),Vector2(172,375),Vector2(172,402),Vector2(-176,402)],0.002,DARK)
	_face(root,[Vector2(-175,365),Vector2(159,365),Vector2(170,376),Vector2(170,400),Vector2(-175,400)],0.006,m.color)
	_type(root,m.name.to_upper()+" IS NOW VULNERABLE TO DAMAGE",-3,383,19,331,true)
	if print_only:
		return
	var heart := BoardMesh.decal(root,Vector2.ONE*0.54,Vector3(-210*U,0.03,384*U),preload("res://assets/textures/tokens/life.svg"))
	heart.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var value := _type(root,"00",-220,368,32,49,true)
	value.position.y = 0.055
	value.outline_size = 24
	value.modulate = Color.WHITE
	value.outline_modulate = DARK
	hp[m.id] = value
	var card := Node3D.new()
	card.position = Vector3(0,0.068,435*U)
	root.add_child(card)
	cards[m.id] = card
	var width := 350*U
	var depth := width*0.708
	BoardMesh.plate(card,Vector3(width,0.055,depth),Vector3.ZERO,0.055,Color.WHITE,load(m.art))
	BoardMesh.contact(card,Vector2(width,depth),Vector3(0.026,-0.034,0.03),0.065,0.14,0.79)
	var halo := BoardMesh.glow(card,Vector2(width,depth),Vector3(0,0.04,0),0.055,0.029,0.14)
	halo.material_override.set_shader_parameter("tint",TableStyle.GOLD)
	highlights[m.id] = halo
	slots[m.id] = []
	for j in 3:
		var stamp := BoardMesh.decal(card,Vector2(0.92,0.82),Vector3((j-1)*width*0.318,0.054,depth*0.25),ActionArt.ICONS[m.symbols[j]])
		slots[m.id].append(stamp)


func refresh(g: GameController) -> void:
	for m in g.six.members.values():
		hp[m.id].text = str(m.health)
		cards[m.id].visible = m.health > 0 and not m.vulnerable()
		highlights[m.id].visible = g.active_hero().location == m.location and g.phase == GameController.Phase.HERO_ACTIONS
		for j in 3:
			slots[m.id][j].visible = m.covered[j]
	storage.text = "+%d" % g.six.reserve.size() if not g.six.reserve.is_empty() else ""


func target(id: String) -> Vector3:
	return sectors[id].to_global(Vector3(0,0.041,3.20))


func place(board: BoardView, animate: bool, moving_id := "", transit := -1) -> void:
	var game := board.game
	var groups := {}
	for m in game.six.members.values():
		var p: Puck = board.six_pucks[m.id]
		p.face_yaw(board._figure_yaw)
		if m.health <= 0:
			p.scale = Vector3.ONE*0.53
			p.move_to(board.to_local(target(m.id)),animate)
			p.set_active(false)
			continue
		var index: int = transit if m.id == moving_id and transit >= 0 else m.location
		if not groups.has(index):
			groups[index] = []
		groups[index].append(m)
	for index in groups:
		var group: Array = groups[index]
		var step := minf(1.34,4.52/group.size())
		for j in group.size():
			var m: SixEncounter.Member = group[j]
			var p: Puck = board.six_pucks[m.id]
			var off := Vector3((j-(group.size()-1)*0.5)*step,0.022,2.38)
			p.scale = Vector3.ONE*(step/1.64)
			p.move_to(board.location_position(index)+off,animate)
			p.set_active(game.six.acting == m.id)
