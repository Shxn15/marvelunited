extends SceneTree
## Concept art of the gallery, drawn with the parts of the game. Not part of the game.
## godot --path . --script res://design/galerie/szene/konzept.gd -- wand|team|held|karte|biografie|strategie|schurken|schurke [who]
const DIR := "res://design/galerie/szene/"
const Stage := preload("res://design/hauptmenue/szene/buehne.gd")
const Pages := preload("res://design/galerie/szene/seiten.gd")
const HeroBreakdown := preload("res://scripts/view/hero_breakdown.gd")
const TEAMS := ["ALLE 98", "X-MEN", "AVENGERS", "GUARDIANS", "SPIDER-VERSE", "DEFENDERS", "X-FORCE", "MEHR"]
var ui: Control
var db := ContentDB.new()
var state := "wand"
var stage: Stage
var wall: RefCounted
## Who stands in the middle, and whether he is an opponent.
var who := ""
var foe := false
## Middle of the wall, in pixels below the middle of the picture.
var level := -108.0


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	WipSettings.use_defaults()
	db.load_all()
	var args := OS.get_cmdline_user_args()
	state = args[0] if not args.is_empty() else "wand"
	stage = Stage.new()
	ui = load(DIR + "ui.gd").new()
	who = {"team": "rogue", "schurken": "doctor_doom", "schurke": "ultron"}.get(state, "iron_man")
	if args.size() > 1: who = args[1]
	foe = state.begins_with("schurke")
	stage.hero = who
	stage.hero_at = 0.5
	# He steps forward once he is chosen.
	stage.hero_high = 0.560 if state in ["wand", "team", "schurken"] else 0.615
	stage.hero_foot = 0.782
	stage.foe = ""
	stage.red = 1.0 if foe else 0.0
	stage.foe_at = Vector2(0.5, 0.0)
	stage.middle = Vector3(0.0, 6.6, 4.0)
	stage.table_dim = 0.86
	stage.embers = 0
	if foe: stage.lamp = Color("#ff4030")
	root.add_child(stage)
	root.add_child(ui)
	_night(Vector3(0.0130, 0.0010, 0.0030) if foe else Vector3(0.0008, 0.0045, 0.0160))
	wall = load(DIR + "wand.gd").new(stage)
	if foe:
		stage.table.divide(Vector3.ZERO, 400.0)
		wall.colours = {"night": Vector3(0.44, 0.045, 0.058), "pale": Vector3(0.95, 0.42, 0.38), "rim_dark": Vector3(0.52, 0.075, 0.085), "rim_light": Vector3(1.0, 0.50, 0.42)}
		_redden()
	match state:
		"wand", "schurken": _all()
		"team": _team()
		"held": _hero()
		"karte": _card()
		"biografie": _story()
		"strategie": _advice()
		"schurke": _foe()
	await create_timer(1.2).timeout
	for i in 3: await process_frame
	var file := ProjectSettings.globalize_path("user://galerie_%s.png" % state)
	root.get_texture().get_image().save_png(file)
	print("Bild: ", file)
	quit()


## The city is only a hint behind the wall; behind the hero it is darkest.
func _night(tint := Vector3(0.0008, 0.0045, 0.0160)) -> void:
	var s := Shader.new()
	s.code = "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint; uniform float most = 0.7; uniform float behind = 0.0;
void fragment() {
	ALBEDO = tint;
	vec2 d = (UV - vec2(0.5, 0.5)) * 2.0;
	float all_of = mix(most, 0.97, smoothstep(0.60, 0.74, UV.y));
	ALPHA = mix(all_of, behind * exp(-dot(d, d) * 2.6) * (1.0 - smoothstep(0.75, 1.0, length(d))), step(0.001, behind));
}"
	stage.sheet(Rect2(-0.05, 0.0, 1.1, 1.0), 120.0, stage.paint(s, {"tint": tint, "most": 0.66}), -5)
	stage.sheet(Rect2(0.5 - 0.23, 0.10 if state in ["wand", "schurken"] else 0.02, 0.46, 0.88), 36.0, stage.paint(s, {"tint": tint, "behind": 0.80}), 4)


