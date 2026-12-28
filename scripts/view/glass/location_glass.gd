class_name LocationGlass
extends PanelContainer
## WIP "Fenster aus Glas": the window of a place. Its picture and the pieces that lie there, the
## threat, and what the place does at the end of a turn. LocationInspector is the older window.

const Glossary := preload("res://scripts/view/glossary.gd")
const Text := preload("res://scripts/view/hud_text.gd")
const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const WIDTH := 420.0
## Left, top, right, bottom from the edge to the content.
const ROOM := Vector4(26, 8, 26, 30)
const INNER := WIDTH - 52.0
const HEAD := 118.0
const STRIP_H := 46.0
const HEADING := 29
## Widest row of pieces.
const ROW := 225.0

var warning := RichTextLabel.new()
var _stack := VBoxContainer.new()
var _leaving := Control.new()
var _backing := Kit.Backing.new(ROOM)
var _tokens := FloatTokens.new()
var _shown: LocationState
var _threat_rows: Array[Control] = []
var _motion: Tween


func _ready() -> void:
	name = "LocationGlass"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 55
	custom_minimum_size.x = WIDTH
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var room := StyleBoxEmpty.new()
	room.content_margin_left = ROOM.x
	room.content_margin_top = ROOM.y
	room.content_margin_right = ROOM.z
	room.content_margin_bottom = ROOM.w
	add_theme_stylebox_override("panel", room)
	_stack.add_theme_constant_override("separation", 8)
	for part: Control in [_backing, _stack, _leaving, _tokens]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(part)
	warning.bbcode_enabled = true
	warning.fit_content = true
	warning.scroll_active = false
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.mouse_filter = MOUSE_FILTER_IGNORE
	# Without a width of its own the first text of a new window counts as one letter per line.
	warning.custom_minimum_size.x = INNER
	warning.size.x = INNER
	warning.add_theme_font_override("normal_font", Kit.UI.body)
	warning.add_theme_font_override("bold_font", HudSkin.count_font)
	warning.add_theme_font_size_override("normal_font_size", 15)
	warning.add_theme_font_size_override("bold_font_size", 18)
	hide()


func _exit_tree() -> void:
	if warning.get_parent() == null:
		warning.queue_free()


func present(game: GameController, loc: LocationState) -> void:
	var opens := not visible
	var freed := visible and _shown == loc and not _threat_rows.is_empty() and not loc.has_active_threat()
	if warning.get_parent() != null:
		warning.get_parent().remove_child(warning)
	_tokens.clear()
	if freed:
		_let_go()
	Kit.UI.clear(_stack)
	_threat_rows.clear()
	_shown = loc
	_backing.show_picture(load(loc.texture) if ResourceLoader.exists(loc.texture) else null, HEAD)
	_head(game, loc)
	_facts(game, loc)
	_people(game, loc)
	if loc.has_active_threat():
		_threat(loc.threat)
	var end := _stack.get_child_count()
	_end_of_turn(loc)
	if freed:
		for i in range(end, _stack.get_child_count()):
			var row := _stack.get_child(i) as Control
			row.modulate.a = 0.0
			row.create_tween().tween_property(row, "modulate:a", 1.0, 0.35).set_delay(0.30)
	warning.text = Text.danger_text(game, loc.index).strip_edges()
	warning.visible = not warning.text.is_empty()
	_stack.add_child(warning)
	_terms(loc)
	reset_size()
	if opens:
		_tokens.restart()
		_backing.settle()
		if _motion:
			_motion.kill()
		_motion = Kit.UI.reveal(self)


## The threat has gone while the window is open: it glides out to the right.
func _let_go() -> void:
	for row in _threat_rows:
		var at := row.position
		_stack.remove_child(row)
		_leaving.add_child(row)
		row.position = at
		row.size = Vector2(INNER, row.size.y)
		var way := row.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		way.tween_property(row, "position:x", at.x + 190.0, 0.6)
		way.tween_property(row, "modulate:a", 0.0, 0.5)
		way.chain().tween_callback(row.queue_free)


func _row(height: float) -> Control:
	var node := Control.new()
	node.custom_minimum_size = Vector2(INNER, height)
	node.mouse_filter = MOUSE_FILTER_IGNORE
	_stack.add_child(node)
	return node


