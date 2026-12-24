class_name LocationView
extends Node3D
## Das Druckbild enthält bereits Name, freie Plätze und Zugende-Effekt.
## Das untere Viertel wird wie am Tisch von der Bedrohung überdeckt.

static var studio_profile := preload("res://design/studio.tres")
const SIZE := Vector3(6.42, 0.19, 6.42)
const PRINT_SIZE := 6.30
const TEXT_CARD := "res://assets/gui/hud/panel_dark.png"
const THREAT_SIZE := Vector2(4.24, 3.04)
const THREAT_Z := 3.03
## WIP "Bedrohungen schräg hingelegt": how far the card of each location is turned, as a part
## of `karte_schraeg`. Fixed, so that a card never turns by itself.
const TILTS := [-0.75, 1.0, 0.65, -1.0, 0.8, -0.6]
## Height of the print above the middle of the card.
const THREAT_TOP := 0.034
## The life counter of a henchman on his card.
const LIFE_AT := Vector3(-1.55, 0.06, 0.94)
const TOKEN_Y := 0.131
const TOKEN_SIDE := 0.77
## Glow of the enemies that can be hit.
const ENEMY_TINT := Color("#ff3027")
const THREAT_TINT := Color("#e177ff")
## Glow of the free fields: the colors of the symbols, but strong enough for the pale print.
const FIELD_TINTS := {Sym.MOVE: Color("#55e52a"), Sym.HEROIC: Color("#ffa800"), Sym.ATTACK: ENEMY_TINT, Sym.WILD: Color("#25a9ff")}
## Below the pointer.
const AIM_TINT := Color("#ffcf5b")
const TOKENS := {
	Sym.CIVILIAN: preload("res://assets/textures/tokens/civilian.svg"),
	Sym.THUG: preload("res://assets/textures/tokens/thug.svg"),
	Sym.DOOMBOT: preload("res://assets/textures/tokens/doombot.svg")
}
const FREE_TEXT := {
	"shield_hq": "Krise entfernen", "stark_labs": "Storyline tauschen",
	"central_park": "Marker verschieben", "avengers_mansion": "Hand auffüllen",
	"times_square": "Zivilist retten", "avengers_tower": "Deck durchsuchen",
	"helicarrier": "Ort wechseln", "nypd": "Handlanger entfernen"
}

var index := 0
var tile_id := ""
var threat_card: MeshInstance3D
var _displayed_threat: ThreatCard
var _hidden_card: MeshInstance3D
## How the card lies on this location, seen from the location.
var _card_place := Transform3D(Basis.IDENTITY, Vector3(0, 0.049, THREAT_Z))
## One symbol per printed field, on show once it is covered: a piece (WIP "Symbole als
## Spielsteine") or a flat picture.
var _stamps: Array[Node3D] = []
var _places := PackedVector2Array()
var _pieces := false
var _twitch: CardTwitch
## Glow around every printed field, or around the life of a henchman (WIP "Symbolfelder
## anklicken").
var _fields: Array[MeshInstance3D] = []
var _life: Label3D
var _threat_glow: MeshInstance3D
var _rim: StandardMaterial3D
var _tokens: Array[MeshInstance3D] = []
var _icon: MeshInstance3D
var _check: MeshInstance3D
var _glows: Array[MeshInstance3D] = []
var _outline: MeshInstance3D
var _cost: Label3D
var _crisis: MeshInstance3D
var _crisis_count: Label3D
var _crisis_glow: MeshInstance3D
var _plan: MeshInstance3D
var _marks: Dictionary = {}
var _blocks: Dictionary = {}
## Tokens in the row, the places some were taken from and how far the others have closed
## up since (see vacate()).
var _count := 0
var _gaps: Array[Vector3] = []
var _slide := 0.0
var _slide_from := PackedVector3Array()
var _homes := PackedVector3Array()
## An animation still needs the threat card on show: it is not replaced meanwhile.
var card_held := false