## The table loses the blue between its red lines.
func _redden() -> void:
	var s := Shader.new()
	s.code = "shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() { ALBEDO = vec3(1.0, 0.30, 0.32); }"
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * 40.0
	var node := MeshInstance3D.new()
	node.mesh = disc
	node.position.y = 0.012
	node.material_override = stage.paint(s, {})
	node.material_override.render_priority = -1
	stage.view.add_child(node)


func _names() -> Array:
	var all_of: Dictionary = db.villains if foe else db.heroes
	var ids: Array = all_of.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return str(all_of[a].name) < str(all_of[b].name))
	return ids


## The Horsemen have no picture of their own: one of them stands for all.
func _portrait(id: String) -> Texture2D:
	var art := TableStyle.portrait(id)
	return HoloStand._with_mipmaps(art if art != null else load("res://assets/textures/%s/death/back.webp" % id))


## All pictures at once. The hero stands in a niche: only the row above his head goes across, so that
## he never hides a picture. The light is where the mouse is.
func _all() -> void:
	var ids := _names()
	# Rows, columns on either side of the niche, and how many of them it takes.
	var rows := 5 if foe else 6
	var side := 5 if foe else 8
	var niche := 4 if foe else 6
	var across := side * 2 + niche
	var pitch := Vector2(1566.0 / across, 552.0 / rows)
	var dim := pitch - Vector2(8.0, 8.0)
	var places := []
	for row in rows:
		for column in across:
			# The corners above stay free; the way back is there.
			if column >= 2 and column < across - 2 if row == 0 else column < side or column >= side + niche:
				places.append([(column - (across - 1) * 0.5) * pitch.x * wall.unit() / wall.ROUND, _row(row, rows, pitch.y)])
	assert(places.size() >= ids.size())
	var here := ids.find(who)
	var spot: Vector2 = wall.seen(places[here][0], places[here][1])
	for i in ids.size():
		var turn: float = places[i][0]
		var y: float = places[i][1]
		var at: Vector2 = wall.seen(turn, y)
		var light := 0.08 + 0.90 * exp(-pow(at.distance_to(spot) / 240.0, 2.0))
		var art := _portrait(ids[i])
		var part: Vector4 = wall.part_of(art, dim.aspect(), 0.90 if foe else 0.94)
		if i == here:
			wall.hang(art, turn, y, dim * 1.13, {"part": part, "light": 1.0, "lit": 1.0, "cut": 10.0})
		else:
			wall.hang(art, turn, y, dim, {"part": part, "light": light, "cut": 9.0})
	_name()
	ui.sign_key("back", Rect2(28, 28, 50, 46))
	if foe: _rail(["ALLE %d" % ids.size(), "SINISTER SIX", "GAUNTLET", "PHOENIX FIVE", "X-MEN", "MEHR"], 0)
	else: _rail(TEAMS, 0)


## One team: larger pictures, and none behind the hero.
func _team() -> void:
	var ids := _names().filter(func(id: String) -> bool: return "X-Men" in RosterCatalog.teams(db.heroes[id]))
	var rows := 3
	var dim := Vector2(107, 140)
	# Both sides from the outside to the hero; a column that is not full hangs next to him, in the middle.
	var half := ceili(ids.size() / 2.0)
	var places := []
	for i in ids.size():
		var right := i >= half
		var own: int = ids.size() - half if right else half
		var j: int = own - 1 - (i - half) if right else i
		var column := int(j / float(rows))
		var full := mini(rows, own - column * rows)
		var row := j % rows
		if right: row = full - 1 - row
		places.append([wall.turn_at(800.0 + (1.0 if right else -1.0) * (727.0 - column * 116.0)), _row(row, full, 149.0)])
	var here := ids.find(who)
	var spot: Vector2 = wall.seen(places[here][0], places[here][1])
	for i in ids.size():
		var at: Vector2 = wall.seen(places[i][0], places[i][1])
		var art := _portrait(ids[i])
		var more := {"part": wall.part_of(art, dim.aspect()), "light": 0.08 + 0.90 * exp(-pow(at.distance_to(spot) / 300.0, 2.0))}
		if i == here: wall.hang(art, places[i][0], places[i][1], dim * 1.08, more.merged({"light": 1.0, "lit": 1.0}, true))
		else: wall.hang(art, places[i][0], places[i][1], dim, more)
	_name()
	_back()
	_rail(TEAMS, 1)


