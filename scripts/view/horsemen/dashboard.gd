extends MissionDashboard
## One tile for the relay. The final battle uses the standard mission tray
## with two differently shaped pieces on the printed Apocalypse track.
const CYAN := Color("#6efff6")
const RED := Color("#ff4f62")
var focus: MeshInstance3D
var seals := []
var escape: MeshInstance3D


func build(game: GameController) -> void:
	if game.riders:
		super.build(game)
		for point in 17:
			var x := 724.0 + point * 54.0 if point < 5 else 344.0 + (point-5) * 54.0
			var z := 297.0 if point < 5 else 351.0
			plot_positions.append(Vector3((x/1000-0.5)*INSERT_SIZE.x - 0.095, 0.136, (z/443-0.5)*INSERT_SIZE.y))
		plot_cube = BoardMesh.plate(insert,Vector3(0.18,0.16,0.25),Vector3.ZERO,0.024,RED)
		escape = BoardMesh.disc(insert,0.111,0.165,0,CYAN)
		refresh(game)
		return
	var art: Texture2D = load(game.villain.dashboard)
	var face := float(art.get_height()) / art.get_width()
	BoardMesh.hex_face(self,face,8.65,-0.165,TableStyle.INK)
	insert = BoardMesh.hex_face(self,face,8.60,-0.035,Color.WHITE,art)
	focus = BoardMesh.glow(self,Vector2(1.47,1.96),Vector3(0,0.035,0.63),0.16,0.032,0.13)
	focus.material_override.set_shader_parameter("tint", Color("#ffe970"))
	for i in 4:
		var x := (i - 1.5) * 1.61
		var seal := BoardMesh.plate(self,Vector3(1.43,0.05,0.44),Vector3(x,0.07,0.65),0.08,TableStyle.INK)
		seal.rotation_degrees.y = -7.0
		BoardMesh.label(seal,"GESCHWÄCHT",Vector3(0,0.04,0),0.23,1.29,CYAN)
		seals.append(seal)
	refresh(game)


func refresh(game: GameController) -> void:
	if game.riders:
		super.refresh(game)
		if escape:
			escape.position = plot_positions[mini(16, game.riders.survival)] + Vector3(0.21,0.006,0)
		return
	focus.visible = not game.prelude.finished
	focus.position.x = (game.prelude.current - 1.5) * 1.61
	for i in seals.size():
		var id: String = game.prelude.stages[i].id
		seals[i].visible = id in game.prelude.defeated or id in game.prelude.succeeded
		if seals[i].visible:
			var stamp: Label3D = seals[i].get_child(0)
			stamp.text = "ENTFESSELT" if id in game.prelude.succeeded else "GESCHWÄCHT"
			stamp.modulate = RED if id in game.prelude.succeeded else CYAN
