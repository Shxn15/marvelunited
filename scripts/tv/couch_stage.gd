extends Control
## What the thumbs of the phones do, drawn on the TV (couch.gd): the card that is pulled up looks in
## from below in golden light, four corners with a name frame what is aimed at, and reactions pop up
## beside the hero.

const Media := preload("res://scripts/tv/media.gd")
const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const TargetBox := preload("res://scripts/tv/target_box.gd")
const GOLD := Color("#ffd05a")
const RED := Color("#ff5a50")
const BIG := 1.42
## The upper edge of a lifted card over the lower edge of the picture: just in sight, and ready.
const PEEK := 96.0
const READY := 300.0
const FOLLOW := 15.0
const WORDS := ["SUPER!", "HILFE!", "STOPP!", "LOS!"]
const MOOD_AT := Vector2(258, 104)
const MOOD_SIZE := 196.0
const MOOD_TIME := 2.4

var _hud: Hud
var _light := TextureRect.new()
var _card: CardView
var _height := 0.0
var _wanted := 0.0
var _red := false
## What the frame is around; it stays there until the frame has faded.
var _frame := {}
var _framed := false
var _box := Rect2()
var _shown := 0.0
var _tag: Label
var _moods: Array[Control] = []
var _shield := Control.new()


func build(hud: Hud) -> void:
	name = "Couch"
	_hud = hud
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow := GradientTexture2D.new()
	glow.gradient = Gradient.new()
	glow.gradient.colors = PackedColorArray([Color(1.0, 0.78, 0.36, 0.95), Color(1.0, 0.66, 0.24, 0.42), Color(1.0, 0.58, 0.18, 0.0)])
	glow.gradient.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.width = 256
	glow.height = 256
	_light.texture = glow
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add
	_light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.modulate.a = 0.0
	add_child(_light)
	_tag = Kit.lettering(self, "", Vector2.ZERO, 40)
	_tag.add_theme_constant_override("outline_size", 9)
	_tag.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.08, 0.85))
	_tag.hide()
	# A pointer that lies forgotten on the table opens no windows there.
	_shield.name = "Shield"
	_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	_shield.mouse_default_cursor_shape = Control.CURSOR_ARROW
	add_child(_shield)
	_shield.hide()


## Nobody uses the mouse: it is out of sight and touches nothing.
func shield(up: bool) -> void:
	_shield.visible = up
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if up else Input.MOUSE_MODE_VISIBLE


func _exit_tree() -> void:
	if _shield.visible and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---------------------------------------------------------------- the card

func lift(card: HeroCard, color: Color, height: float, red: bool) -> void:
	if _card == null or _card.card != card:
		_drop_card()
		_card = CardView.new()
		add_child(_card)
		move_child(_card, _light.get_index() + 1)
		_card.setup(card, color, "", false)
		_card.modulate = Color.WHITE
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.comic = true
		_card.set_feel(true)
		_card.hovering = true
		_card._expanded = 1.0
		_card.set_process(false)
		_card.scale = Vector2.ONE * BIG
		_height = 0.0
	_red = red
	_card.danger = red
	_wanted = height
	_hud.held_card = _card


## It goes back into the hand.
func drop() -> void:
	_wanted = 0.0


## It was played or thrown away: from here it flies on by itself (PlayAnimator).
func played() -> void:
	if _card != null and _wanted >= 0.99:
		_card.hide()
	else:
		_wanted = 0.0


func _drop_card() -> void:
	if _card != null:
		_card.queue_free()
		_card = null
	_hud.held_card = null


func _pose_card(delta: float) -> void:
	_height = lerpf(_height, _wanted, 1.0 - exp(-delta * FOLLOW))
	if _card == null:
		return
	if (_wanted <= 0.0 and _height < 0.02) or not _card.visible:
		_height = 0.0
		_light.modulate.a = 0.0
		_drop_card()
		return
	var way := smoothstep(0.0, 1.0, _height)
	var top := size.y - lerpf(0.0, PEEK, minf(1.0, way * 4.0)) - (READY - PEEK) * way
	_card.position = Vector2((size.x - _card.size.x) * 0.5, top)
	_card.rotation = lerpf(-0.055, 0.0, way)
	var ready := smoothstep(0.92, 1.0, _height)
	if _card.paper != null:
		_card.paper.rim_color = RED if _red else GOLD
		_card.paper.rim = ready
		_card.paper.shine = ready * 0.7
		_card.paper.lift = 1.0
	var wide := 860.0
	_light.size = Vector2(wide, wide * 0.92)
	_light.position = Vector2((size.x - wide) * 0.5, size.y - wide * 0.48)
	_light.modulate = Color(1.0, 0.42, 0.36, way) if _red else Color(1.0, 1.0, 1.0, way)


# ---------------------------------------------------------------- the frame

## {"board", "at", "on", "name", "tint"}: around this; empty for none.
func frame(what: Dictionary) -> void:
	_framed = not what.is_empty()
	if not _framed:
		return
	if _shown <= 0.0:
		_box = Rect2()
	_frame = what
	_tag.text = str(what.name).to_upper()
	_tag.reset_size()