static func corners() -> Array[Vector3]:
	var w := SIZE.x * 0.5
	var d := SIZE.z * 0.5
	var edge := THREAT_Z + THREAT_SIZE.y * 0.5
	return [Vector3(-w,0,-d), Vector3(w,0,-d), Vector3(-w,0,d), Vector3(w,0,d),
		Vector3(-THREAT_SIZE.x*0.5,0,edge), Vector3(THREAT_SIZE.x*0.5,0,edge)]


func fits(loc: LocationState) -> bool:
	return tile_id == loc.id and _tokens.size() == maxi(loc.slots, loc.tokens.size())


func build(loc: LocationState) -> void:
	tile_id = loc.id
	index = loc.index
	BoardMesh.contact(self, Vector2(SIZE.x,SIZE.z), Vector3(0.02,-0.249,0.12), 0.11, 0.40, 0.9)
	BoardMesh.shade(self, Vector2(SIZE.x,SIZE.z))
	BoardMesh.plate(self, SIZE, Vector3(0,-0.157,0), 0.12, Color("#24334b"))
	var frame := BoardMesh.plate(self, Vector3(SIZE.x,0.046,SIZE.z), Vector3(0,-0.04,0), 0.11, Color.WHITE)
	_rim = frame.get_surface_override_material(0)
	if not loc.texture.is_empty() and ResourceLoader.exists(loc.texture):
		BoardMesh.plate(self, Vector3(PRINT_SIZE,0.021,PRINT_SIZE), Vector3(0,-0.006,0),
			0.07, Color.WHITE, load(loc.texture))
	else:
		BoardMesh.label(self,loc.name,Vector3(0,0.06,-2.65),0.45,5.9,Color.WHITE)
	if loc.model != "" and ResourceLoader.exists(loc.model):
		var scene = load(loc.model)
		if scene is PackedScene:
			add_child(scene.instantiate())

	# Bei 3, 4 und 5 Plätzen liegt die Reihe mittig bei 19,5 % der Kartenhöhe.
	var printed := loc.slots - loc.extra_slots
	for i in maxi(loc.slots, loc.tokens.size()):
		var x := token_x(i, printed)
		var z := -0.305 * PRINT_SIZE
		if i >= printed:
			var extra := i - printed
			x = token_x(extra % 6, mini(6, maxi(loc.slots, loc.tokens.size()) - printed))
			z += 0.87 * (1 + floori(extra / 6.0))
		# Neutrale Einsätze verdecken auch nach einer Rettung die Startsymbole.
		BoardMesh.plate(self, Vector3(0.79,0.014,0.79), Vector3(x,0.018,z), 0.098, Color("#edf6fb"))
		BoardMesh.plate(self, Vector3(0.716,0.008,0.716), Vector3(x,0.031,z), 0.084, Color("#718399"))
		if i >= printed and i < loc.slots:
			BoardMesh.decal(self, Vector2.ONE * 0.65, Vector3(x,0.039,z), ActionArt.ICONS[Sym.HEROIC])
		var token := BoardMesh.plate(self, Vector3(TOKEN_SIDE,0.09,TOKEN_SIDE),
			Vector3(x,0.086,z), 0.09, Color("#191626"))
		BoardMesh.contact(token, Vector2.ONE*TOKEN_SIDE, Vector3(0.025,-0.046,0.04),0.1,0.09,0.82)
		_tokens.append(token)
		_homes.append(token.position)
		_glows.append(BoardMesh.glow(self,Vector2.ONE*TOKEN_SIDE,Vector3(x,TOKEN_Y+0.006,z),0.095,0.05,0.27))

	_pieces = WipSettings.enabled(WipSettings.THREAT_STONES)
	_card_place.basis = _tilt()
	if loc.threat and _printable(loc.threat):
		_build_threat(loc.threat)
	_icon = BoardMesh.plate(self, Vector3(0.76,0.09,0.76), Vector3(-2.64,0.071,2.43),
		0.091, Color.WHITE, preload("res://assets/textures/tokens/threat.svg"))
	BoardMesh.contact(_icon, Vector2(0.76,0.76), Vector3(0.02,-0.058,0.04),0.09,0.13,0.89)
	_check = BoardMesh.decal(self,Vector2(0.72,0.72), Vector3(-2.64,0.08,2.43),
		preload("res://assets/textures/check.svg"))
	_crisis = BoardMesh.decal(self,Vector2(0.9,0.9), Vector3(2.62,0.10,2.38),
		preload("res://assets/textures/tokens/crisis.svg"))
	_crisis_count = BoardMesh.label(_crisis,"",Vector3(0,0.05,0.45),0.41,0.68,Color.WHITE)
	_crisis_count.font = HudSkin.count_font
	_crisis_count.outline_size = 10
	_crisis_count.outline_modulate = TableStyle.INK
	_crisis_glow = BoardMesh.glow(_crisis,Vector2(0.90,1.10),Vector3(0,0.02,0.1),0.1,0.055,0.24)
	_crisis_glow.material_override.set_shader_parameter("tint",TableStyle.GOLD)
	_outline = BoardMesh.glow(self,Vector2(SIZE.x,SIZE.z),Vector3(0,0.008,0),0.12,0.065,0.39)
	_cost = BoardMesh.label(self,"x1",Vector3(2.57,0.04,-2.74),0.46,0.86,Color.WHITE)
	_cost.outline_size = 10
	_cost.outline_modulate = Color("#042337")
	_cost.visible = false