func _row(i: int, rows: int, step: float) -> float:
	return level + (i - (rows - 1) * 0.5) * step


func _name() -> void:
	ui.calm(Vector2(0.5, 0.875), Vector2(0.24, 0.085), 0.80)
	ui.center_text(str((db.villains if foe else db.heroes)[who].name).to_upper(), 800, 738, 84, GlassKit.PAPER, 0, true)


## The rail of the main menu: who hangs on the wall.
func _rail(words: Array, chosen: int) -> void:
	_pane()
	var x := 44.0
	for i in 2:
		var on := foe == (i == 1)
		var l: Label = ui.text(["HELDEN", "SCHURKEN"][i], Vector2(x, 842), 25, GlassKit.PAPER if on else GlassKit.MUTED, 1)
		if on: ui.slant_bar(Vector2(x, 878), l.size.x, 3.0, ui.GOLD)
		x += l.size.x + 26.0
	ui.split(x + 4.0, 848, 876)
	x += 36.0
	for i in words.size():
		var l: Label = ui.text(words[i], Vector2(x, 846), 20, ui.GOLD if i == chosen else GlassKit.SOFT, 1)
		x += l.size.x + 30.0
	for i in 3:
		ui.sign_key(["search", "star", "filter"][i], Rect2(1404 + i * 58, 842, 52, 40))


func _back() -> void:
	if state != "biografie": ui.calm(Vector2(0.030, 0.055), Vector2(0.060, 0.105), 0.95)
	ui.sign_key("back", Rect2(28, 28, 50, 46))


## Twelve cards on both sides of the hero.
func _cards(cards: Array, light := 0.82) -> void:
	var dim := Vector2(172, 245)
	var x := [-694.0, -500.0, -303.0, 303.0, 500.0, 694.0]
	for i in cards.size():
		var art: Texture2D = HoloStand._with_mipmaps(ActionArt.front(cards[i]))
		wall.hang(art, wall.turn_at(800.0 + x[i % 6]), -118.0 + (int(i / 6.0) - 0.5) * 262.0, dim, {"rounded": 9.0, "light": light})


func _pane() -> void:
	ui.pane(Rect2(12, 836, 1576, 52), ui.CORAL if foe else ui.SKY, {"corner": 16.0, "reach": 70.0, "solid": 0.88})


## To the one before and the one after.
func _turn_keys() -> void:
	for side: float in [-1.0, 1.0]:
		var c := Vector2(800.0 + side * 262.0, 790.0)
		ui.key("", Rect2(c - Vector2(25, 23), Vector2(50, 46)))
		ui.line([c + Vector2(-4 * side, -9), c + Vector2(5 * side, 0), c + Vector2(-4 * side, 9)], ui.PALE, 3.2)


