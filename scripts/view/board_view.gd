class_name BoardView
extends Node3D
## Baut das 3D-Spielbrett (Orte im Ring, Pucks, Kamera, Licht) und synchronisiert es
## mit dem GameController. Enthaelt keine Spielregeln.

signal location_clicked(index: int)
signal location_hovered(index: int)

const PUCK_SCENE := preload("res://scenes/puck.tscn")
const RING_RADIUS := 5.6

var game: GameController
var location_views: Array = []
var hero_pucks: Array = []
var villain_puck: Puck
var camera: Camera3D
var _initialized := false


func setup(p_game: GameController) -> void:
	game = p_game
	_build_environment()
	var n := game.locations.size()
	for i in n:
		var lv := LocationView.new()
		add_child(lv)
		lv.position = location_position(i)
		lv.build(game.locations[i])
		lv.clicked.connect(func(idx): location_clicked.emit(idx))
		lv.hovered.connect(func(idx): location_hovered.emit(idx))
		location_views.append(lv)
	for h in game.heroes:
		var p: Puck = PUCK_SCENE.instantiate()
		add_child(p)
		p.configure(h.name, h.color, h.model, h.texture)
		hero_pucks.append(p)
	villain_puck = PUCK_SCENE.instantiate()
	add_child(villain_puck)
	villain_puck.configure(game.villain.name, game.villain.color, game.villain.model, game.villain.texture)


## Position eines Ortes: Index steigt im Uhrzeigersinn (von oben gesehen).
func location_position(i: int) -> Vector3:
	var a := TAU * float(i) / float(game.locations.size())
	return Vector3(sin(a) * RING_RADIUS, 0, -cos(a) * RING_RADIUS)


func _build_environment() -> void:
	camera = Camera3D.new()
	camera.fov = 42
	add_child(camera)
	camera.position = Vector3(0, 19.5, 10.5)
	camera.look_at(Vector3(0, 0, 0.6), Vector3.UP)
	camera.h_offset = 0.9
	camera.v_offset = -1.1
	camera.current = true

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#141a26")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#8090b0")
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)

	# Tisch / Mitte
	var table := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = RING_RADIUS + 3.2
	cyl.bottom_radius = RING_RADIUS + 3.2
	cyl.height = 0.1
	cyl.radial_segments = 64
	table.mesh = cyl
	table.position.y = -0.2
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color("#222a3a")
	table.material_override = tm
	add_child(table)

	# Pfeil-Hinweis fuer Uhrzeigersinn in der Mitte
	var hint := Label3D.new()
	hint.text = "Schurke bewegt sich\nim Uhrzeigersinn  >"
	hint.font_size = 40
	hint.pixel_size = 0.006
	hint.rotation_degrees = Vector3(-90, 0, 0)
	hint.modulate = Color(1, 1, 1, 0.35)
	add_child(hint)


func sync(animate := true) -> void:
	if game == null:
		return
	var anim := animate and _initialized
	for i in location_views.size():
		location_views[i].refresh(game.locations[i])
	var move_targets: Array = []
	for a in game.get_actions():
		if a["kind"] == "move":
			move_targets.append(int(a["to"]))
	if game.pending.get("kind", "") == "location":
		for o in game.pending["options"]:
			move_targets.append(int(o["value"]))
	for i in location_views.size():
		location_views[i].set_highlight(move_targets.has(i))

	# Helden an einem Ort nebeneinander platzieren
	var per_loc := {}
	for h in game.heroes:
		var list: Array = per_loc.get(h.location, [])
		list.append(h)
		per_loc[h.location] = list
	for h in game.heroes:
		var list: Array = per_loc[h.location]
		var slot := list.find(h)
		var offset := Vector3(-1.35 + slot * 0.9, 0, 0.05)
		var p: Puck = hero_pucks[h.index]
		p.move_to(location_position(h.location) + offset, anim)
		p.set_ko(h.ko)
		p.set_active(not game.game_over and h == game.active_hero())
	villain_puck.move_to(location_position(game.villain.location) + Vector3(1.35, 0, 0.05), anim)
	_initialized = true
