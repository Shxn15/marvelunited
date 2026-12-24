class_name ChoiceTray
extends Control
## WIP "Helden als Porträts" and "Symbole anklicken" (WipSettings.HERO_PICK, SYMBOL_PICK): the
## answers of a question as pictures above the hand. A hero is the portrait with the number of
## hand cards, a symbol a small tile with its sticker, a person one with the token that lies on
## the table. The question above them and the way to the rules belong to the ChoiceStage.

signal picked(option: int)
## The answer below the mouse, -1 when it leaves.
signal aimed(option: int)

const PERSONS := {
	Sym.CIVILIAN: LocationView.TOKENS[Sym.CIVILIAN], Sym.THUG: LocationView.TOKENS[Sym.THUG],
	Sym.DOOMBOT: LocationView.TOKENS[Sym.DOOMBOT], ChoiceSpots.MARKED: LocationView.TOKENS[Sym.CIVILIAN],
	ChoiceSpots.THREAT: preload("res://assets/textures/tokens/threat.svg"),
}
const CRISIS := preload("res://assets/textures/tokens/crisis.svg")
## Edge of a portrait and of the picture on a tile.
const FACE := 102.0
const SIGN := 64.0
## The name covers the lower edge of the portrait by this much.
const OVER := 13.0
const GAP := 12.0
const NARROW := 112.0
const WIDE := 176.0
## So far the hand goes down to leave the table free; it still shows its symbols for a
## question about symbols.
const HAND_FOR_HEROES := 76.0
const HAND_FOR_SYMBOLS := 28.0

var _row: Control
## Option -> its button.
var _answers := {}
var _lit := -1


func _init() -> void:
	name = "ChoiceTray"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The pictures of `map`, or none. `mute`: only to look at (replay viewer).
func fill(map: ChoiceMap, game: GameController, mute := false) -> void:
	clear()
	if map.pictures.is_empty():
		return
	_row = Control.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	var plates: Array[PanelContainer] = []
	var cell := Vector2(NARROW, 0)
	for picture: ChoiceMap.Picture in map.pictures:
		plates.append(_plate(picture, game))
		cell = cell.max(plates[-1].size)
	var above := FACE - OVER if map.pictures[0].hero != null else 0.0
	size = Vector2(plates.size() * (cell.x + GAP) - GAP, above + cell.y)
	for i in plates.size():
		var picture := map.pictures[i]
		var button := _answer(picture, Vector2(cell.x, size.y))
		button.position.x = i * (cell.x + GAP)
		button.add_child(plates[i])
		if picture.hero == null:
			# All tiles are equally large, a name is as wide as it needs.
			plates[i].size = cell
		plates[i].position = Vector2(roundf((cell.x - plates[i].size.x) * 0.5), above)
		if mute:
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		TapFeel.arrive(button, Vector2(0, 40), 0.9, 0.035 * i)
		_answers[picture.option] = button


func filled() -> bool:
	return _row != null


## The question is gone: the picture of the answer lights up once more, the others go at once.
func clear(option := -1) -> void:
	if _row == null:
		return
	var row := _row
	var chosen: Button = _answers.get(option)
	_row = null
	_answers.clear()
	_lit = -1
	for button: Button in row.get_children():
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.visible = button == chosen
	if chosen == null:
		row.queue_free()
		return
	chosen.modulate = Color(1.6, 1.6, 1.6)
	var fade := row.create_tween()
	fade.tween_property(chosen, "modulate", Color.WHITE, 0.1)
	fade.tween_property(row, "modulate:a", 0.0, 0.16)
	fade.tween_callback(row.queue_free)


## The answer that is pointed at, here or on the table.
func light(option: int) -> void:
	for one: int in [_lit, option]:
		var button: Button = _answers.get(one)
		if button != null:
			var glow: Control = button.get_node("Glow")
			glow.create_tween().tween_property(glow, "modulate:a", 1.0 if one == option else 0.0, 0.1)
			var title: Label = button.get_node("Plate/Lines/Title")
			title.add_theme_color_override("font_color", TableStyle.GOLD if one == option else HudSkin.PAPER)
	_lit = option


