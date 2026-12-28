extends Node3D
## Shared team actions and the optional overflow card, between the locations.
## Rebuild only when a marker changes, including when a turn is undone.
const Markers := preload("res://scripts/view/challenge_markers.gd")
const BOMB := Vector3(-2.5, 0.15, 1.2)
const SPIDER_BOT := Vector3(-2.62, 0.15, 0.1)
const SHELTER := Vector3(-0.9, 0.15, 0.32)
const SHELTER_MOST := 6
const STUNNED_CARD := Vector3(1.7, 0.2, 2.0)
const TEAM := "fantastic_four"
var _last: Array = []


func sync(g: GameController) -> void:
	var limit := g.challenges.takeover_limit
	var tokens: Array = g.team_cards.get(TEAM, [])
	var excess := g.challenges.excess
	var missions := g.villain.behaviour.own_missions()
	var state := [g.team_cards.has(TEAM), tokens, limit, excess, g.hunting(), missions]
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
	if not missions.is_empty():
		_missions(missions, Vector3(0, -0.13, -3.9) if not g.team_cards.has(TEAM) else Vector3(0 if limit == 0 else 3.6, -0.13, 6.2))


## Tokens of the cards at the edges of the locations (PlaceTokens), and the markers on the enemies.
## `figures`: enemy -> its pawn.
func pieces(g: GameController, tiles: Array, figures: Dictionary) -> void:
	for i in tiles.size():
		var loc: LocationState = g.locations[i]
		_piece(tiles[i], "Bomb", BOMB, 1.12, "bomb", loc.bombs)
		_piece(tiles[i], "SpiderBot", SPIDER_BOT, 1.0, "spider_bot", loc.spider_bots)
		for n in SHELTER_MOST:
			_piece(tiles[i], "Shelter%d" % n, SHELTER + Vector3(0.62 * n, 0, 0), 0.6, "res://assets/textures/actions/heroic.svg", int(loc.shelter > n))
		_piece(tiles[i], "Stunned", STUNNED_CARD, 0.8, "stunned", int(loc.threat != null and loc.threat in g.stunned))
	for who: Object in figures:
		if figures[who] != null:
			_piece(figures[who], "Stunned", Vector3(-0.54, 0.25, 0.38), 0.64, "stunned", int(who in g.stunned))
			_piece(figures[who], "Target", Vector3(0.54, 0.25, 0.38), 0.64, "target", int(g.target_tokens.get(who, 0)))


static func _piece(on: Node3D, key: String, at: Vector3, size: float, art: String, count: int) -> void:
	if count > 0 or on.has_node(key):
		Markers._marker(on, key, at, size, art if count > 0 else "", "×%d" % count if count > 1 else "")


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


## The missions a villain works on himself: small cards with how much of each is done.
func _missions(missions: Array, at: Vector3) -> void:
	for i in missions.size():
		var one: Dictionary = missions[i]
		var card := BoardMesh.plate(self, Vector3(1.06, 0.06, 1.42), at + Vector3((i - (missions.size() - 1) * 0.5) * 1.14, 0, 0), 0.06,
			Color.WHITE, load("res://assets/textures/dashboard/%s.svg" % one.token))
		card.name = "VillainMission%d" % i
		BoardMesh.decal(card, Vector2.ONE * 0.62, Vector3(0, 0.05, -0.18), MissionDashboard.TOKENS[one.token])
		var label := BoardMesh.label(card, "%d/%d" % [one.progress, one.slots], Vector3(0, 0.05, 0.42), 0.40, 0.95, Color.WHITE)
		label.outline_size = 18
		label.outline_modulate = TableStyle.INK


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
