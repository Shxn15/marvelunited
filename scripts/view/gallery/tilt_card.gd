extends Control
## A gallery card that tilts towards the pointer with a holographic shimmer
## (tilt_card.gdshader). Special cards show their German text next to the card
## while hovered, like the hand in a match. `texture` arrives from the gallery's
## loader queue; until then a plain plate is drawn.

const SHADER := preload("res://scripts/view/gallery/tilt_card.gdshader")
const MARGIN := 0.06

## Reader title and text (empty text: no reader).
var title := ""
var text := ""
## Largest lean in radians; big boards lean less.
var max_tilt := 0.32
var texture: Texture2D:
	set(value):
		texture = value
		_fit()
		queue_redraw()
var _material := ShaderMaterial.new()
var _target := Vector2.ZERO
var _tilt := Vector2.ZERO
var _hover := 0.0
var _inside := false
var _lift: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_material.shader = SHADER
	material = _material
	if size.x > 600.0:
		max_tilt = 0.1
	resized.connect(_fit)
	mouse_entered.connect(_enter)
	mouse_exited.connect(_leave)
	set_process(false)
	_fit()


func _fit() -> void:
	if not is_inside_tree():
		return
	var room := size * (1.0 - MARGIN * 2.0)
	var card := room
	if texture != null:
		var art := texture.get_size()
		var k := minf(room.x / art.x, room.y / art.y)
		card = art * k
	_material.set_shader_parameter("rect_size", size)
	_material.set_shader_parameter("card_size", card)
	_material.set_shader_parameter("radius", clampf(card.x * 0.05, 4.0, 14.0))
	pivot_offset = size * 0.5


func _draw() -> void:
	if texture != null:
		draw_texture_rect(texture, Rect2(Vector2.ZERO, size), false)
		return
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#0b3a44")
	plate.border_color = Color("#4fe0cf55")
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(10)
	draw_style_box(plate, Rect2(size * MARGIN, size * (1.0 - MARGIN * 2.0)))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var p: Vector2 = (event.position / size - Vector2.ONE * 0.5) * 2.0
		_target = Vector2(clampf(p.x, -1, 1) * max_tilt, clampf(p.y, -1, 1) * -max_tilt)
		set_process(true)


func _enter() -> void:
	_inside = true
	z_index = 5
	set_process(true)
	_scale_to(1.06)
	_host_call("show_reader", true)


func _leave() -> void:
	_inside = false
	_target = Vector2.ZERO
	set_process(true)
	_scale_to(1.0)
	_host_call("show_reader", false)


func _scale_to(value: float) -> void:
	if _lift:
		_lift.kill()
	_lift = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_lift.tween_property(self, "scale", Vector2.ONE * value, 0.16)


func _process(delta: float) -> void:
	var k := 1.0 - exp(-delta * 12.0)
	_tilt = _tilt.lerp(_target, k)
	_hover = lerpf(_hover, 1.0 if _inside else 0.0, k)
	_material.set_shader_parameter("tilt", _tilt)
	_material.set_shader_parameter("hover", _hover)
	if not _inside and _tilt.length() < 0.002 and _hover < 0.01:
		_tilt = Vector2.ZERO
		_hover = 0.0
		_material.set_shader_parameter("tilt", _tilt)
		_material.set_shader_parameter("hover", 0.0)
		z_index = 0
		set_process(false)


## The gallery screen above shows the reader for this card.
func _host_call(method: String, on: bool) -> void:
	var node := get_parent()
	while node != null and not node.has_method(method):
		node = node.get_parent()
	if node != null:
		node.call(method, self, on)