func _answer(picture: ChoiceMap.Picture, cell: Vector2) -> Button:
	var button := Button.new()
	button.name = "Answer%d" % picture.option
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_row.add_child(button)
	button.size = cell
	if picture.hero == null:
		button.add_child(_glow(picture, Rect2(Vector2.ZERO, cell).grow(-5)))
	else:
		var box := Rect2((cell.x - FACE) * 0.5, 0, FACE, FACE)
		button.add_child(_glow(picture, box.grow(-7)))
		var face := HudSkin.Portrait.new(picture.hero.id, picture.deed == ChoiceSpots.HARM)
		face.scale = box.size / face.size
		face.position = box.position
		button.add_child(face)
	button.mouse_entered.connect(func() -> void: aimed.emit(picture.option))
	button.mouse_exited.connect(func() -> void:
		if _lit == picture.option:
			aimed.emit(-1))
	TapFeel.give(button, Vector2(0, -8), 1.1)
	button.pressed.connect(func() -> void: picked.emit(picture.option))
	return button


func _glow(picture: ChoiceMap.Picture, box: Rect2) -> Panel:
	var tint: Color = PickArrow.TINTS[picture.deed]
	var light := StyleBoxFlat.new()
	light.bg_color = Color(tint, 0.8)
	light.set_corner_radius_all(16)
	light.shadow_color = Color(tint, 0.8)
	light.shadow_size = 20
	var glow := Panel.new()
	glow.name = "Glow"
	glow.add_theme_stylebox_override("panel", light)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.position = box.position
	glow.size = box.size
	glow.modulate.a = 0.0
	return glow


func _sign(picture: ChoiceMap.Picture) -> Control:
	if picture.symbol == ChoiceSpots.CARD:
		return Pile.new(picture.owner)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art: Texture2D = PERSONS.get(picture.symbol)
	var icon := HudSkin.picture(holder, art if art != null else HudSkin.art(picture.symbol + "_sticker"), Rect2(0, 0, SIGN, SIGN))
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if picture.symbol == ChoiceSpots.MARKED:
		HudSkin.picture(holder, CRISIS, Rect2(SIGN * 0.62, -4, SIGN * 0.42, SIGN * 0.42))
	return holder


## The name of a hero, or a whole tile with its picture. Below the name what else the answer
## says, in the colour of what happens; for a hero also how many cards are left to lose.
func _plate(picture: ChoiceMap.Picture, game: GameController) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.name = "Plate"
	HudSkin.plate(plate, Vector4(12, 3, 12, 6) if picture.hero != null else Vector4(14, 9, 14, 7))
	var lines := VBoxContainer.new()
	lines.name = "Lines"
	lines.add_theme_constant_override("separation", -4)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(lines)
	if picture.hero == null:
		var art := _sign(picture)
		art.custom_minimum_size = Vector2.ONE * SIGN
		art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lines.add_child(art)
	_text(lines, picture.title, 21, HudSkin.PAPER).name = "Title"
	var below := HBoxContainer.new()
	below.alignment = BoxContainer.ALIGNMENT_CENTER
	below.add_theme_constant_override("separation", 9)
	below.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(below)
	if not picture.note.is_empty():
		_text(below, picture.note, 17, PickArrow.TINTS[picture.deed].lightened(0.25)).name = "Note"
	if picture.hero != null and not game.solo_mode():
		var cards := picture.hero.hand.size()
		_text(below, "keine Karten" if cards == 0 else "1 Karte" if cards == 1 else "%d Karten" % cards, 17, TableStyle.MUTED).name = "Cards"
	below.visible = below.get_child_count() > 0
	add_child(plate)
	plate.reset_size()
	remove_child(plate)
	return plate


func _text(parent: Control, text: String, fs: int, color: Color) -> Label:
	var label := TableStyle.title(text, TableStyle.fit(text, HudSkin.heading, fs, WIDE - 24.0), color)
	label.add_theme_font_override("font", HudSkin.heading)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


## The top card of a hero's deck, as it lies in the corner of the screen.
class Pile extends Control:
	var _hero: HeroState

	func _init(hero: HeroState) -> void:
		_hero = hero
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var card := Vector2(size.y * DeckTray.CARD.aspect(), size.y)
		DeckTray.draw_back(self, Rect2((size - card) * 0.5, card), TableStyle.hud_portrait(_hero.id), _hero.color, _hero.name)
