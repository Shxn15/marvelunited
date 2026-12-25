class_name ThreatGlass
extends PanelContainer
## WIP "Fenster aus Glas": the window of a threat. The printed card as a solid piece, a little
## turned, with the symbols that lie on it already; below it when it acts, what it does and what
## is still missing.

const Kit := preload("res://scripts/view/glass/glass_kit.gd")
const WIDTH := 404.0
const INNER := WIDTH - 56.0
const VIOLET := Color("#b06bff")
const TRIGGERS := {"placed": "BEIM AUSLEGEN", "hero_starts": "WENN HIER EIN ZUG BEGINNT", "villain_arrives": "WENN DER SCHURKE ANKOMMT", "bam": "BAM!"}
## Units of the 3D picture: a card is this wide.
const CARD := 10.0
const FIELD := 11.0
const TURN := Vector2(-14.0, -11.0)
const SETTLE := 0.45

var title := Label.new()
var art: Texture2D
var _pane := GlassPane.new(Rect2(), {"corner": 22.0, "reach": 76.0, "light": VIOLET, "body": Color(0.036, 0.026, 0.072), "solid": 0.95})
var _stack := VBoxContainer.new()
## Its place is the corner of the content; the glass begins at the corner of the window.
var _ground := Control.new()
var _picture := TextureRect.new()
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _card: MeshInstance3D
var _stamp := ""
var _materials: Array[Material] = []
var _age := 10.0


func _init() -> void:
	name = "ThreatGlass"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var room := StyleBoxEmpty.new()
	room.content_margin_left = 28
	room.content_margin_right = 28
	room.content_margin_top = 294
	room.content_margin_bottom = 14
	add_theme_stylebox_override("panel", room)
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ground)
	_ground.add_child(_pane)
	title.hide()
	_ground.add_child(title)
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_8X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_ground.add_child(_view)
	_camera.fov = FIELD
	_camera.position.z = CARD * 0.47 / tan(deg_to_rad(FIELD * 0.5))
	_view.add_child(_camera)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#b9d2ff")
	world.environment.ambient_light_energy = 1.2
	_view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 2.4
	_view.add_child(sun)
	_picture.texture = _view.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.size = Vector2(456, 346)
	_ground.add_child(_picture)
	_stack.add_theme_constant_override("separation", 7)
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stack)
	hide()


func present(card: ThreatCard) -> void:
	title.text = card.name
	art = load(card.art) as Texture2D if not card.art.is_empty() and ResourceLoader.exists(card.art) else null
	Kit.UI.clear(_stack)
	_build_card(card)
	var tag := _row(24)
	var word := Kit.lettering(tag, TRIGGERS.get(card.trigger, card.trigger_text().to_upper()), Vector2(11, 0), 17, Color("#e2c8ff"), 1)
	word.position.y = 11.0 - word.size.y * 0.5
	var plate := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.64, 0.30, 1.0, 0.28)
	style.skew = Vector2(0.2, 0)
	style.set_corner_radius_all(2)
	plate.add_theme_stylebox_override("panel", style)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.size = Vector2(word.size.x + 22.0, 24)
	tag.add_child(plate)
	tag.move_child(plate, 0)
	if not card.text.is_empty():
		Kit.body(_stack, card.text, INNER, 17)
	_missing(card)
	reset_size()


func _row(height: float) -> Control:
	var node := Control.new()
	node.custom_minimum_size = Vector2(INNER, height)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_child(node)
	return node