## Middle of the i-th of `slots` printed places for tokens.
static func token_x(i: int, slots: int) -> float:
	return (i - (slots - 1) * 0.5) * PRINT_SIZE * 0.151


## A card without a scan is printed from its text (e.g. the Phoenix Force cards).
static func _printable(t: ThreatCard) -> bool:
	return t.art.is_empty() or ResourceLoader.exists(t.art)


static func _wrapped(text: String, width: int) -> String:
	var lines := PackedStringArray([""])
	for word in text.split(" "):
		if lines[-1].length() + word.length() + 1 > width:
			lines.append("")
		lines[-1] = (lines[-1] + " " + word).strip_edges()
	return "\n".join(lines)


## How the threat card is turned here.
func _tilt() -> Basis:
	if not WipSettings.enabled(WipSettings.THREAT_TILT):
		return Basis.IDENTITY
	return Basis(Vector3.UP, deg_to_rad(studio_profile.karte_schraeg * TILTS[index % TILTS.size()]))


## `point` on the table, from the middle of the threat card along its edges.
func on_card(point: Vector3) -> Vector2:
	var p := _card_place.affine_inverse() * to_local(point)
	return Vector2(p.x, p.z)


## A place on the threat card, `height` above the location.
func card_point(at: Vector2, height: float) -> Vector3:
	return to_global(_card_place * Vector3(at.x, height - _card_place.origin.y, at.y))


