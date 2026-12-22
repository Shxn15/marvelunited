class_name ThreatTear
extends Node3D
## WIP "Besiegte Bedrohungen zerreißen": the beaten card takes the blow, tears in two and
## both halves whirl off the table; pieces that lay on it jump off. Pure decoration on its
## own clock: the rules and the next step never wait for it, so the turn does not get longer.

static var studio_profile := preload("res://design/studio.tres")
const PAPER := Color("#f4f1e4")
const BACK := Color("#22324c")
## Parts of the whole time: the card holds the blow, then opens along the tear, then flies.
const HOLD := 0.10
const OPEN := 0.36
const POINTS := 11
const CUT := 0.075
const THICK := 0.05
## Middle of a half, seen from the middle of the card: it whirls around this point.
const MID := 1.06

var _halves: Array[Node3D] = []
## The pieces of the symbols, and where each of them lay.
var _loose: Array[Node3D] = []
var _lay: Array[Transform3D] = []
var _way := Vector3.RIGHT
var _age := 0.0


## Hides the card of `tile` and leaves its two halves in its place.
static func play(board: BoardView, tile: LocationView) -> ThreatTear:
	var card := tile.threat_card
	var tear := ThreatTear.new()
	board.add_child(tear)
	tear.global_transform = card.global_transform
	var out := Vector3(card.global_position.x, 0.0, card.global_position.z)
	tear._way = out.normalized() if out.length() > 0.5 else Vector3.BACK
	var ink := card.get_surface_override_material(0) as StandardMaterial3D
	var line := _jagged(tile.index)
	for side: int in [-1, 1]:
		var half := _half(line, side, ink)
		tear.add_child(half)
		tear._halves.append(half)
	for part: Node in card.get_children():
		if not part is Node3D:
			continue
		if tile.has_pieces() and part in tile._stamps:
			if part.visible:
				var piece := part.duplicate() as Node3D
				tear.add_child(piece)
				tear._loose.append(piece)
				tear._lay.append(piece.transform)
			continue
		# Symbols and the life marker go with their half; long texts are printed across both.
		var sits: bool = part is MeshInstance3D and part.material_override is StandardMaterial3D
		if part.visible and (sits or part is Label3D and absf(part.position.x) > 0.1):
			var side := 0 if part.position.x < 0.0 else 1
			var copy := part.duplicate() as Node3D
			tear._halves[side].add_child(copy)
			copy.position.x -= MID * (side * 2 - 1)
	tear._pose(0.0)
	card.hide()
	return tear


## The tear from the upper to the lower edge of the card, a little different per location.
static func _jagged(variant: int) -> PackedVector2Array:
	var line := PackedVector2Array()
	var h := LocationView.THREAT_SIZE.y * 0.5
	var lean := 0.42 if variant % 2 == 0 else -0.42
	for i in POINTS:
		var u := float(i) / (POINTS - 1)
		var zig := (0.17 if i % 2 == 0 else -0.17) * (0.65 + 0.5 * absf(sin(i * 5.3 + variant)))
		line.append(Vector2(lerpf(lean, -lean, u) + zig + 0.14 * sin(i * 2.1 + variant * 1.7), lerpf(-h, h, u)))
	return line


static func _half(line: PackedVector2Array, side: int, ink: StandardMaterial3D) -> MeshInstance3D:
	var size := LocationView.THREAT_SIZE
	var print_side := SurfaceTool.new()
	var paper := SurfaceTool.new()
	var under := SurfaceTool.new()
	for tool: SurfaceTool in [print_side, paper, under]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var rim_a := Vector2(side * _rim(a.y), a.y)
		var rim_b := Vector2(side * _rim(b.y), b.y)
		# White fibres stand out along the tear.
		var fringe := Vector2(-side * (0.055 + 0.03 * sin(i * 3.7)), 0.0)
		_quad(print_side, [rim_a, a, b, rim_b], 0.034, side, size)
		_quad(paper, [a, a + fringe, b + fringe, b], 0.030, side, size)
		_quad(under, [rim_a, a + fringe, b + fringe, rim_b], 0.034 - THICK, side, size, true)
	var mesh := print_side.commit()
	paper.commit(mesh)
	under.commit(mesh)
	var half := MeshInstance3D.new()
	half.mesh = mesh
	half.set_surface_override_material(0, ink)
	half.set_surface_override_material(1, BoardMesh.ink(PAPER))
	half.set_surface_override_material(2, BoardMesh.ink(BACK))
	return half


## Half the width of the card at height `z`: its corners are cut.
static func _rim(z: float) -> float:
	var size := LocationView.THREAT_SIZE * 0.5
	return size.x - maxf(0.0, absf(z) - (size.y - CUT))


static func _quad(tool: SurfaceTool, corners: Array, y: float, side: int, size: Vector2, from_below := false) -> void:
	for n: int in ([0, 1, 2, 0, 2, 3] if (side < 0) != from_below else [0, 2, 1, 0, 3, 2]):
		var p: Vector2 = corners[n]
		tool.set_normal(Vector3.UP)
		tool.set_uv(p / size + Vector2.ONE * 0.5)
		tool.add_vertex(Vector3(p.x - side * MID, y, p.y))


func _process(delta: float) -> void:
	_age += delta
	var t: float = _age / studio_profile.riss_dauer
	if t >= 1.0:
		queue_free()
		return
	_pose(t)


func _pose(t: float) -> void:
	var press := sin(PI * t / HOLD) if t < HOLD else 0.0
	var open := smoothstep(HOLD, OPEN, t)
	var fly := clampf((t - OPEN * 0.8) / (1.0 - OPEN * 0.8), 0.0, 1.0)
	var away := global_basis.inverse() * _way
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var half := _halves[i]
		# Both leave over the nearest edge of the table, fanned out a little.
		var way := away.rotated(Vector3.UP, side * (0.42 if away.z > 0.0 else -0.42))
		half.position = Vector3(side, 0.0, 0.0) * (MID + 0.46 * open) + way * (2.2 * fly + 10.5 * fly * fly) \
			+ Vector3.UP * (0.12 * open + 5.2 * fly - 3.4 * fly * fly - 0.03 * press)
		# Whirling like thrown playing cards: the print stays in sight.
		half.rotation = Vector3(0.5 * sin(PI * fly) * side, -side * (0.2 * open + 4.6 * fly), side * (0.3 * open * (1.0 - fly) - 0.35 * sin(PI * fly)))
		half.scale = Vector3.ONE * (1.0 + 0.035 * press) * (1.0 - 0.4 * smoothstep(0.6, 1.0, fly))
	var jump := clampf((t - HOLD) / (1.0 - HOLD), 0.0, 1.0)
	for i in _loose.size():
		# Thrown up by the blow, each to its own side, turning over on the way.
		var fan := (i - (_loose.size() - 1) * 0.5) * 0.5
		var way := away.rotated(Vector3.UP, -fan if away.z > 0.0 else fan)
		var axis := Vector3(0.9, 0.35 * (1 if i % 2 == 0 else -1), 0.3).normalized()
		_loose[i].transform = _lay[i].translated(way * (5.4 + 0.7 * (i % 2)) * jump + Vector3.UP * (5.6 + 0.8 * ((i + 1) % 2)) * jump * (1.0 - jump * 0.95))
		_loose[i].rotate_object_local(axis, (4.6 + i) * jump)
		_loose[i].scale = Vector3.ONE * (1.0 - 0.55 * smoothstep(0.6, 1.0, jump))
