class_name MissionDashboard
extends Node3D
## Die Missionen haben feste Ablageplätze. Die Belohnungen darüber werden
## unabhängig von der Reihenfolge der Karten von links nach rechts aktiv.

const TOKENS := {
	Sym.THUG: preload("res://assets/textures/tokens/thug.svg"),
	Sym.CIVILIAN: preload("res://assets/textures/tokens/civilian.svg"),
	"threat": preload("res://assets/textures/tokens/threat.svg"),
	"cerebro": preload("res://assets/textures/tokens/cerebro.svg"),
	"train_hope": preload("res://assets/textures/actions/attack.svg"),
}
## Missions whose slots take a pair of markers: the second marker, left of the first.
const PARTNERS := {"train_hope": preload("res://assets/textures/actions/move.svg")}
const ORDER := [Sym.THUG, Sym.CIVILIAN, "threat"]
const TITLES := ["HANDLANGER", "ZIVILISTEN", "BEDROHUNGEN"]
## Missions that take another mission's place (Magneto: Use Cerebro replaces the rescue;
## Phoenix Five: Train Hope replaces the thugs).
const STAND_IN := {"cerebro": Sym.CIVILIAN, "train_hope": Sym.THUG}
const STAND_IN_TITLES := {"cerebro": "CEREBRO", "train_hope": "HOPE TRAINIEREN"}
## Mission card print, where it differs from the counter's name.
const PRINTS := {"train_hope": Sym.THUG}
const REWARDS := ["Schurke zieht nach je 2\nHeldenkarten", "Helden können den\nSchurken angreifen", "Alle Helden ziehen\n1 Karte"]
const PRINT := Color(1, 1, 1, 0.22)
const CARD_SIZE := Vector3(2.42,0.072,3.23)
const CARD_CUT := 0.09
var cards := {}
var slots := {}
var health: Label3D
var rewards: Array[Label3D] = []
const INSERT_SIZE := Vector2(7.46,3.28)
var insert: MeshInstance3D
var scenario_token: MeshInstance3D
var scenario_count: Label3D
var plot_cube: MeshInstance3D
var plot_positions: Array[Vector3] = []


func build(game: GameController) -> void:
	var life_at := _build_villain(game)
	_build_plot(game.villain)
	_build_life(game, life_at)
	_build_missions(game)
	refresh(game)


## The base and the villain's dashboard on it. Returns the middle of the heart box.
func _build_villain(game: GameController) -> Vector3:
	BoardMesh.contact(self, Vector2(8.6,6.20), Vector3(0,-0.245,0.12), 0.65,0.32,0.9)
	BoardMesh.shade(self, Vector2(8.6,6.2))
	var frame := BoardMesh.plate(self,Vector3(8.64,0.14,6.04),Vector3(0,-0.13,0),0.50,
		Color.WHITE,preload("res://assets/textures/dashboard/frame.svg"))
	frame.get_surface_override_material(0).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	if game.gauntlet.enabled:
		var tint := Color("#ffcd78") if game.gauntlet.finale else Color("#aeaeb9")
		frame.get_surface_override_material(0).albedo_color = tint
	var v := game.villain
	if not game.score.is_empty():
		insert = preload("res://scripts/view/deadpool/score_dashboard.gd").build(self, load(v.dashboard))
	elif not v.dashboard.is_empty() and ResourceLoader.exists(v.dashboard):
		insert = BoardMesh.plate(self,Vector3(INSERT_SIZE.x,0.08,INSERT_SIZE.y),Vector3(0,-0.01,-1.47),
			0.07,Color.WHITE,load(v.dashboard))
	else:
		BoardMesh.label(self, v.name.to_upper(), Vector3(0,0,-1.6), 0.85,6.0,Color.WHITE)
	return Vector3(-3.16,0.07,-0.35)


func _build_life(game: GameController, at: Vector3) -> void:
	var v := game.villain
	var life := BoardMesh.decal(self,Vector2(0.86,0.86),at,
		preload("res://assets/textures/tokens/life.svg"))
	life.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	health = BoardMesh.label(self, "11", at + Vector3(-0.28,0.035,-0.28),0.48,0.65,Color.WHITE)
	health.outline_size = 20
	health.outline_modulate = TableStyle.INK
	if v.invulnerable or game.riders:
		life.hide()
		health.hide()
	var counter := v.behaviour.dashboard_counter(game)
	if not counter.is_empty():
		var token: String = counter.token
		var art: Texture2D = TOKENS[token] if TOKENS.has(token) else load(token)
		scenario_token = BoardMesh.decal(self,Vector2.ONE*0.68,Vector3(-2.10,0.10,-0.43),art)
		scenario_count = BoardMesh.label(scenario_token,"",Vector3(0.42,0.05,0.1),0.38,0.74,Color.WHITE)
		scenario_count.outline_size = 18
		scenario_count.outline_modulate = TableStyle.INK


func _build_missions(game: GameController) -> void:
	var v := game.villain
	for col in ORDER.size():
		var x := (col-1)*2.5
		var reward: String = REWARDS[col]
		if col == 2 and game.challenges.plan_b:
			reward = "PLAN B\nSofortiger Sieg"
		if col == 1 and v.invulnerable:
			reward = "Obersten Masterplan\nentfernen"
		if col == 2 and v.missions_win:
			reward = "Alle Missionen\nSofortiger Sieg"
		var special := v.behaviour.reward_override(game, col + 1)
		if not special.is_empty():
			reward = special.replace(" steht ", " steht\n").replace(" ist ", "\nist ").replace(" Missionen", "\nMissionen")
		rewards.append(BoardMesh.label(self,reward,Vector3(x,-0.035,0.68),0.225,2.02,TableStyle.INK))
		BoardMesh.plate(self,Vector3(1.95,0.02,0.78),Vector3(x,-0.035,2.1),0.09,Color("#279556"))
		BoardMesh.label(self,"ERFÜLLT",Vector3(x,0,2.1),0.39,1.8,Color.WHITE)
	for m in game.missions:
		if m.counter in ORDER or STAND_IN.has(m.counter):
			_build_mission(m)


