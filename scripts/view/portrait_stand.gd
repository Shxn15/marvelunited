extends RefCounted
## Physical stand-in for actors without a miniature. The print and its frame
## share a tilt and cut corners. The round foot stays flat against the board.
const INK := Color("#071326")
const STEEL := Color("#617994")
const LIGHT := Color("#dff6ff")


static func make(portrait: Texture2D, color: Color, enemy: bool) -> Node3D:
	var stand := Node3D.new()
	stand.name = "PortraitStand"
	var frame := Node3D.new()
	frame.name = "Bezel"
	stand.add_child(frame)
	frame.rotation_degrees.x = 72.0
	frame.position = Vector3(0, 1.04, -0.07)
	var accent := Color("#fa3a55") if enemy else color.lightened(0.13)
	var rim := Color("#ff9981") if enemy else Color("#81e2ff")
	# Layered, die-cut dark shell with an inset colour rail and white keyline.
	BoardMesh.plate(frame, Vector3(1.51, 0.12, 2.00), Vector3.ZERO, 0.19, INK)
	BoardMesh.plate(frame, Vector3(1.45, 0.024, 1.94), Vector3(0, 0.066, 0), 0.17, accent)
	BoardMesh.plate(frame, Vector3(1.38, 0.017, 1.87), Vector3(0, 0.084, 0), 0.145, LIGHT)
	var size := Vector2(1.33, 1.82)
	var ratio := size.aspect() / portrait.get_size().aspect()
	var crop := Vector2(minf(1, ratio), minf(1, 1.0 / ratio))
	var uv := Rect2((Vector2.ONE - crop) * Vector2(0.5, 0.18), crop)
	var front := BoardMesh.plate(frame, Vector3(size.x, 0.006, size.y), Vector3(0, 0.098, 0),
		0.126, Color.WHITE, portrait, uv)
	front.name = "Portrait"
	# Back plate is also closed when the figure is knocked out or rotated.
	var back := BoardMesh.plate(frame, Vector3(1.47, 0.018, 1.96), Vector3(0, -0.064, 0), 0.17, accent.darkened(0.33))
	back.rotation_degrees.x = 180
	var clip := BoardMesh.plate(frame, Vector3(0.83, 0.095, 0.22), Vector3(0, 0.122, 0.91), 0.063, INK)
	clip.name = "CardClip"
	BoardMesh.plate(frame, Vector3(0.67, 0.018, 0.116), Vector3(0, 0.175, 0.91), 0.038, STEEL)
	for i in 3:
		var stripe := BoardMesh.plate(frame, Vector3(0.105, 0.012, 0.114),
			Vector3((i - 1) * 0.16, 0.19, 0.91), 0.013, rim)
		stripe.rotation_degrees.y = -19
	BoardMesh.disc(stand, 0.64, 0.066, 0.033, INK)
	BoardMesh.disc(stand, 0.595, 0.028, 0.078, rim)
	BoardMesh.disc(stand, 0.552, 0.040, 0.111, accent.darkened(0.48))
	BoardMesh.plate(stand, Vector3(0.85, 0.14, 0.33), Vector3(0, 0.17, 0.22), 0.08, INK)
	return stand
