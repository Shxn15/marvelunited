extends PanelContainer
## Board readout. Use the same tokens, colours and portraits as the board.
const Glossary := preload("res://scripts/view/glossary.gd")
const UI := preload("res://scripts/view/match_ui.gd")
const Text := preload("res://scripts/view/hud_text.gd")
const WIDTH := 410
const INNER := WIDTH - 44
var _stack := VBoxContainer.new()
var warning := RichTextLabel.new()
var _motion: Tween


func _ready() -> void:
	name = "LocationInspector"
	UI.panel(self)
	get_theme_stylebox("panel").set_content_margin_all(22)
	custom_minimum_size.x = WIDTH
	z_index = 55
	_stack.add_theme_constant_override("separation", 7)
	_stack.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_stack)
	warning.bbcode_enabled = true
	warning.fit_content = true
	warning.scroll_active = false
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.mouse_filter = MOUSE_FILTER_IGNORE
	warning.add_theme_font_override("normal_font", UI.body)
	warning.add_theme_font_override("bold_font", HudSkin.count_font)
	warning.add_theme_font_size_override("normal_font_size", 15)
	warning.add_theme_font_size_override("bold_font_size", 18)
	add_child(warning)
	hide()


func _row(height: int) -> Control:
	var node := Control.new()
	node.custom_minimum_size = Vector2(INNER, height)
	node.mouse_filter = MOUSE_FILTER_IGNORE
	_stack.add_child(node)
	return node


func _body(text: String, tint := HudSkin.PAPER) -> void:
	if text.is_empty():
		return
	var line := UI.paragraph(_stack, text, Vector2.ZERO, INNER, 16, tint)
	line.custom_minimum_size.x = INNER


## The game terms in the texts above, explained in one line each (glossary.gd).
func _terms(text: String) -> void:
	var explained := Glossary.lines(text)
	if explained.is_empty():
		return
	var head := _row(20)
	UI.rule(head, 0, INNER, TableStyle.MUTED, 0)
	UI.title(head, "BEGRIFFE", Rect2(0, 4, INNER, 16), 13, TableStyle.MUTED)
	UI.paragraph(_stack, explained, Vector2.ZERO, INNER, 13, TableStyle.MUTED).custom_minimum_size.x = INNER


func _stat(row: Control, x: int, icon: Texture2D, amount: String, color: Color) -> void:
	HudSkin.picture(row, icon, Rect2(x, 2, 32, 32))
	UI.title(row, amount, Rect2(x + 39, 0, 54, 36), 23, color)


func _occupancy(game: GameController, loc: LocationState) -> void:
	var head := _row(32)
	UI.title(head, loc.name.to_upper(), Rect2(0, 0, 283, 32), 26)
	var free := maxi(0, loc.free_slots())
	UI.title(head, "%d / %d" % [loc.slots - free, loc.slots], Rect2(290, 0, 76, 32),
		22, UI.CORAL if free == 0 else UI.SKY, true)
	var row := _row(36)
	_stat(row, 0, LocationView.TOKENS[Sym.CIVILIAN], str(loc.count(Sym.CIVILIAN)), UI.SKY)
	_stat(row, 75, LocationView.TOKENS[Sym.THUG], str(loc.count(Sym.THUG)), UI.CORAL)
	if game.crisis_tokens.has(loc):
		_stat(row, 150, preload("res://assets/textures/tokens/crisis.svg"), str(game.crisis_tokens[loc]), UI.GOLD)
	UI.title(row, "%d FREI" % free if free > 0 else "VOLL", Rect2(284, 0, 82, 36),
		17, UI.SKY if free > 0 else UI.CORAL, true)
	var rules := game.challenges
	if rules.press.has(loc):
		_stat(row, 218, preload("res://assets/textures/tokens/journalist.svg"), str(rules.press[loc]), UI.GOLD)
		_body("Journalisten vor Ort. Nur Bewegung bleibt unbemerkt.", UI.GOLD)
	if rules.links.has(loc):
		var owner: HeroState = rules.links[loc]
		var linked := _row(34)
		HudSkin.picture(linked, load("res://assets/textures/tokens/risk%d.svg" % (owner.index+1)), Rect2(0,0,34,34))
		UI.title(linked, "%s erleidet bei Überlauf 1 Schaden." % owner.name, Rect2(43,0,321,34), 18, UI.CORAL)
	for token: Dictionary in PlaceTokens.at(game, loc):
		var line := _row(34)
		HudSkin.picture(line, token.icon, Rect2(0,0,34,34))
		UI.title(line, token.name, Rect2(43,0,321,34), 18, UI.CORAL if token.alarm else UI.GOLD)
		_body(token.text, UI.CORAL if token.alarm else UI.GOLD)
	for marker: Dictionary in PlaceTokens.on_enemies(game, loc):
		_body(marker.text, UI.GOLD)
	if loc.plan_number > 0:
		_body("Plan %d" % loc.plan_number, UI.GOLD)
	if not loc.marked_slots.is_empty():
		_body("Markierte Zivilisten ×%d" % loc.marked_slots.size(), UI.GOLD)
	if game.crisis_tokens.has(loc) and game.villain.protected_by_location_crises:
		_body("Erst alle Personen entfernen. Dann 1 Krise mit Angriff oder Heldentat entfernen.", UI.GOLD)
	var actors: Array = game.heroes_at(loc.index).filter(func(h): return not h.eliminated)
	if game.villain.in_play and game.villain.location == loc.index:
		actors.append(game.villain)
	if game.six:
		actors.append_array(game.six.at(loc.index))
	if actors.is_empty():
		return
	var people := _row(42)
	var names := PackedStringArray()
	var step := minf(46.0, 155.0 / actors.size())
	for i in actors.size():
		var actor: Variant = actors[i]
		var face := HudSkin.Portrait.new(actor.id, not actor is HeroState)
		face.position = Vector2(i * step, (42 - minf(41, step)) * 0.5)
		face.scale = Vector2.ONE * minf(41, step) / 78.0
		people.add_child(face)
		if actor is HeroState and rules.exposure.has(actor):
			names.append("%s (%d/3 Fotos)" % [actor.name, rules.exposure[actor]])
			continue
		names.append("%s (%d LP)" % [actor.name, actor.health] if actor is SixEncounter.Member else actor.name)
	var x := step * actors.size() + 8
	var label := UI.paragraph(people, " · ".join(names), Vector2(x, 0), INNER - x, 14, TableStyle.MUTED)
	people.custom_minimum_size.y = maxf(42, label.size.y)
	label.position.y = (people.custom_minimum_size.y - label.size.y) * 0.5