## Open symbols, or the life of a henchman.
func _missing(card: ThreatCard) -> void:
	var row := _row(40)
	Kit.strip(row, Rect2(-14, 0, INNER + 28, 40), [Color("#2a1650"), VIOLET])
	if card.henchman:
		var most := int(card.requirements.get(Sym.ATTACK, 0))
		var life := card.remaining_health()
		HudSkin.picture(row, HudSkin.art("life"), Rect2(-2, 6, 31, 29))
		var number := Kit.lettering(row, str(life), Vector2(35, 1), 30)
		Kit.lettering(row, "/%d" % most, Vector2(36.0 + number.size.x, 11), 17, Color("#ffc2bd"))
		var step := 246.0 / maxi(1, most)
		for i in most:
			var bar := Polygon2D.new()
			bar.antialiased = true
			var w := step - minf(4.0, step * 0.25)
			bar.polygon = PackedVector2Array([Vector2(4, 0), Vector2(4 + w, 0), Vector2(w, 13), Vector2(0, 13)])
			bar.position = Vector2(98 + i * step, 14)
			bar.color = Color("#ff4252").lerp(Color("#ff8a5c"), float(i) / most) if i < life else Color(0.78, 0.66, 0.74, 0.30)
			row.add_child(bar)
		return
	var symbols := card.fields()
	var taken := card.covered()
	var word := Kit.lettering(row, "NOCH", Vector2(0, 7), 21)
	var open := symbols.size() - taken.size()
	var step := minf(40.0, 270.0 / maxi(1, open))
	var x := word.size.x + 12.0
	for i in symbols.size():
		if i not in taken:
			HudSkin.picture(row, ActionArt.ICONS.get(symbols[i], ActionArt.ICONS.special), Rect2(x, 2.0 + (36.0 - minf(36.0, step)) * 0.5, minf(36.0, step), minf(36.0, step)))
			x += step


func _build_card(card: ThreatCard) -> void:
	var covered := card.covered() if not card.henchman else ([] as Array[int])
	var stamp := "%s %s" % [card.art, covered]
	if stamp == _stamp:
		return
	_stamp = stamp
	var ratio := float(art.get_height()) / art.get_width() if art != null else 0.71
	var dim := Vector2(CARD, CARD * ratio)
	var face := {"face": art if art != null else HudSkin.art("skin_tint"), "line": 0.0}
	if _card == null:
		_card = CardSolid.stack(dim, 0.36, 0.80, 1, face)
		_materials = CardSolid.materials(_card)
		_view.add_child(_card)
	else:
		CardSolid.change(_card, dim, 0.36, 0.80, 1, face)
	for piece in _card.get_children():
		_card.remove_child(piece)
		piece.queue_free()
	if covered.is_empty():
		return
	var at := ThreatFields.places(card)
	var symbols := card.fields()
	var zoom := CARD / LocationView.THREAT_SIZE.x
	for field in covered:
		var piece := SymbolShape.piece(symbols[field], 0.10)
		piece.basis = Basis(Vector3.RIGHT, PI * 0.5).scaled_local(Vector3.ONE * zoom)
		piece.position = Vector3(at[field].x * zoom, -at[field].y * zoom, 0.02)
		_card.add_child(piece)


## It opens with the card tipping into its place, then it lies still.
func open() -> void:
	_age = 0.0
	show()


func _process(delta: float) -> void:
	_pane.lay(Rect2(-_ground.position, size))
	_picture.position = Vector2(202.0 - 228.0, 147.0 - 173.0) - _ground.position
	if not is_visible_in_tree():
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_age += delta
	var pixels := Vector2i((_picture.size * maxf(1.0, get_global_transform_with_canvas().get_scale().x) * 1.5).ceil())
	if _view.size != pixels:
		_view.size = pixels
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _age < SETTLE + 0.1 else SubViewport.UPDATE_WHEN_VISIBLE
	var left := pow(1.0 - clampf(_age / SETTLE, 0.0, 1.0), 3.0)
	modulate.a = clampf(_age / 0.12, 0.0, 1.0)
	if _card != null:
		_card.basis = Basis(Vector3.UP, deg_to_rad(TURN.x - 30.0 * left)) * Basis(Vector3.RIGHT, deg_to_rad(TURN.y - 12.0 * left)) * Basis(Vector3.BACK, deg_to_rad(1.2))