func _pose_frame(delta: float) -> void:
	if not _framed and _shown <= 0.0:
		return
	_shown = move_toward(_shown, 1.0 if _framed else 0.0, delta * (7.0 if _framed else 11.0))
	_tag.visible = _shown > 0.0
	_tag.modulate.a = _shown
	if is_instance_valid(_frame.board):
		var box := TargetBox.of(_frame.board, _frame.at, _frame.on)
		if box.has_area():
			box = box.grow(14.0)
			# From one target to the next it jumps along, it does not blink.
			_box = box if not _box.has_area() else Rect2(_box.position.lerp(box.position, 1.0 - exp(-delta * 22.0)), _box.size.lerp(box.size, 1.0 - exp(-delta * 22.0)))
		_tag.position = Vector2(clampf(_box.get_center().x - _tag.size.x * 0.5, 12.0, size.x - _tag.size.x - 12.0), _box.end.y + 8.0)
		# Below a slot the heroes stand; and below the picture is nothing.
		if str(_frame.on).begins_with("slot/") or _tag.position.y > size.y - _tag.size.y - 10.0:
			_tag.position.y = _box.position.y - _tag.size.y - 6.0
	queue_redraw()


func _draw() -> void:
	if _shown <= 0.0 or not _box.has_area():
		return
	var arm := minf(34.0, minf(_box.size.x, _box.size.y) * 0.34)
	var a := _box.position
	var b := _box.end
	var tint: Color = _frame.get("tint", Color.WHITE)
	for look: Array in [[14.0, Color(tint, 0.16 * _shown)], [9.0, Color(tint, 0.42 * _shown)], [4.5, Color(1, 1, 1, _shown)]]:
		for corner: Array in [[a, Vector2(1, 1)], [Vector2(b.x, a.y), Vector2(-1, 1)], [b, Vector2(-1, -1)], [Vector2(a.x, b.y), Vector2(1, -1)]]:
			var at: Vector2 = corner[0]
			var way: Vector2 = corner[1]
			draw_polyline(PackedVector2Array([at + Vector2(arm * way.x, 0), at, at + Vector2(0, arm * way.y)]), look[1], look[0], true)


# ---------------------------------------------------------------- reactions

func mood(hero: HeroState, art: String, number: int) -> void:
	if art.is_empty() or not ResourceLoader.exists(art):
		return
	var picture := load(art) as Texture2D
	var sticker := Sticker.new()
	sticker.setup(picture, WORDS[number], hero.color)
	add_child(sticker)
	sticker.position = MOOD_AT + Vector2(0, 0) + Vector2(MOOD_SIZE + 26.0, 0) * _moods.size()
	_moods.append(sticker)
	var pop := sticker.create_tween()
	pop.tween_property(sticker, "scale", Vector2.ONE, 0.28).from(Vector2.ONE * 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_interval(MOOD_TIME)
	pop.tween_property(sticker, "scale", Vector2.ONE * 0.1, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	pop.tween_callback(func() -> void:
		_moods.erase(sticker)
		sticker.queue_free())
	var session := ReleaseSessionService.lookup(self)
	if session != null:
		session.sound("dock_open", -4.0, 1.25)


func advance(delta: float) -> void:
	_pose_card(delta)
	_pose_frame(delta)


## A face with cut corners and a word on a golden strip, as out of a comic.
class Sticker extends Control:
	var _picture: Texture2D
	var _word := ""
	var _tint := Color.WHITE

	func setup(picture: Texture2D, word: String, tint: Color) -> void:
		_picture = picture
		_word = word
		_tint = tint
		size = Vector2.ONE * MOOD_SIZE
		pivot_offset = Vector2(0, size.y * 0.4)
		rotation = deg_to_rad(-5.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var cut := size.x * 0.18
		var shape := PackedVector2Array([Vector2(cut, 0), Vector2(size.x, 0), Vector2(size.x, size.y - cut), Vector2(size.x - cut, size.y), Vector2(0, size.y), Vector2(0, cut)])
		var shadow := PackedVector2Array()
		var places := PackedVector2Array()
		for point in shape:
			shadow.append(point + Vector2(7, 9))
			places.append(Media.MOOD.position + point / size * Media.MOOD.size)
		draw_colored_polygon(shadow, Color(0, 0.01, 0.04, 0.45))
		draw_polygon(shape, PackedColorArray([Color.WHITE]), places, _picture)
		draw_polyline(shape + PackedVector2Array([shape[0]]), Color("#d6f4ff"), 6.0, true)
		var font := Kit.Art._type(0)
		var fs := 52
		var words := font.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var plate := Rect2(18, size.y - 20, words.x + 40, 58)
		draw_colored_polygon(PackedVector2Array([plate.position + Vector2(12, 0), Vector2(plate.end.x, plate.position.y), plate.end - Vector2(12, 0), Vector2(plate.position.x, plate.end.y)]), GOLD)
		draw_string(font, Vector2(plate.position.x + 20, plate.get_center().y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5), _word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#10131c"))