func _build_threat(t: ThreatCard) -> void:
	_displayed_threat = t
	threat_card = BoardMesh.plate(self,Vector3(THREAT_SIZE.x,0.068,THREAT_SIZE.y),
		Vector3(0,0.049,THREAT_Z),0.075,Color.WHITE,load(t.art if not t.art.is_empty() else TEXT_CARD))
	threat_card.transform = _card_place
	if t.art.is_empty():
		BoardMesh.label(threat_card,t.name.to_upper(),Vector3(0,0.045,-1.12),0.40,THREAT_SIZE.x*0.86,TableStyle.GOLD)
		var text := BoardMesh.label(threat_card,_wrapped(t.text,44),Vector3(0,0.045,-0.21),0.25,THREAT_SIZE.x*0.88,Color.WHITE)
		text.line_spacing = -6
	BoardMesh.contact(threat_card,THREAT_SIZE,Vector3(0.025,-0.038,0.04),0.07,0.14,0.88)
	BoardMesh.contact(threat_card,THREAT_SIZE,Vector3(0.03,-0.29,0.09),0.07,0.25,0.8)
	_threat_glow = BoardMesh.glow(threat_card,THREAT_SIZE,Vector3(0,0.047,0),0.075,0.047,0.23)
	_threat_glow.material_override.set_shader_parameter("tint", THREAT_TINT)
	if t.henchman:
		var life := BoardMesh.decal(threat_card,SymbolShape.LIFE_SIDE,LIFE_AT,
			preload("res://assets/textures/tokens/life.svg"))
		life.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_life = BoardMesh.label(threat_card,"",Vector3(-1.81,0.08,0.67),0.44,0.48,Color.WHITE)
		_life.outline_size = 18
		_life.outline_modulate = TableStyle.INK
		_fields.append(SymbolShape.glow(threat_card,SymbolShape.LIFE,LIFE_AT+Vector3.UP*0.012,0.05,0.27))
		return
	_places = ThreatFields.places(t)
	var actions := t.fields()
	for i in actions.size():
		var free := SymbolShape.glow(threat_card,actions[i],
			Vector3(_places[i].x,THREAT_TOP+0.012 if _pieces else 0.074,_places[i].y),0.05,0.27)
		free.material_override.set_shader_parameter("whiteness",0.1)
		free.material_override.set_shader_parameter("art",ActionArt.ICONS[actions[i]])
		free.material_override.set_shader_parameter("art_size",SymbolShape.side(actions[i]))
		free.material_override.set_shader_parameter("covered_by",ThreatFields.overlap(_places,i))
		_fields.append(free)
	if _pieces:
		_twitch = CardTwitch.new()
		threat_card.add_child(_twitch)
		for i in actions.size():
			var piece := SymbolShape.piece(actions[i], studio_profile.stein_dicke)
			threat_card.add_child(piece)
			SymbolShape.shadow(piece, actions[i], Vector3(0.025,0.003,0.04), 0.09, 0.82)
			_stamps.append(piece)
			if t.art.is_empty():
				_print_symbol(actions[i], SymbolShape.side(actions[i]), Vector3(_places[i].x,THREAT_TOP+0.002,_places[i].y))
		return
	var width := THREAT_SIZE.x * 0.98 / maxf(actions.size(),1)
	for i in actions.size():
		var marker := BoardMesh.decal(threat_card,Vector2(width*0.94,1.04),
			Vector3((i-(actions.size()-1)*0.5)*width,0.068,0.91),ActionArt.ICONS[actions[i]])
		_stamps.append(marker)
		if t.art.is_empty():
			_print_symbol(actions[i], Vector2(width*0.8,0.88), marker.position-Vector3(0,0.02,0))


## A card without a scan: the empty field.
func _print_symbol(symbol: String, size: Vector2, at: Vector3) -> void:
	BoardMesh.decal(threat_card,size,at,ActionArt.ICONS[symbol]).material_override.albedo_color = Color(1,1,1,0.6)


func symbol_on(field: int) -> String:
	return _displayed_threat.fields()[field]


## Where the piece on `field` lies, seen from the table: next to the others or on top of them.
func piece_at_rest(field: int) -> Transform3D:
	return threat_card.global_transform * _lie(field, _displayed_threat.covered())


func _lie(field: int, order: Array[int]) -> Transform3D:
	return ThreatFields.lie(_places, field, order, studio_profile.stein_dicke).translated(Vector3.UP * THREAT_TOP)


## WIP "Symbole als Spielsteine": the symbols on this card are pieces, not pictures.
func has_pieces() -> bool:
	return _twitch != null


## A piece has been slammed onto `field`.
func jolt(field: int) -> void:
	_twitch.hit(_places[field])


## WIP "Symbolfelder anklicken": the threat on show is covered field by field. A henchman has
## no fields.
func has_fields() -> bool:
	return threat_card != null and not _displayed_threat.henchman and WipSettings.enabled(WipSettings.THREAT_FIELDS)


