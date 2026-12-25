class_name GlassPane
extends ColorRect
## WIP: one plate of dark glass (glass_pane.gdshader) at `lay(rect)` in its parent. The node
## itself is larger than the plate, for the shadow.

const SHADER := preload("res://scripts/view/glass/glass_pane.gdshader")
const PAD := 30.0
const SKY := Color("#80e6ff")
const CORAL := Color("#ff5f66")


func _init(rect := Rect2(), values := {}) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = GlassKit.paint(SHADER, {})
	tune(values)
	lay(rect)


func lay(rect: Rect2) -> void:
	position = rect.position - Vector2.ONE * PAD
	size = rect.size + Vector2.ONE * PAD * 2.0
	tune({"dim": rect.size})


func tune(values: Dictionary) -> void:
	for key: String in values:
		var value: Variant = values[key]
		(material as ShaderMaterial).set_shader_parameter(key, Vector3(value.r, value.g, value.b) if value is Color else value)


## A picture on the plate, `place` is where all of it would lie.
func show_art(texture: Texture2D, place: Rect2) -> void:
	tune({"art": texture, "place": Vector4(place.position.x, place.position.y, place.size.x, place.size.y) if texture != null else Vector4.ZERO})