func _head(game: GameController, loc: LocationState) -> void:
	var row := _row(104)
	Kit.shade(Kit.lettering(row, loc.name.to_upper(), Vector2(0, -2), 44, Kit.PAPER, 0, INNER - 26.0))
	var places := maxi(loc.slots, loc.tokens.size())
	var step := minf(45.0, ROW / maxi(1, places))
	var side := step - 6.0
	for i in places:
		var rect := Rect2(i * step, 57.0 + (39.0 - side) * 0.5, side, side)
		if i < loc.tokens.size():
			_tokens.add(HudSkin.picture(row, LocationView.TOKENS[loc.tokens[i]], rect), loc.tokens[i])
			continue
		_empty_place(row, rect.grow(-2.0))
		if i >= loc.slots - loc.blocked_slots:
			HudSkin.picture(row, preload("res://assets/textures/tokens/crisis.svg"), rect.grow(-5.0))
	var free := maxi(0, loc.free_slots())
	var text := "VOLL" if free == 0 else "1 PLATZ FREI" if free == 1 else "%d PLÄTZE FREI" % free
	var x := places * step + 8.0
	Kit.shade(Kit.lettering(row, text, Vector2(x, 64), 21, Kit.CORAL if free == 0 else Kit.PAPER, 1, INNER - x))
	if game.crisis_tokens.has(loc):
		_fact(preload("res://assets/textures/tokens/crisis.svg"), "%d %s hier" % [game.crisis_tokens[loc], "Krise" if game.crisis_tokens[loc] == 1 else "Krisen"], Kit.GOLD)
	for token: Dictionary in PlaceTokens.at(game, loc):
		_fact(token.icon, "%s. %s" % [token.name, token.text], Kit.CORAL if token.alarm else Kit.GOLD)
	for marker: Dictionary in PlaceTokens.on_enemies(game, loc):
		_fact(marker.icon, marker.text, Kit.GOLD)


static func _empty_place(parent: Control, rect: Rect2) -> void:
	var hole := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.11, 0.62)
	style.border_color = Color(0.66, 0.85, 1.0, 0.75)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	hole.add_theme_stylebox_override("panel", style)
	hole.mouse_filter = MOUSE_FILTER_IGNORE
	hole.position = rect.position
	hole.size = rect.size
	parent.add_child(hole)


func _fact(icon: Texture2D, text: String, color: Color) -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 9)
	_stack.add_child(line)
	if icon != null:
		var picture := TableStyle.icon(icon, 28)
		picture.mouse_filter = MOUSE_FILTER_IGNORE
		line.add_child(picture)
	var label := Kit.body(line, text, INNER - (37.0 if icon != null else 0.0), 15, color)
	label.size_flags_vertical = SIZE_SHRINK_CENTER


## Special rules at this place.
func _facts(game: GameController, loc: LocationState) -> void:
	var rules := game.challenges
	if rules.press.has(loc):
		_fact(preload("res://assets/textures/tokens/journalist.svg"), "%d Journalisten vor Ort. Nur Bewegung bleibt unbemerkt." % rules.press[loc], Kit.GOLD)
	if rules.links.has(loc):
		var owner: HeroState = rules.links[loc]
		_fact(load("res://assets/textures/tokens/risk%d.svg" % (owner.index + 1)), "%s erleidet bei Überlauf 1 Schaden." % owner.name, Kit.CORAL)
	if loc.plan_number > 0:
		_fact(null, "Plan %d" % loc.plan_number, Kit.GOLD)
	if not loc.marked_slots.is_empty():
		_fact(null, "Markierte Zivilisten ×%d" % loc.marked_slots.size(), Kit.GOLD)
	if game.crisis_tokens.has(loc) and game.villain.protected_by_location_crises:
		_fact(null, "Erst alle Personen entfernen. Dann 1 Krise mit Angriff oder Heldentat entfernen.", Kit.GOLD)


func _people(game: GameController, loc: LocationState) -> void:
	var actors: Array = game.heroes_at(loc.index).filter(func(h: HeroState) -> bool: return not h.eliminated)
	if game.villain.in_play and game.villain.location == loc.index:
		actors.append(game.villain)
	if game.six:
		actors.append_array(game.six.at(loc.index))
	if actors.is_empty():
		return
	var row := _row(38)
	var names := PackedStringArray()
	var step := minf(42.0, 150.0 / actors.size())
	for i in actors.size():
		var actor: Variant = actors[i]
		var face := HudSkin.Portrait.new(actor.id, not actor is HeroState)
		face.position = Vector2(i * step, (38.0 - minf(38.0, step)) * 0.5)
		face.scale = Vector2.ONE * minf(38.0, step) / 78.0
		row.add_child(face)
		if actor is HeroState and game.challenges.exposure.has(actor):
			names.append("%s (%d/3 Fotos)" % [actor.name, game.challenges.exposure[actor]])
		else:
			names.append("%s (%d LP)" % [actor.name, actor.health] if actor is SixEncounter.Member else str(actor.name))
	var x := step * actors.size() + 8.0
	var label := Kit.UI.paragraph(row, " · ".join(names), Vector2(x, 0), INNER - x, 14, Kit.SOFT)
	row.custom_minimum_size.y = maxf(38.0, label.size.y)
	label.position.y = (row.custom_minimum_size.y - label.size.y) * 0.5