## The free field of the threat card that is seen at `point` (-1: none, or it is covered).
func free_field_at(point: Vector3) -> int:
	var field := ThreatFields.at_point(_displayed_threat, _places, on_card(point), studio_profile.feld_spielraum)
	return -1 if field in _displayed_threat.covered() else field


## Lights up the free fields for `symbols`, or the life of a henchman.
func _light_fields(symbols: Array) -> void:
	for i in _fields.size():
		var life := _displayed_threat.henchman
		_fields[i].visible = not symbols.is_empty() and (life or (symbol_on(i) in symbols and i not in _displayed_threat.covered()))
		_tint_field(i, ENEMY_TINT if life else FIELD_TINTS.get(symbol_on(i), ENEMY_TINT), 0.0)


## The target below the pointer: this field, which shows the symbol it would get, or the
## henchman (0).
func aim_at(field: int) -> void:
	if field < _fields.size() and _fields[field].visible:
		_tint_field(field, AIM_TINT, 0.0 if _displayed_threat.henchman else studio_profile.feld_vorschau)


func _tint_field(i: int, tint: Color, preview: float) -> void:
	var glow: ShaderMaterial = _fields[i].material_override
	glow.set_shader_parameter("tint", tint)
	glow.set_shader_parameter("preview", preview)
	glow.set_shader_parameter("strength", studio_profile.feld_leuchten)


## A light runs over the new piece.
func glint(field: int) -> void:
	var print_side: ShaderMaterial = _stamps[field].get_surface_override_material(0)
	var run := _stamps[field].create_tween()
	print_side.set_shader_parameter("glint_strength", 0.75 * studio_profile.stein_glitzern)
	run.tween_method(func(t: float) -> void: print_side.set_shader_parameter("glint", t), 0.0, 1.0, studio_profile.stein_glitzern_dauer)
	run.tween_callback(print_side.set_shader_parameter.bind("glint_strength", 0.0))


## All current henchman layouts put the face and upper body in the left
## quarter of the print. Stay clear of the health counter below the portrait.
func henchman_target() -> Vector3:
	return threat_card.to_global(Vector3(-THREAT_SIZE.x*0.26,0.055,-THREAT_SIZE.y*0.085))


func set_crisis_count(count: int) -> void:
	_crisis.visible = count > 0
	_crisis_count.text = "×%d" % count


func setup_plan(texture: Texture2D) -> void:
	_plan = BoardMesh.decal(self, Vector2.ONE * 1.17, Vector3(2.55,0.12,2.38), texture)
	_plan.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR


func _refresh_special_tokens(loc: LocationState) -> void:
	if _plan:
		_plan.visible = loc.plan_number > 0
	for i in _tokens.size():
		var pos := _tokens[i].position
		var home := _homes[i]
		if i in loc.marked_slots and not _marks.has(i):
			_marks[i] = BoardMesh.decal(self,Vector2.ONE*0.49,pos+Vector3(0,0.08,-0.41),
				preload("res://assets/textures/tokens/crisis.svg"))
		if _marks.has(i):
			_marks[i].visible = i in loc.marked_slots
		var blocked := i >= loc.slots - loc.blocked_slots
		if blocked and not _blocks.has(i):
			_blocks[i] = BoardMesh.decal(self,Vector2.ONE*TOKEN_SIDE,home,
				preload("res://assets/textures/tokens/crisis.svg"))
		if _blocks.has(i):
			_blocks[i].visible = blocked


