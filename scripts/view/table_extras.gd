extends Node3D
## Shared team actions and the optional overflow card, between the locations.
## Rebuild only when a marker changes, including when a turn is undone.
const Markers := preload("res://scripts/view/challenge_markers.gd")
const BOMB := Vector3(-2.5, 0.15, 1.2)
const TEAM := "fantastic_four"
var _last: Array = []


func sync(g: GameController) -> void:
	var limit := g.challenges.takeover_limit
	var tokens: Array = g.team_cards.get(TEAM, [])
	var excess := g.challenges.excess
	var state := [g.team_cards.has(TEAM), tokens, limit, excess, g.hunting()]
	if state == _last:
		return
	_last = state.duplicate(true)
	for node in get_children():
		remove_child(node)
		node.queue_free()
	if g.team_cards.has(TEAM):
		_team(tokens)
	if limit > 0:
		_takeover(limit, excess, g.hunting())


## Bomb tokens lie at the left edge of their location until they go off.
func bombs(g: GameController, tiles: Array) -> void:
	for i in tiles.size():
		var count: int = g.locations[i].bombs
		if count > 0 or tiles[i].has_node("Bomb"):
			Markers._marker(tiles[i], "Bomb", BOMB, 1.12, "bomb" if count > 0 else "", "×%d" % count if count > 1 else "")


func _team(tokens: Array) -> void:
	var at := Vector3(0, -0.13, -3.82)
	var plate := BoardMesh.plate(self, Vector3(2.74, 0.06, 1.94), at, 0.09, Color.WHITE,
		load("res://assets/textures/teams/fantastic_four.png"))
	plate.name = "FantasticFour"
	var cols := mini(4, tokens.size())
	for i in tokens.size():
		var count := mini(cols, tokens.size() - (i / cols) * cols)
		var x := (i % cols - (count - 1) * 0.5) * 0.44
		var z := 0.41 - (i / cols) * 0.44
		BoardMesh.decal(plate, Vector2.ONE * 0.43, Vector3(x, 0.05, z), ActionArt.ICONS[tokens[i]])


func _takeover(limit: int, excess: Array, hunting: bool) -> void:
	# The uploads show the rule on the left and the playable card on the right.
	var brutal := limit == 6
	var file := "brutal_takeover" if brutal else "takeover"
	var crop := Rect2(0.535, 0.13, 0.371, 0.715) if brutal else Rect2(0.54, 0.145, 0.37, 0.714)
	var at := Vector3(0, -0.13, 6.46)
	if hunting:
		at = Vector3(5.89, -0.13, 0)
	var plate := BoardMesh.plate(self, Vector3(2.13, 0.06, 2.98), at, 0.09, Color.WHITE,
		load("res://assets/textures/challenges/%s.jpg" % file), crop)
	plate.name = "Takeover"
	var cols := limit / 3
	for i in excess.size():
		var x := (i % cols - (cols - 1) * 0.5) * (0.77 if brutal else 0.62)
		var z := (i / cols) * 0.706 - 0.57
		BoardMesh.decal(plate, Vector2.ONE * 0.55, Vector3(x, 0.05, z), LocationView.TOKENS[excess[i]])
