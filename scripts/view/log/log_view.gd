class_name LogView
extends ScrollContainer
## The readable log (MatchLog) as a list of turns, the newest on top. Turns that have not
## changed keep their controls, so a refresh costs only what is new.

const ICONS := {
	Sym.MOVE: "move_sticker", Sym.ATTACK: "attack_sticker", Sym.HEROIC: "heroic_sticker", Sym.WILD: "wild_sticker",
	"special": "special_sticker", "masterplan": "masterplan", "life": "life", "check": "check", "card": "mark", "place": "target",
}
const TOKENS := {
	"thug": preload("res://assets/textures/tokens/thug.svg"), "civilian": preload("res://assets/textures/tokens/civilian.svg"),
	"bam": preload("res://assets/textures/tokens/bam.svg"), "crisis": preload("res://assets/textures/tokens/crisis.svg"),
}
const TONES := {
	"bam": Color("#ffd54f"), "bad": Color("#ff8f88"), "good": Color("#8fe39a"), "warn": Color("#ffbb66"), "quiet": Color("#9fb4cc"),
}
const FONT_SIZE := 18

var _game: GameController
var _list: VBoxContainer
## Of every turn, oldest first: [stamp, control].
var _shown: Array = []
var _lines := -1
var _last := ""


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	# Room for the bar, which lies over the content.
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_theme_constant_override("margin_right", 20)
	room.add_child(_list)
	add_child(room)
	HudSkin.scrollbar(get_v_scroll_bar())


func present(game: GameController) -> void:
	var last: String = game.log_lines.back() if not game.log_lines.is_empty() else ""
	if _game == game and _lines == game.log_lines.size() and _last == last:
		return
	_game = game
	_lines = game.log_lines.size()
	_last = last
	var sections := MatchLog.sections(game.log_lines)
	# An undo shortens the log.
	while _shown.size() > sections.size():
		_forget(_shown.size() - 1)
	for i in sections.size():
		var stamp := sections[i].stamp()
		if i < _shown.size():
			if _shown[i][0] == stamp:
				continue
			_shown[i][1].free()
		else:
			_shown.append([])
		var block := _section(sections[i])
		_shown[i] = [stamp, block]
		_list.add_child(block)
		_list.move_child(block, _place(i))
	_settle()


## All turns stand in the list.
func _settle() -> void:
	pass


## The controls stand newest first.
func _place(index: int) -> int:
	var later := 0
	for i in range(index + 1, _shown.size()):
		if not _shown[i].is_empty() and is_instance_valid(_shown[i][1]):
			later += 1
	return later


func _forget(index: int) -> void:
	_shown[index][1].free()
	_shown.remove_at(index)


func _section(section: MatchLog.Section) -> Control:
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 4)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 40
	head.add_theme_constant_override("separation", 10)
	block.add_child(head)
	var id := _actor_id(section.actor)
	if not id.is_empty():
		var seat := Control.new()
		seat.custom_minimum_size = Vector2(40, 40)
		seat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var face := HudSkin.Portrait.new(id, section.kind == "villain")
		face.scale = Vector2.ONE * 40.0 / 78.0
		seat.add_child(face)
		head.add_child(seat)
	var color := HudSkin.PAPER
	match section.kind:
		"hero": color = _hero_color(section.actor)
		"villain": color = Color("#ff8a80")
		"setup": color = TableStyle.MUTED
		"end": color = TableStyle.GOLD
	var title := TableStyle.title(section.title.to_upper(), 22, color)
	title.add_theme_font_override("font", HudSkin.italic)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(title)
	if section.number > 0:
		var number := TableStyle.title("ZUG %d" % section.number, 15, TableStyle.MUTED)
		number.add_theme_font_override("font", HudSkin.heading)
		number.size_flags_vertical = Control.SIZE_FILL
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head.add_child(number)
	var rule := ColorRect.new()
	rule.color = Color(color, 0.55)
	rule.custom_minimum_size.y = 2
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(rule)
	for entry in section.entries:
		block.add_child(_entry(entry))
	return block


func _entry(entry: MatchLog.Entry) -> Control:
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.85, 0.12, 0.1, 0.34) if entry.tone == "bam" else Color.TRANSPARENT
	back.set_corner_radius_all(6)
	back.content_margin_left = 6
	back.content_margin_right = 8
	back.content_margin_top = 4 if entry.tone == "bam" else 1
	back.content_margin_bottom = back.content_margin_top
	row.add_theme_stylebox_override("panel", back)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var picture := TableStyle.icon(_icon(entry.icon), 28)
	picture.custom_minimum_size = Vector2(28, 26)
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(picture)
	var text := Label.new()
	text.text = entry.text
	text.add_theme_font_override("font", TableStyle.body_font)
	text.add_theme_font_size_override("font_size", FONT_SIZE + (2 if entry.tone == "bam" else 0))
	text.add_theme_color_override("font_color", TONES.get(entry.tone, TableStyle.PAPER))
	text.add_theme_constant_override("line_spacing", -5)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(text)
	for symbol in entry.symbols:
		var sign := TableStyle.icon(_icon(symbol), 24)
		sign.custom_minimum_size = Vector2(24, 24)
		sign.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(sign)
	return row


static func _icon(key: String) -> Texture2D:
	if TOKENS.has(key):
		return TOKENS[key]
	if key == "overflow":
		return TOKENS.thug
	return HudSkin.art(ICONS[key]) if ICONS.has(key) else null


func _actor_id(title: String) -> String:
	for hero: HeroState in _game.heroes:
		if hero.name == title:
			return hero.id
	return _game.villain.id if _game.villain.name == title else ""


func _hero_color(title: String) -> Color:
	for hero: HeroState in _game.heroes:
		if hero.name == title:
			return hero.color.lightened(0.25)
	return HudSkin.PAPER