func refresh(loc: LocationState, crises := 0) -> void:
	_refresh_special_tokens(loc)
	if loc.hidden_threat and not _hidden_card:
		_hidden_card = BoardMesh.plate(self, Vector3(THREAT_SIZE.x,0.068,THREAT_SIZE.y),
			Vector3(0,0.049,THREAT_Z),0.075,Color.WHITE,load("res://assets/gui/hud/panel_dark.png"))
		BoardMesh.label(_hidden_card, "?", Vector3(0,0.06,-0.46), 1.36, 1.5, Color("#f895d5"))
		BoardMesh.label(_hidden_card, "1 AKTION ZUM AUFDECKEN", Vector3(0,0.06,0.73), 0.38, 3.64, Color.WHITE)
	var tilt := _tilt()
	var turned := tilt != _card_place.basis and not card_held
	if turned:
		_card_place.basis = tilt
	if _hidden_card:
		_hidden_card.visible = loc.hidden_threat != null
		_hidden_card.transform = _card_place
	var pieces := WipSettings.enabled(WipSettings.THREAT_STONES)
	if (loc.threat != _displayed_threat or pieces != _pieces or turned) and not card_held:
		_pieces = pieces
		if is_instance_valid(threat_card):
			threat_card.hide()
			threat_card.queue_free()
		threat_card = null
		_life = null
		_threat_glow = null
		_twitch = null
		_stamps.clear()
		_fields.clear()
		_displayed_threat = loc.threat
		if loc.threat != null and _printable(loc.threat):
			_build_threat(loc.threat)
	_count = loc.tokens.size()
	for i in _tokens.size():
		var marker := _tokens[i]
		marker.visible = i < _count
		if marker.visible:
			var mat: StandardMaterial3D = marker.get_surface_override_material(0)
			mat.albedo_color = Color.WHITE
			mat.albedo_texture = TOKENS[loc.tokens[i]]
	var t := _displayed_threat
	var active := t != null and t.is_active()
	if threat_card:
		threat_card.visible = active
	_icon.visible = active or loc.hidden_threat != null
	_check.visible = not active and not loc.end_blocked and not loc.occupied and not loc.hidden_threat
	set_crisis_count(crises)
	if not active:
		return
	if t.henchman:
		if _life:
			_life.text = str(t.remaining_health())
		return
	var covered := t.covered()
	for i in _stamps.size():
		_stamps[i].visible = i in covered
		if _pieces and _stamps[i].visible:
			_stamps[i].transform = _lie(i, covered)


func contains(point: Vector3) -> bool:
	var p := to_local(point).abs()
	return p.x < SIZE.x * 0.5 and p.z < SIZE.z * 0.5 and p.x + p.z <= (SIZE.x + SIZE.z) * 0.5 - 0.12


func marker_at(point: Vector3, include_hidden := false) -> int:
	for i in _tokens.size():
		if (include_hidden or _tokens[i].visible) and _on_token(point, _tokens[i].position):
			return i
	return -1


## Whether a token lay at `point` a moment ago: a second click there must not reach
## anything else.
func gap_at(point: Vector3) -> bool:
	return _gaps.any(func(place: Vector3) -> bool: return _on_token(point, place))


func _on_token(point: Vector3, place: Vector3) -> bool:
	var delta := (to_local(point) - place).abs()
	return maxf(delta.x, delta.z) < 0.4


## The token in `slot` was taken, and in the rules the ones behind it moved up. On the table
## they stay where they lie, now as the slots before, until slide_row() closes the gap: what
## the player aims at never moves under the mouse. Returns the place that is free now.
func vacate(slot: int) -> Vector3:
	var place := _tokens[slot].position
	for i in range(slot, _count - 1):
		_move_token(i, _tokens[i + 1].position)
	if slot < _count - 1:
		_move_token(_count - 1, place)
	_count = maxi(0, _count - 1)
	_gaps.append(place)
	_slide = 0.0
	return place


## Closes the gaps, `step` of the way (0 to 1). True once every token is in its own place.
func slide_row(step: float) -> bool:
	if _slide <= 0.0:
		_slide_from.clear()
		for token in _tokens:
			_slide_from.append(token.position)
	_slide = minf(1.0, _slide + step)
	for i in _tokens.size():
		var home := _homes[i]
		_move_token(i, home if _slide >= 1.0 else _slide_from[i].lerp(home, smoothstep(0.0, 1.0, _slide)))
	if _slide < 1.0:
		return false
	_slide = 0.0
	_gaps.clear()
	return true


