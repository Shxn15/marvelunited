extends TextureRect
## Background of the menu screens: halftone paper with the skyline over it,
## drawn in one pass (menu_sky.gdshader). Screens fade as a whole without the
## paper flashing through the skyline mid-fade.

const SKYLINE := preload("res://assets/gui/selection/skyline.webp")
const SHADER := preload("res://scripts/view/menu/menu_sky.gdshader")


## Adds the background as the first child of `parent`. amount: 1 = only skyline,
## 0 = only paper. palette 1 is the teal gallery variant.
static func add(parent: Control, amount := 1.0, tint := Color.WHITE, palette := 0) -> TextureRect:
	var sky := new()
	sky.name = "MenuSky"
	sky.texture = SKYLINE
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("sky_amount", amount)
	material.set_shader_parameter("sky_tint", tint)
	material.set_shader_parameter("palette", palette)
	sky.material = material
	parent.add_child(sky)
	parent.move_child(sky, 0)
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return sky
