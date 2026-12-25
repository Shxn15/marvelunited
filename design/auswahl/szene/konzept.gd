extends SceneTree
## Concept art of the selection, drawn with the parts of the game. Not part of the game.
## godot --path . --script res://design/auswahl/szene/konzept.gd -- ruhe|held|alle|gegner|regeln|orte|team2|team4 [hero looked at]
const DIR := "res://design/auswahl/szene/"
const Stage := preload("res://design/hauptmenue/szene/buehne.gd")
const TEAM := ["spider_man", "black_panther", "doctor_strange", "iron_man"]
const BAND := ["wolverine", "thor", "storm", "hulk", "iron_man", "ghost_rider", "gambit", "captain_america", "captain_marvel", "groot"]
const FOES := ["green_goblin", "loki", "venom", "magneto", "hela", "ultron", "doctor_doom", "kingpin", "mysterio", "sinister_six"]
## Where the heroes stand: across, height, foot, in parts of the picture.
const PLACES := {
	2: [[0.185, 0.540, 0.766], [0.430, 0.510, 0.738]],
	3: [[0.145, 0.500, 0.762], [0.338, 0.477, 0.737], [0.523, 0.455, 0.715]],
	4: [[0.122, 0.475, 0.768], [0.292, 0.455, 0.744], [0.455, 0.435, 0.722], [0.612, 0.415, 0.703]]}
## Over a board that is pulled up they are smaller, but stay where they are across the picture:
## their heights and feet.
const ABOVE := [[0.318, 0.374], [0.308, 0.362], [0.298, 0.351], [0.288, 0.341]]
const BOARDS := ["alle", "regeln", "orte"]
const RULES := [["PLAN B", "rocket"], ["GEFÄHRDETE|ORTE", "okoye"], ["GEHEIM-|IDENTITÄT", "ghost_spider"], ["DEADPOOL-|CHAOS", "deadpool_hero"],
	["S.H.I.E.L.D.|SOLO", "nick_fury"], ["SENTINEL", "res://assets/textures/sentinels/back.webp"], ["TAKEOVER", "super_skrull"]]
const LocationPool := preload("res://scripts/core/location_pool.gd")
const LEVELS := ["STANDARD", "MODERAT", "SCHWER", "HEROISCH"]
var ui: Control
var db := ContentDB.new()
var state := "ruhe"
var looked := "iron_man"


func _initialize() -> void: _run.call_deferred()


func _has(id: String) -> Array:
	var sum := {"attack": 0, "move": 0, "heroic": 0, "wild": 0}
	for card: Dictionary in db.heroes[id].deck:
		for s: String in card.get("symbols", []):
			if sum.has(s): sum[s] += int(card.get("count", 1))
	return sum.values()


## BAM!, moves, placings and special effects in the plans of an opponent, as the selection counts them.
func _plans(id: String, team: int) -> Array:
	var sum := [0, 0, 0, 0]
	for card: MasterPlanCard in VillainState.from_dict(db.villains[id], team).deck.cards:
		sum[0] += int(card.bam)
		sum[1] += int(card.move != 0 or not card.movement.is_empty())
		sum[2] += int(not card.spawn.is_empty())
		sum[3] += int(not card.special_text.is_empty() or not card.special_effects.is_empty())
	return sum


