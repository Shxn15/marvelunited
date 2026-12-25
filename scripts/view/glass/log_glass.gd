class_name LogGlass
extends LogView
## WIP "Leiste und Knöpfe aus Glas" (WipSettings.GLASS_HUD): the log as a window of glass. One
## strip per turn in the colour of its hero, what happened in a few words with the game pieces
## as 3D pictures, the place below it. The last turns are open, older ones show in one line what
## their card brought; a click opens them.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const WIDTH := 420.0
const INNER := WIDTH - 34.0 - 16.0
const OPEN_TURNS := 2
const STRIP := 42.0
const FOLDED := 36.0
const BAM := [Color("#7a1020"), Color("#ff4a55")]
const GOOD := Color("#a9f0c0")

var _prints := TokenPrints.new()
## Turn -> open or not, once it was clicked.
var _chosen := {}


func _init() -> void:
	super()
	add_child(_prints)
	_list.add_theme_constant_override("separation", 6)
	(_list.get_parent() as MarginContainer).add_theme_constant_override("margin_right", 16)


## The window around the list.
static func frame(panel: PanelContainer) -> void:
	var room := StyleBoxEmpty.new()
	room.content_margin_left = 17
	room.content_margin_right = 17
	room.content_margin_top = 4
	room.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", room)
	var ground := Control.new()
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(ground)
	var pane := GlassPane.new(Rect2(), {"corner": 22.0, "reach": 80.0, "solid": 0.95})
	ground.add_child(pane)
	var fit := func() -> void: pane.lay(Rect2(-ground.position, panel.size))
	panel.resized.connect(fit)
	ground.item_rect_changed.connect(fit)


static func headline(title: Label) -> void:
	title.add_theme_font_override("font", Kit.Art._type(0))
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Kit.PAPER)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.custom_minimum_size.y = 50


func _section(section: MatchLog.Section) -> Control:
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 5)
	var tone := TableStyle.MUTED
	match section.kind:
		"hero": tone = _hero_color(section.actor)
		"villain": tone = Color("#ff4a55")
		"end": tone = Kit.GOLD
	var key := section.number if section.number > 0 else -1 if section.kind == "setup" else -2
	for open: bool in [true, false]:
		var head := _head(section, tone, open)
		head.pressed.connect(func() -> void:
			_chosen[key] = not open
			_settle())
		block.add_child(head)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	block.add_child(body)
	for entry in _merged(section.entries):
		body.add_child(_entry(entry))
	block.set_meta("key", key)
	return block


## The same at several places becomes one entry with all of them.
static func _merged(entries: Array[MatchLog.Entry]) -> Array[MatchLog.Entry]:
	var result: Array[MatchLog.Entry] = []
	for entry in entries:
		var last: MatchLog.Entry = result.back() if not result.is_empty() else null
		if last == null or entry.where.is_empty() or last.where.is_empty() or last.kind != entry.kind:
			result.append(entry)
			continue
		var both := MatchLog.Entry.new()
		both.kind = entry.kind
		both.icon = entry.icon
		both.tone = entry.tone
		both.amount = last.amount + entry.amount
		both.brief = MatchLog.brief_of(both.kind, both.amount)
		both.where = "%s  ·  %s" % [_spot(last), _spot(entry)]
		result[-1] = both
	return result


static func _spot(entry: MatchLog.Entry) -> String:
	return entry.where if entry.amount == 1 or "  ·  " in entry.where else "%s ×%d" % [entry.where, entry.amount]


## The last turns are open unless somebody closed them, older ones the other way round.
func _settle() -> void:
	for i in _shown.size():
		var block: Control = _shown[i][1]
		var open: bool = _chosen.get(block.get_meta("key"), i >= _shown.size() - OPEN_TURNS)
		block.get_child(0).visible = open
		block.get_child(1).visible = not open
		block.get_child(2).visible = open