func _move_token(i: int, point: Vector3) -> void:
	var delta_pos := point - _tokens[i].position
	_tokens[i].position = point
	_glows[i].position += delta_pos
	if _marks.has(i):
		_marks[i].position += delta_pos


## Whether the card on show is the threat the rules know here. A beaten one can still be
## torn while the next one already waits (card_held).
func shows_threat(loc: LocationState) -> bool:
	return loc.has_active_threat() and loc.threat == _displayed_threat


## `symbols`: what the hero can put on the threat card here.
func show_actions(loc: LocationState, allowed: Array, symbols: Array) -> void:
	var direct := WipSettings.enabled(WipSettings.THREAT_FIELDS)
	if _threat_glow:
		_threat_glow.visible = not direct and not symbols.is_empty() and shows_threat(loc)
	_light_fields(symbols if direct and shows_threat(loc) else [])
	_crisis_glow.visible = "clear_crisis" in allowed
	for i in _glows.size():
		var token: String = loc.tokens[i] if i < loc.tokens.size() else ""
		_glows[i].visible = token in allowed or (token == Sym.DOOMBOT and Sym.THUG in allowed)
		if _glows[i].visible:
			var tint := Color("#25dfff") if token == Sym.CIVILIAN else ENEMY_TINT
			_glows[i].material_override.set_shader_parameter("tint",tint)


func set_highlight(target: bool, hover := false, cost := 0) -> void:
	var color := Color("#ffcf5b") if hover else Color("#3dffdd")
	_rim.albedo_color = color if target or hover else Color("#10213a")
	_outline.visible = target
	if target:
		_outline.material_override.set_shader_parameter("tint",color)
	_cost.visible = target and cost > 0
	if _cost.visible:
		_cost.text = "x%d" % cost
		_cost.modulate = color


## The mouse is on this location, or on its threat, to answer a question (TablePick).
func set_aimed(target: String, on: bool, tint: Color) -> void:
	if target == ChoiceSpots.THREAT and is_instance_valid(_threat_glow):
		_threat_glow.visible = on
		_threat_glow.material_override.set_shader_parameter("tint", tint if on else THREAT_TINT)
	elif target == ChoiceSpots.PLACE:
		_outline.visible = on
		_outline.material_override.set_shader_parameter("tint", tint)
		_rim.albedo_color = tint if on else Color("#10213a")


## These tokens are among the answers.
func light_tokens(slots: Array, tint: Color) -> void:
	for i: int in slots:
		_glows[i].visible = true
		_glows[i].material_override.set_shader_parameter("tint", tint)


## A token and the crisis, seen from the table.
func token_place(slot: int) -> Vector3:
	return transform * _tokens[slot].position


func crisis_place() -> Vector3:
	return transform * _crisis.position


## WIP target hint: a remaining attack or heroic action has a target here after
## `cost` moves. A warm outline instead of the cyan move target.
func set_target_hint(cost: int) -> void:
	var tint := Color("#ff9d3a")
	_rim.albedo_color = tint.darkened(0.25)
	_outline.visible = true
	_outline.material_override.set_shader_parameter("tint", tint)
	_cost.visible = cost > 0
	if _cost.visible:
		_cost.text = "x%d" % cost
		_cost.modulate = tint


func over_threat(point: Vector3) -> bool:
	var p := to_local(point)
	if not _icon.visible:
		return false
	var at := on_card(point).abs()
	return (at.x < THREAT_SIZE.x * 0.5 and at.y <= THREAT_SIZE.y * 0.5) \
		or Vector2(p.x - _icon.position.x, p.z - _icon.position.z).length() < 0.49


func over_crisis(point: Vector3) -> bool:
	var p := to_local(point) - _crisis.position
	return _crisis.visible and absf(p.x) <= 0.48 and absf(p.z) <= 0.64