func _threat(card: ThreatCard) -> void:
	var row := _row(42)
	UI.rule(row, 0, INNER, UI.GOLD, 0)
	HudSkin.picture(row, preload("res://assets/textures/tokens/threat.svg"), Rect2(0, 10, 30, 30))
	var width := 79 * card.requirements.size()
	UI.title(row, card.name.to_upper(), Rect2(38, 9, INNER - width - 43, 32), 21, UI.GOLD)
	var x := INNER - width
	for symbol in card.requirements:
		var texture: Texture2D = HudSkin.art("life") if card.henchman else ActionArt.ICONS.get(symbol, ActionArt.ICONS.special)
		HudSkin.picture(row, texture, Rect2(x, 9, 31, 31))
		var count := card.remaining_health() if card.henchman else int(card.progress[symbol])
		UI.title(row, "%d/%d" % [count, card.requirements[symbol]], Rect2(x + 35, 9, 42, 31), 19)
		x += 79
	var caption := _row(21)
	UI.title(caption, card.trigger_text().to_upper(), Rect2(0, 0, INNER, 21), 17, UI.CORAL)
	_body(card.text)


func present(game: GameController, loc: LocationState) -> void:
	if warning.get_parent() != null:
		warning.get_parent().remove_child(warning)
	UI.clear(_stack)
	_occupancy(game, loc)
	if loc.has_active_threat():
		_threat(loc.threat)
	var locked := not loc.end_of_turn_available()
	var title := _row(31)
	var color := TableStyle.MUTED if locked else Color("#81e6b6")
	UI.rule(title, 0, INNER, color, 0)
	HudSkin.picture(title, HudSkin.art("lock" if locked else "check"), Rect2(1, 9, 22, 22))
	var hint := "ZUGENDE" if not locked else "ZUGENDE GESPERRT"
	if loc.has_active_threat():
		hint = "ZUGENDE NACH BESEITIGUNG"
	UI.title(title, hint, Rect2(32, 8, INNER - 32, 23), 18, color)
	_body(Text.end_text(loc), TableStyle.MUTED if locked else HudSkin.PAPER)
	_stack.add_child(warning)
	warning.text = Text.danger_text(game, loc.index).strip_edges()
	warning.visible = not warning.text.is_empty()
	var source := Text.end_text(loc) + "\n" + warning.text
	if loc.has_active_threat():
		source = loc.threat.text + "\n" + source
	_terms(source)
	reset_size()
	if not visible:
		if _motion:
			_motion.kill()
		_motion = UI.reveal(self)