func _run() -> void:
	WipSettings.use_defaults()
	db.load_all()
	var args := OS.get_cmdline_user_args()
	state = args[0] if not args.is_empty() else "ruhe"
	if args.size() > 1: looked = args[1]
	var board := state in BOARDS
	var team: int = {"held": 4, "alle": 4, "team2": 2, "team4": 4}.get(state, 3)
	var ghost := state in ["held", "alle"]
	var stage := Stage.new()
	ui = load(DIR + "ui.gd").new()
	stage.hero = ""
	stage.middle = Vector3(0.0, -0.35 if board else 3.55, 4.0)
	stage.city = -0.385 if board else -0.100
	stage.roofs = 0.735
	stage.low = 0.045 if board else 0.0
	stage.foe_at = Vector2(0.835, -0.34) if board else Vector2(0.838, -0.060)
	stage.foe_high = 1.0
	stage.foe_light = 0.30 if board else 0.26 if state == "held" else 1.0
	var spots: Array = PLACES[team]
	if board:
		spots = range(team).map(func(i: int) -> Array: return [PLACES[team][i][0], ABOVE[i][0], ABOVE[i][1]])
	for i in team:
		var place := {"at": spots[i][0], "high": spots[i][1], "foot": spots[i][2], "past": 0.12}
		if i == 3 and ghost:
			stage.open_places = [place.merged({"ghost": looked, "marked": true})]
		else:
			stage.guests.append(place.merged({"id": TEAM[i], "marked": i == 0 and not ghost and state not in ["gegner", "regeln", "orte"]}))
	if state == "gegner":
		stage.foe = "ultron"
		stage.foe_at = Vector2(0.822, -0.095)
		stage.foe_eyes = 0.9
		stage.foe_light = 0.62
		stage.team_light = 0.36
	root.add_child(stage)
	root.add_child(ui)
	ui.shade(0.0, 0.72, 0.40, 0.08 if state in ["held", "gegner"] else 0.60)
	match state:
		"held":
			_head("DEIN TEAM", team)
			ui.calm(Vector2(0.840, 0.605), Vector2(0.190, 0.250), 0.62)
			_look(Vector2(1140, 346), 84, Vector2(1134, 450), 64.0, 306.0)
			_band(BAND, looked)
		"gegner":
			_head("DEIN GEGNER", 0)
			ui.calm(Vector2(0.840, 0.605), Vector2(0.200, 0.260), 0.80)
			_foe()
			_band(FOES, "ultron", ui.CORAL)
		"alle": _everybody()
		"regeln": _rules()
		"orte": _places()
		_:
			_head("DEIN TEAM", team)
			ui.right_text("GREEN GOBLIN", 1548, 586, 66, GlassKit.PAPER, 0, true)
			ui.key("WECHSELN", Rect2(1248, 668, 142, 40), 17, ui.CORAL)
			LobbyKit.key(ui, "STANDARD", Rect2(1404, 668, 142, 40), 17, preload("res://assets/gui/glass/gear.png"))
			_band(BAND)
	if not board:
		for i in team:
			var marked: bool = i == 0 and not ghost and state != "gegner"
			if i == 3 and ghost: continue
			var n: Label = ui.center_text(str(i + 1), spots[i][0] * 1600.0, spots[i][2] * 900.0 - 4.0, 26, ui.GOLD if marked else GlassKit.PAPER, 0, true)
			n.modulate.a = 0.35 if state == "gegner" else 1.0
	await create_timer(1.2).timeout
	for i in 3: await process_frame
	var file := ProjectSettings.globalize_path("user://auswahl_%s.png" % state)
	root.get_texture().get_image().save_png(file)
	print("Bild: ", file)
	quit()


func _head(title: String, team: int) -> void:
	ui.sign_key("back", Rect2(28, 28, 50, 46))
	var l: Label = ui.text(title, Vector2(98, 22), 42, GlassKit.PAPER, 0, 0.0, true)
	if team > 0:
		ui.sizes(Vector2(98 + l.size.x + 26, 29), team)


## The hero looked at: only his name and his symbols.
func _look(name_at: Vector2, fs: int, rows_at: Vector2, high: float, room: float) -> void:
	ui.text(str(db.heroes[looked].name).to_upper(), name_at, fs, GlassKit.PAPER, 0, 436.0, true)
	_signs().rows(rows_at.x, rows_at.y, _has(looked), high, room)


func _signs() -> Control:
	var signs: Control = load(DIR + "zeichen.gd").new()
	ui.add_child(signs)
	return signs


## The opponent in the same way, with his lives for this team.
func _foe() -> void:
	var name_of: Label = ui.text("ULTRON", Vector2(1140, 346), 84, GlassKit.PAPER, 0, 0.0, true)
	ui.picture(load("res://assets/gui/hud/life.png"), Rect2(name_of.position.x + name_of.size.x + 26, 376, 46, 46))
	ui.text(str(int(db.villains.ultron.health["3"])), Vector2(name_of.position.x + name_of.size.x + 80, 366), 48, GlassKit.PAPER, 0, 0.0, true)
	var signs := _signs()
	signs.rows(1134, 450, _plans("ultron", 3), 64.0, 306.0, signs.FOE)


