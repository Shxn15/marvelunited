class_name CardTalk
extends Control
## Beside a picture that is in front (FrontCard): its name, its symbols, what it does, and the terms of the
## rule book in that text. With the keys to the one before and after it.

signal turned(side: int)

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const Glossary := preload("res://scripts/view/glossary.gd")
const RIGHT := 1500.0
const GAP := 18.0
var _parts: Array[Control] = []


func _init() -> void:
	name = "CardTalk"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: int in [-1, 1]:
		var arrow := Glyph.key(self, "back" if side < 0 else "forward", Rect2(775 + side * 747, 387, 50, 46))
		arrow.pressed.connect(func() -> void: turned.emit(side))
	hide()


func be_quiet() -> void:
	hide()
	for part in _parts:
		part.queue_free()
	_parts.clear()


## `thing` as in GalleryBook.things(), from `x` on. `several`: there are others to turn to.
func say(thing: Dictionary, x: float, several: bool) -> void:
	be_quiet()
	show()
	for i in 2:
		(get_child(i) as Control).visible = several
	if str(thing.title).is_empty():
		return
	var wide := RIGHT - x
	var words := str(thing.text)
	var head := Kit.lettering(self, str(thing.title).to_upper(), Vector2(x, 0), 76, Kit.PAPER, 0, wide)
	Kit.shade(head)
	_parts.append(head)
	if not words.is_empty():
		_parts.append(_read(words, wide, 30, Kit.PAPER))
	if thing.has("symbols"):
		_parts.append(_stickers(thing.symbols))
	var terms := Glossary.lines(words)
	if not terms.is_empty():
		_parts.append(_read(terms, wide, 18, Kit.SOFT))
	# Together they stand halfway up.
	var high := -GAP
	for part in _parts:
		high += _height(part) + GAP
	var y := maxf(24.0, 410.0 - high * 0.5)
	for part in _parts:
		part.position = Vector2(x + (6.0 if part != head else 0.0), y)
		y += _height(part) + GAP
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25).set_delay(0.08)


static func _height(part: Control) -> float:
	return (part as RichTextLabel).get_content_height() if part is RichTextLabel else part.size.y


func _read(words: String, wide: float, fs: int, color: Color) -> RichTextLabel:
	var body := Kit.body(self, words, wide, fs, color)
	body.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	body.add_theme_constant_override("shadow_offset_y", 2)
	body.add_theme_constant_override("shadow_outline_size", 5)
	return body


func _stickers(symbols: Array) -> Control:
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size = Vector2(symbols.size() * 100.0, 92)
	add_child(row)
	for i in symbols.size():
		var index: int = [Sym.ATTACK, Sym.MOVE, Sym.HEROIC, Sym.WILD].find(symbols[i])
		if index >= 0:
			HudSkin.picture(row, load(SymbolRows.HERO[index]), Rect2(i * 100.0, 0, 92, 92)).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return row