func _head(section: MatchLog.Section, tone: Color, open: bool) -> Button:
	var high := STRIP if open else FOLDED
	var head := Button.new()
	head.flat = true
	head.focus_mode = Control.FOCUS_NONE
	head.custom_minimum_size = Vector2(INNER, high)
	head.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		head.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var strip := Kit.strip(head, Rect2(0, 0, INNER, high), [tone.darkened(0.72), tone] if open else [Color("#101f36"), tone.darkened(0.25)])
	head.draw.connect(func() -> void: strip.modulate = Color(1.35, 1.35, 1.35) if head.is_hovered() else Color.WHITE)
	var id := _actor_id(section.actor)
	var x := 14.0
	if not id.is_empty():
		var face := HudSkin.Portrait.new(id, section.kind == "villain")
		face.position = Vector2(9, 3)
		face.scale = Vector2.ONE * (high - 6.0) / 78.0
		head.add_child(face)
		x = high + 14.0
	var number := Kit.lettering(head, "ZUG %d" % section.number if section.number > 0 else "", Vector2.ZERO, 15, Kit.PAPER if open else Kit.SOFT, 1)
	number.position = Vector2(INNER - 34.0 - number.size.x, (high - number.size.y) * 0.5)
	var sign := HudSkin.picture(head, preload("res://assets/gui/glass/next.png"), Rect2(INNER - 25, high * 0.5 - 7, 14, 14))
	sign.pivot_offset = Vector2(7, 7)
	sign.rotation = PI * 0.5 if open else 0.0
	sign.modulate = Kit.SOFT
	if open or id.is_empty():
		Kit.lettering(head, section.title.to_upper(), Vector2(x, 5.0 if open else 3.0), 25 if open else 20, Kit.PAPER, 0, number.position.x - x - 10.0)
		return head
	for entry in section.entries:
		if entry.tone == "bam":
			HudSkin.picture(head, TOKENS.bam, Rect2(x - 1, 7, 34, 22))
			x += 42.0
		for kind: String in entry.gives:
			if x > number.position.x - 58.0:
				break
			_picture(head, kind, Rect2(x, 4, 28, 28))
			Kit.lettering(head, "×%d" % entry.gives[kind], Vector2(x + 29, 8), 17)
			x += 58.0
	return head


func _picture(parent: Control, kind: String, rect: Rect2) -> TextureRect:
	var solid := TokenPrints.has(kind)
	var picture := HudSkin.picture(parent, _prints.print_of(kind) if solid else _icon(kind), rect if solid else rect.grow(-2.0))
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return picture


func _entry(entry: MatchLog.Entry) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	if not entry.symbols.is_empty():
		_played(row, entry)
		return row
	if entry.tone == "bam":
		return _bam(entry)
	var seat := Control.new()
	seat.custom_minimum_size = Vector2(42, 34)
	seat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(seat)
	if TokenPrints.has(_solid(entry)):
		_picture(seat, _solid(entry), Rect2(6, -1, 38, 38))
	elif _icon(entry.icon) != null:
		_picture(seat, entry.icon, Rect2(8, 2, 32, 32))
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", -2)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lines)
	var color: Color = GOOD if entry.tone == "good" else TONES.get(entry.tone, Kit.PAPER)
	var words := Kit.body(lines, entry.text if entry.brief.is_empty() else entry.brief, INNER - 62.0, 17, color)
	words.add_theme_constant_override("line_separation", 0)
	if not entry.brief.is_empty() and not entry.where.is_empty():
		Kit.body(lines, entry.where, INNER - 62.0, 14, Kit.SOFT)
	return row


## The piece that stands for an entry: whoever was beaten or rescued, not the symbol that did it.
static func _solid(entry: MatchLog.Entry) -> String:
	match entry.kind.get_slice(" ", 0):
		"beat": return Sym.DOOMBOT if entry.kind.ends_with("Doombot") else Sym.THUG
		"rescue": return Sym.CIVILIAN
		"overflow": return Sym.THUG
	return "threat" if entry.icon == "check" else entry.icon


func _bam(entry: MatchLog.Entry) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := Kit.body(box, entry.text.trim_prefix("BAM! "), INNER - 86.0, 16)
	words.position = Vector2(76, 4)
	var high := maxf(46.0, words.get_content_height() + 10.0)
	box.custom_minimum_size = Vector2(INNER, high)
	var strip := Kit.strip(box, Rect2(2, 0, INNER - 4, high), BAM)
	box.move_child(strip, 0)
	var sign := HudSkin.picture(box, TOKENS.bam, Rect2(12, high * 0.5 - 17, 50, 34))
	words.resized.connect(func() -> void:
		var needs := maxf(46.0, words.size.y + 10.0)
		box.custom_minimum_size.y = needs
		strip.size.y = needs
		(strip.material as ShaderMaterial).set_shader_parameter("dim", strip.size)
		sign.position.y = needs * 0.5 - 17.0)
	return box


## The symbols of a card and, apart from them, those of the card before.
func _played(row: Control, entry: MatchLog.Entry) -> void:
	row.custom_minimum_size.y = 38
	var own := entry.symbols.size() - entry.shared
	var line := Control.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var x := 8.0
	var step := minf(38.0, 230.0 / entry.symbols.size())
	for part: Array in [["KARTE", entry.symbols.slice(0, own)], ["GETEILT", entry.symbols.slice(own)]]:
		if part[1].is_empty():
			continue
		x += Kit.lettering(line, part[0], Vector2(x, 9), 15, Kit.SOFT, 1).size.x + 9.0
		for symbol: String in part[1]:
			_picture(line, symbol, Rect2(x, 0, 38, 38))
			x += step
		x += 14.0