func _band(ids: Array, lit_id := "", light := Color("#80e6ff")) -> void:
	ui.pane(Rect2(12, 726, 1236, 162), light, {"corner": 16.0, "reach": 60.0, "solid": 0.80})
	for i in 3:
		ui.sign_key(["search", "star", "dice"][i], Rect2(28, 740 + i * 46, 52, 40))
	for i in ids.size():
		var lit: bool = ids[i] == lit_id
		var rect := Rect2(94 + i * 105, 740, 97, 134)
		if lit: rect = Rect2(rect.position + Vector2(-8, -32), Vector2(113, 154))
		ui.face(_art(ids[i]), rect, {"lit": lit, "tools": lit, "light": light, "dark": 0.94 if lit_id.is_empty() else 1.0 if lit else 0.58})
	ui.key("", Rect2(1148, 740, 86, 134))
	ui.center_text("ALLE", 1191, 756, 17, GlassKit.SOFT, 1)
	ui.center_text("98" if ids == BAND else "45", 1191, 775, 38, GlassKit.PAPER)
	ui.line([Vector2(1181, 842), Vector2(1191, 832), Vector2(1201, 842)], Color("#d9f1ff"), 3.2)
	if state == "held":
		ui.plate(Rect2(1262, 740, 314, 134))
		var l: Label = ui.text("NOCH 1 HELD", Vector2(1310, 0), 45, GlassKit.SOFT)
		l.position.y = 807 - l.size.y * 0.5 - 1.0
	else:
		ui.go(Rect2(1262, 740, 314, 134), "SPIELEN")


func _art(id: String) -> Texture2D:
	return load(id) if id.begins_with("res://") else TableStyle.portrait(id)


## The glass at the foot, pulled up. Returns where its keys end.
func _board(tabs: Array, chosen: int, from: float) -> float:
	ui.sign_key("back", Rect2(28, 28, 50, 46))
	ui.pane(Rect2(12, 352, 1576, 536), ui.SKY, {"corner": 18.0, "reach": 70.0, "solid": 0.90})
	ui.sign_key("down", Rect2(28, 366, 52, 40))
	var x := from
	for i in tabs.size():
		var l: Label = ui.text(tabs[i], Vector2(x, 371), 21, ui.GOLD if i == chosen else GlassKit.SOFT, 1)
		if i == chosen:
			ui.slant_bar(Vector2(x, 403), l.size.x, 3.0, ui.GOLD)
		x += l.size.x + 38.0
	return x


## Every hero there is.
func _everybody() -> void:
	_board(["ALLE", "AVENGERS", "X-MEN", "GUARDIANS", "SPIDER-VERSE", "ASGARD"], 0, 300.0)
	for i in 3:
		ui.sign_key(["search", "star", "dice"][i], Rect2(90 + i * 62, 366, 52, 40))
	ui.key("       FILTER", Rect2(1446, 366, 126, 40), 19)
	ui.sliders(Vector2(1472, 386))
	var ids: Array = db.heroes.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return str(db.heroes[a].name) < str(db.heroes[b].name))
	for i in ids.size():
		if ids[i] != looked:
			ui.face(_art(ids[i]), Rect2(28 + (i % 20) * 77.4, 420 + int(i / 20.0) * 91.5, 71, 85), {"zoom": 0.80, "chosen": TEAM.slice(0, 3).find(ids[i]) + 1, "dark": 0.80})
	var at := ids.find(looked)
	ui.face(_art(looked), Rect2(28 + (at % 20) * 77.4 - 11, 420 + int(at / 20.0) * 91.5 - 13, 93, 111), {"zoom": 0.80, "lit": true})
	ui.calm(Vector2(0.850, 0.19), Vector2(0.210, 0.250), 0.80)
	_look(Vector2(1140, 12), 72, Vector2(1134, 104), 56.0, 322.0)


