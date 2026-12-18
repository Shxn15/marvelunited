class_name OverflowCallout
extends Node2D
## WIP overflow explanation (WipSettings.OVERFLOW): above a full location a red plate
## says "KEIN PLATZ MEHR – ÜBERLAUF" with the consequence below. Projected from the
## table every frame, so it stays on the location while the camera turns.

const TEXT := "KEIN PLATZ MEHR – ÜBERLAUF"
const RED := Color("#ff2a2a")
const INK := Color("#17223a")
var camera: Camera3D
var origin: Vector3
var consequence := ""
var duration := 2.0
var elapsed := 0.0


static func play(hud: Control, cam: Camera3D, at: Vector3, message: String, seconds: float) -> OverflowCallout:
	var callout := OverflowCallout.new()
	callout.camera = cam
	callout.origin = at
	callout.consequence = message
	callout.duration = maxf(1.2, seconds)
	callout.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hud.add_child(callout)
	return callout


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration or not is_instance_valid(camera):
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(camera) or camera.is_position_behind(origin):
		return
	var pop := 1.0 - pow(1.0 - clampf(elapsed / 0.18, 0.0, 1.0), 3.0)
	modulate.a = pop * (1.0 - smoothstep(duration - 0.3, duration, elapsed))
	var font := TableStyle.display_font
	var font_size := 30
	var width := font.get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_set_transform(camera.unproject_position(origin) + Vector2(0, -18.0 * pop), -0.035, Vector2.ONE * (0.85 + 0.15 * pop))
	var plate := Rect2(Vector2(-width * 0.5 - 18.0, -30.0), Vector2(width + 36.0, 44.0))
	if not consequence.is_empty():
		var body := Rect2(Vector2(plate.position.x, plate.end.y - 4.0), Vector2(plate.size.x, 58.0))
		draw_style_box(TableStyle.panel(Color(INK, 0.92), 0, 6), body)
		draw_multiline_string(TableStyle.body_font, body.position + Vector2(12, 26), consequence,
			HORIZONTAL_ALIGNMENT_CENTER, body.size.x - 24.0, 18, 2, Color.WHITE)
	var box := TableStyle.panel(RED, 0, 7)
	box.set_border_width_all(3)
	box.border_color = Color.WHITE
	box.shadow_color = Color(RED, 0.55)
	box.shadow_size = int(10 + 6 * sin(elapsed * 9.0))
	draw_style_box(box, plate)
	var at := plate.position + Vector2(18.0, 32.0)
	draw_string_outline(font, at, TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, INK)
	draw_string(font, at, TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