func _build_mission(m: Dictionary) -> void:
	var col := ORDER.find(STAND_IN.get(m.counter, m.counter))
	var card := Node3D.new()
	add_child(card)
	card.position = Vector3((col-1)*2.50,0.02,2.67)
	cards[m.counter] = card
	BoardMesh.contact(card,Vector2(2.42,3.21),Vector3(0.02,-0.075,0.07),0.08,0.12,0.75)
	if m.slots in [6, 12]:
		_plan_b(card, m)
		return
	BoardMesh.plate(card,CARD_SIZE,Vector3.ZERO,CARD_CUT,Color.WHITE,
		load("res://assets/textures/dashboard/%s.svg" % PRINTS.get(m.counter, m.counter)))
	BoardMesh.label(card,STAND_IN_TITLES.get(m.counter, TITLES[col]),Vector3(0,0.052,-0.88),0.31,1.97,TableStyle.INK)
	if PARTNERS.has(m.counter):
		slots[m.counter] = _pairs(card, m)
		return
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


## One row per slot with two markers; the second hangs on the first (see stamp()).
func _pairs(card: Node3D, m: Dictionary) -> Array:
	var markers := []
	var side := 0.60
	for i in m.slots:
		var z: float = -0.33 + i * 0.66
		var pair := []
		for x: float in [0.36, -0.36]:
			var at := Vector3(x, 0.055, z)
			BoardMesh.plate(card, Vector3(side,0.012,side), at, 0.065, Color("#fffdf8"))
			pair.append(BoardMesh.decal(card, Vector2.ONE * side * 0.92, at + Vector3.UP * 0.02,
				TOKENS[m.counter] if x > 0 else PARTNERS[m.counter]))
		pair[0].set_meta("partner", pair[1])
		markers.append(pair[0])
	return markers


## Shows a slot of a mission as filled or as print only.
func stamp(marker: MeshInstance3D, filled: bool) -> void:
	marker.material_override.albedo_color = Color.WHITE if filled else PRINT
	if marker.has_meta("partner"):
		stamp(marker.get_meta("partner"), filled)


func _plan_b(card: Node3D, m: Dictionary) -> void:
	var print_art := load("res://assets/textures/challenges/plan_b_%s.webp" % m.counter) as Texture2D
	BoardMesh.plate(card, CARD_SIZE, Vector3.ZERO, CARD_CUT, Color.WHITE, print_art)
	var markers := []
	var columns := 2 if m.slots == 6 else 3
	var side := 0.81 if columns == 2 else 0.57
	for i in m.slots:
		var row := floori(float(i)/columns)
		var x: float = (i % columns - (columns - 1) * 0.5) * (0.95 if columns == 2 else 0.67)
		var y := (0.27 + row * 0.27) if columns == 2 else (0.245 + row * 0.196)
		var at := Vector3(x, 0.07, (y - 0.5) * CARD_SIZE.z)
		markers.append(BoardMesh.decal(card, Vector2.ONE * side, at, TOKENS[m.counter]))
	slots[m.counter] = markers


func refresh(game: GameController) -> void:
	health.text = str(game.villain.health)
	if not game.score.is_empty():
		insert.get_node("Total").text = str(game.points())
	if scenario_token:
		var count := int(game.villain.behaviour.dashboard_counter(game).get("count", 0))
		scenario_token.visible = count > 0
		scenario_count.text = "×%d" % count
	set_plot(game.villain.plot_value)
	for i in rewards.size():
		rewards[i].modulate = Color("#008045") if i < game.missions_completed else TableStyle.INK
	for m in game.missions:
		if not cards.has(m.counter):
			continue
		cards[m.counter].visible = not m.complete
		for i in m.slots:
			stamp(slots[m.counter][i], i < m.progress)
			if m.counter == Sym.THUG:
				slots[m.counter][i].material_override.albedo_texture = LocationView.TOKENS[Sym.DOOMBOT if i in m.get("bots", []) else Sym.THUG]


func _build_plot(v: VillainState) -> void:
	if v.plot_track.is_empty() or insert == null:
		return
	var track := v.plot_track
	var artwork: Texture2D = insert.get_surface_override_material(0).albedo_texture
	var pixel_scale := INSERT_SIZE / artwork.get_size()
	for value in v.plot_max + 1:
		var point := Vector2(track.origin[0], track.origin[1])
		if value > 0:
			var col := (value - 1) % int(track.columns)
			var row := floori(float(value - 1) / int(track.columns))
			point = Vector2(track.first[0]+col*track.step[0],track.first[1]+row*track.step[1])
		var pos := point * pixel_scale - INSERT_SIZE * 0.5
		plot_positions.append(Vector3(pos.x,0.231,pos.y))
	_make_cube()


func _make_cube() -> void:
	plot_cube = MeshInstance3D.new()
	plot_cube.name = "PlotCube"
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.38
	plot_cube.mesh = cube
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view/plot_cube.gdshader")
	plot_cube.material_override = material
	plot_cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	insert.add_child(plot_cube)
	BoardMesh.contact(plot_cube,Vector2(0.39,0.39),Vector3(0.02,-0.185,0.025),0.025,0.055,0.45)


func set_plot(value: int) -> void:
	if plot_cube:
		plot_cube.position = plot_positions[clampi(value, 0, plot_positions.size()-1)]