## How hard it gets, and what else holds. What a rule does stands above, while the mouse is on it.
func _rules() -> void:
	_board(["REGELN", "ORTE"], 0, 112.0)
	ui.key("ZURÜCKSETZEN", Rect2(1412, 366, 160, 40), 18)
	for i in 4:
		var rect := Rect2(28 + i * 389.0, 424, 377, 82)
		var on := i == 2
		ui.plate(rect, on)
		var l: Label = ui.text(LEVELS[i], Vector2(rect.position.x + 50, 0), 44, ui.INK if on else GlassKit.PAPER)
		l.position.y = rect.get_center().y - l.size.y * 0.5 - 1.0
		for j in 4:
			ui.slant_bar(Vector2(rect.end.x - 112 + j * 20, rect.get_center().y - 11), 14.0, 22.0,
				Color(ui.INK, 1.0 if j <= i else 0.22) if on else Color(ui.GOLD, 1.0) if j <= i else Color(0.55, 0.72, 0.88, 0.22))
	for i in RULES.size():
		var rect := Rect2(28 + i * 222.4, 526, 211, 346)
		var here := i == 0
		var on := i in [0, 3]
		if here: rect = Rect2(rect.position + Vector2(-6, -12), rect.size + Vector2(12, 18))
		ui.face(_art(RULES[i][1]), rect, {"caption": RULES[i][0], "lit": here, "on": on, "dark": 1.0 if on else 0.42,
			"levels": [["I", "II", "III"], ["9", "6"]][i - 5] if i >= 5 else []})
	ui.calm(Vector2(0.850, 0.19), Vector2(0.210, 0.250), 0.80)
	ui.text("PLAN B", Vector2(1140, 24), 72, GlassKit.PAPER, 0, 0.0, true)
	ui.words("Rettet 12 Zivilisten,\nbesiegt 12 Handlanger und\nräumt 6 Bedrohungen weg.\nDann gewinnt ihr sofort.", Vector2(1146, 122), 430.0, 23)


## The places of the game. A click takes one out.
func _places() -> void:
	var out := ["latveria", "limbo", "asteroid_m", "hellfire_club"]
	var all := LocationPool.enabled_ids(db, [])
	var x := _board(["REGELN", "ORTE"], 1, 112.0)
	out = out.filter(func(id: String) -> bool: return id in all)
	if out.size() < 4: out = [all[9], all[22], all[41], all[57]]
	ui.text("%d VON %d" % [all.size() - out.size(), all.size()], Vector2(x + 10, 371), 21, GlassKit.PAPER, 1)
	ui.key("ALLE AN", Rect2(1452, 366, 120, 40), 18)
	var here := all.find("times_square")
	for i in all.size():
		if i != here:
			_place(all[i], Rect2(28 + (i % 12) * 129.5, 422 + int(i / 12.0) * 76.0, 120, 67), {"dark": 0.16 if all[i] in out else 0.86})
	_place(all[here], Rect2(28 + (here % 12) * 129.5 - 16, 422 + int(here / 12.0) * 76.0 - 9, 152, 85), {"lit": true})
	ui.calm(Vector2(0.850, 0.19), Vector2(0.210, 0.250), 0.80)
	var place: Dictionary = db.locations[all[here]]
	ui.text(str(place.name).to_upper(), Vector2(1140, 24), 72, GlassKit.PAPER, 0, 436.0, true)
	ui.words(str(place.end_of_turn.text), Vector2(1146, 122), 430.0, 23)
	var start: Array = place.get("start", [])
	for i in int(place.slots):
		var rect := Rect2(1146 + i * 62, 218, 52, 52)
		if i < start.size():
			ui.picture(load("res://assets/textures/tokens/%s.svg" % start[i]), rect)
		else:
			var ring := GlassKey.outline(rect.grow(-3), 8.0)
			ring.append(ring[0])
			ui.line(Array(ring), Color(0.85, 0.95, 1.0, 0.55), 2.0)


func _place(id: String, rect: Rect2, more: Dictionary) -> void:
	var wide := 0.80
	var high: float = wide * rect.size.y / rect.size.x
	ui.face(HoloStand._with_mipmaps(load(str(db.locations[id].texture))), rect, {"part": Rect2(0.10, 0.27, wide, high)}.merged(more))