## A strip reaches a little further than the text below it.
func _heading(row: Control, colors: Array, text: String, color: Color, room := 0.0) -> void:
	Kit.strip(row, Rect2(-12, 0, INNER + 24, STRIP_H), colors)
	Kit.lettering(row, text, Vector2(46, 4), HEADING, color, 0, room)


func _threat(card: ThreatCard) -> void:
	var row := _row(STRIP_H)
	var fields: Array[String] = card.fields()
	var step := minf(38.0, 170.0 / maxi(1, fields.size()))
	var used := 96.0 if card.henchman else step * fields.size()
	_heading(row, Kit.THREAT, card.name.to_upper(), Kit.PAPER, INNER - 46.0 - used - 8.0)
	_tokens.add(HudSkin.picture(row, preload("res://assets/textures/tokens/threat.svg"), Rect2(0, 7, 33, 33)), "threat")
	if card.henchman:
		HudSkin.picture(row, HudSkin.art("life"), Rect2(INNER - 92, 8, 30, 30))
		var life := Kit.lettering(row, "%d/%d" % [card.remaining_health(), int(card.requirements.values().front())], Vector2.ZERO, 27)
		life.position = Vector2(INNER - 2 - life.size.x, STRIP_H * 0.5 - life.size.y * 0.5 - 1.0)
	else:
		_symbols(row, card, fields, step)
	_threat_rows.append(row)
	var tag := _row(22)
	var plate := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.64, 0.30, 1.0, 0.26)
	style.skew = Vector2(0.2, 0)
	style.set_corner_radius_all(2)
	plate.add_theme_stylebox_override("panel", style)
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	tag.add_child(plate)
	var word := Kit.lettering(tag, card.trigger_text().to_upper(), Vector2(10, 0), 16, Color("#dcbcff"), 1, INNER - 20.0)
	plate.size = Vector2(word.size.x + 20.0, 22)
	word.position.y = 11.0 - word.size.y * 0.5 - 1.0
	_threat_rows.append(tag)
	if not card.text.is_empty():
		_threat_rows.append(Kit.body(_stack, card.text, INNER))


## Every printed field: what lies there floats, the others are pale.
func _symbols(row: Control, card: ThreatCard, fields: Array[String], step: float) -> void:
	var covered := card.covered()
	var side := minf(34.0, step - 2.0)
	for i in fields.size():
		var picture: Texture2D = ActionArt.ICONS.get(fields[i], ActionArt.ICONS.special)
		var icon := HudSkin.picture(row, picture, Rect2(INNER - (fields.size() - i) * step + (step - side) * 0.5, (STRIP_H - side) * 0.5, side, side))
		if i not in covered:
			icon.modulate = Color(0.86, 0.80, 1.0, 0.50)
		elif SymbolShape.OUTLINES.has(fields[i]):
			_tokens.add(icon, fields[i])


func _end_of_turn(loc: LocationState) -> void:
	var free := loc.end_of_turn_available()
	var secret := EndSecrets.hides(loc)
	var row := _row(STRIP_H)
	_heading(row, Kit.FREE if free else Kit.LOCKED, "ZUGENDE", Kit.PAPER if free else Kit.SOFT)
	HudSkin.picture(row, HudSkin.art("check" if free else "lock"), Rect2(5, 11, 24, 24))
	var state := "? ? ?" if secret else "FREI" if free else "NACH DER BEDROHUNG" if loc.has_active_threat() else "GESPERRT"
	var mark := Kit.lettering(row, state, Vector2.ZERO, HEADING if secret else 18, Color("#8dffce") if free else Color("#8fb4d6"), 1)
	mark.position = Vector2(INNER - 2 - mark.size.x, STRIP_H * 0.5 - mark.size.y * 0.5 - 1.0)
	var text := Text.end_text(loc)
	if not text.is_empty() and not (secret and loc.has_active_threat()):
		Kit.body(_stack, text, INNER, 16, Kit.PAPER if free else Kit.SOFT)


## The game terms in the texts above. What a threat is, the window shows by itself.
func _terms(loc: LocationState) -> void:
	var source := warning.text
	if not EndSecrets.hides(loc):
		source = Text.end_text(loc) + "\n" + source
	if loc.has_active_threat():
		source = loc.threat.text + "\n" + source
	var explained := Glossary.lines(source, 2, ["Bedrohung"])
	if not explained.is_empty():
		Kit.UI.paragraph(_stack, explained, Vector2.ZERO, INNER, 13, Kit.MUTED).custom_minimum_size.x = INNER