## The plans of an opponent hang there in the same way.
func _foe() -> void:
	_cards(VillainState.from_dict(db.villains[who], 3).deck.cards)
	_name()
	_turn_keys()
	_back()
	_pane()
	var x := _tabs(FOE_TABS, 0)
	var signs: Control = load(DIR + "zeichen.gd").new()
	ui.add_child(signs)
	var sum := [0, 0, 0, 0]
	for card: MasterPlanCard in VillainState.from_dict(db.villains[who], 3).deck.cards:
		sum[0] += int(card.bam)
		sum[1] += int(card.move != 0 or not card.movement.is_empty())
		sum[2] += int(not card.spawn.is_empty())
		sum[3] += int(not card.special_text.is_empty() or not card.special_effects.is_empty())
	signs.strip((x + 1340.0) * 0.5 + 14.0, 862.0, sum, signs.FOE)
	var life: Dictionary = db.villains[who].health
	ui.picture(load("res://assets/gui/hud/life.png"), Rect2(1364, 847, 30, 30))
	ui.text("%d · %d · %d" % [int(life["2"]), int(life["3"]), int(life["4"])], Vector2(1402, 844), 24, GlassKit.PAPER, 1)
	ui.sign_key("star", Rect2(1520, 842, 52, 40))


const HERO_TABS := ["KARTEN", "BIOGRAFIE", "STRATEGIE"]
const FOE_TABS := ["MASTERPLAN", "GEFAHREN", "TAFEL", "BIOGRAFIE", "STRATEGIE"]


## What hangs on the wall. Returns where the words end.
func _tabs(words: Array, chosen: int) -> float:
	var x := 44.0
	for i in words.size():
		var l: Label = ui.text(words[i], Vector2(x, 846), 20, ui.GOLD if i == chosen else GlassKit.SOFT, 1)
		if i == chosen: ui.slant_bar(Vector2(x, 877), l.size.x, 3.0, ui.GOLD)
		x += l.size.x + 28.0
	return x - 28.0


## All pages of a hero share this: his name, what is in his deck, how often he played.
func _below(chosen: int) -> void:
	_name()
	_turn_keys()
	_back()
	_pane()
	_tabs(HERO_TABS, chosen)
	ui.right_text("12 PARTIEN   ·   8 SIEGE", 1484, 846, 20, GlassKit.SOFT, 1)
	ui.sign_key("star", Rect2(1520, 842, 52, 40))
	var signs: Control = load(DIR + "zeichen.gd").new()
	ui.add_child(signs)
	signs.strip(824.0, 862.0, _has(who))


## His cards hang where the pictures were; below stands what is in his deck.
func _hero() -> void:
	_cards(HeroState.from_dict(db.heroes[who], 0).deck.cards)
	_below(0)


func _profile() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/hero_profiles.json")).get(who, {})


const WING := 1016.0
const EDGE := 1588.0


## On the left a page of a comic out of the drawings on his cards, on the right his story.
func _story() -> void:
	var actor: Dictionary = db.heroes[who]
	var dim := Vector2(wall.width(WING, EDGE), 507.0)
	var arts := []
	for card: HeroCard in HeroState.from_dict(actor, 0).deck.cards:
		if not card.has_special():
			var art := ActionArt.front(card)
			if art not in arts: arts.append(HoloStand._with_mipmaps(art))
	var picked := [arts[0], arts[3], arts[5], arts[7]] if arts.size() > 7 else arts
	wall.span(Pages.comic(root, dim, picked), 1600.0 - EDGE, 1600.0 - WING, -118.0, dim.y, {"rounded": 5.0, "light": 0.92})
	var names: Array = actor.get("aliases", [])
	var facts: Array = RosterCatalog.teams(actor).slice(0, 2) + [RosterCatalog.expansion(actor), RosterCatalog.season(actor)]
	facts = facts.filter(func(t: String) -> bool: return t != "Nicht zugeordnet")
	wall.span(Pages.to_read(root, dim, str(names[0] if not names.is_empty() else actor.name).to_upper(), _profile().get("biography", ""),
		"   ·   ".join(facts).to_upper(), ui.SKY), WING, EDGE, -118.0, dim.y, {"bare": 1.0, "light": 1.0})
	_below(1)


## On the left the cards that matter, on the right how to play him.
func _advice() -> void:
	var dim := Vector2(wall.width(WING, EDGE), 507.0)
	var seen := []
	for card: HeroCard in HeroState.from_dict(db.heroes[who], 0).deck.cards:
		if card.has_special() and card.name not in seen.map(func(c: HeroCard) -> String: return c.name): seen.append(card)
	var size_of := Vector2(184, 262)
	for i in seen.size():
		var x: float = 800.0 + [-692.0, -494.0, -300.0][i]
		wall.hang(HoloStand._with_mipmaps(ActionArt.front(seen[i])), wall.turn_at(x), -118.0, size_of, {"rounded": 9.0, "light": 0.95})
		var foot: Vector2 = wall.seen(wall.turn_at(x), -118.0 + size_of.y * 0.5)
		ui.center_text(seen[i].name.to_upper(), x, foot.y + 8.0, 20, GlassKit.PAPER, 0, true)
	var look := HeroBreakdown.new(db.heroes[who])
	wall.span(Pages.to_read(root, dim, HeroBreakdown.ROLES[look.role], _profile().get("strategy", ""), "", ui.SKY),
		WING, EDGE, -118.0, dim.y, {"bare": 1.0, "light": 1.0})
	_below(2)


func _has(id: String) -> Array:
	var sum := {"attack": 0, "move": 0, "heroic": 0, "wild": 0}
	for card: Dictionary in db.heroes[id].deck:
		for s: String in card.get("symbols", []):
			if sum.has(s): sum[s] += int(card.get("count", 1))
	return sum.values()


## One card taken off the wall, with its text.
func _card() -> void:
	var cards: Array = HeroState.from_dict(db.heroes.iron_man, 0).deck.cards
	_cards(cards, 0.55)
	var veil := Shader.new()
	veil.code = "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
void fragment() { ALBEDO = vec3(0.0010, 0.0055, 0.0180); ALPHA = 0.84; }"
	stage.sheet(Rect2(-0.05, -0.05, 1.1, 1.1), 26.0, stage.paint(veil, {}), 20)
	var card: HeroCard = cards[7]
	var dim := Vector2(430, 613)
	var s := Shader.new()
	s.code = FileAccess.get_file_as_string(DIR + "karte.gdshader")
	var paint := ShaderMaterial.new()
	paint.shader = s
	paint.set_shader_parameter("art", HoloStand._with_mipmaps(ActionArt.front(card)))
	paint.set_shader_parameter("dim", dim)
	var tilt := Vector2(0.24, 0.10)
	paint.set_shader_parameter("tilt", tilt)
	var size_of := (dim + Vector2.ONE * 120.0) / Vector2(1600.0, 900.0)
	var middle := Vector2(0.345, 0.455)
	var node: MeshInstance3D = stage.sheet(Rect2(middle - size_of * 0.5, size_of), 24.0, paint, 21)
	node.transform = Transform3D(node.basis * Basis(Vector3.UP, tilt.x) * Basis(Vector3.RIGHT, -tilt.y), node.position)
	ui.text(card.name.to_upper(), Vector2(836, 226), 76, GlassKit.PAPER, 0, 700.0, true)
	ui.words(card.special_text, Vector2(842, 336), 560.0, 30)
	var signs: Control = load(DIR + "zeichen.gd").new()
	ui.add_child(signs)
	for side: float in [-1.0, 1.0]:
		var c := Vector2(800.0 + side * 747.0, 410.0)
		ui.key("", Rect2(c - Vector2(25, 23), Vector2(50, 46)))
		ui.line([c + Vector2(-4 * side, -9), c + Vector2(5 * side, 0), c + Vector2(-4 * side, 9)], ui.PALE, 3.2)
	for i in card.symbols.size():
		signs.sticker(signs.HERO[["attack", "move", "heroic", "wild"].find(card.symbols[i])], Vector2(886 + i * 104, 500), 96.0)
	_back()
