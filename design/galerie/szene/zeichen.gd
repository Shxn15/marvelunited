extends Control
## How many of every symbol a hero has: sticker, number, and a cell for each.
const DIR := "res://design/auswahl/szene/"
const GAP := 34.0
const HERO := ["res://assets/gui/hud/attack_sticker.png", "res://assets/gui/hud/move_sticker.png", "res://assets/gui/hud/heroic_sticker.png", "res://assets/gui/hud/wild_sticker.png"]
## BAM!, moves, placings and special effects of the plans of an opponent.
const FOE := ["res://assets/textures/tokens/bam.svg", "res://assets/gui/hud/move_sticker.png", "res://assets/textures/tokens/thug.svg", "res://assets/gui/hud/special_sticker.png"]
const HOT := [Color("#ff5b45"), Color("#8ee83c"), Color("#ffce3d"), Color("#c9a2ff")]
const DEEP := [Color("#b3122a"), Color("#127a3c"), Color("#d97a12"), Color("#6a35c8")]


func _init() -> void:
	size = Vector2(1600, 900)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## The sticker of a symbol from the log, with a soft shadow.
func sticker(art: String, middle: Vector2, dim: float, bright := 1.0) -> void:
	for pass_of in 9:
		var r := TextureRect.new()
		r.texture = HoloStand._with_mipmaps(load(art))
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
		r.size = Vector2.ONE * dim
		r.position = middle - r.size * 0.5
		r.modulate = Color(bright, bright, bright)
		if pass_of < 8:
			r.position += Vector2.from_angle(TAU * pass_of / 8.0) * dim * 0.028 + Vector2(0, dim * 0.045)
			r.modulate = Color(0, 0.004, 0.02, 0.13)


## A number like drawn in a comic: white, with a thick dark outline.
func number(value: int, middle: Vector2, fs: int, color := GlassKit.PAPER) -> void:
	var l := GlassKit.lettering(self, str(value), Vector2.ZERO, fs, color)
	l.add_theme_color_override("font_outline_color", Color("#0a0c18"))
	l.add_theme_constant_override("outline_size", int(fs * 0.16))
	l.position = middle - l.size * 0.5


## `high`: of a row; everything else follows from it. `room`: the longest a bar may get, then the
## cells of this hero get narrower.
func rows(left: float, top: float, values: Array, high := 64.0, room := 306.0, art := HERO) -> void:
	var shader := Shader.new()
	shader.code = FileAccess.get_file_as_string(DIR + "zellen.gdshader")
	var dim := high * 1.08
	var tall := high * 0.47
	var step := minf(high * 0.58, room / maxf(1.0, values.max()))
	var gap := minf(high * 0.095, step * 0.20)
	for i in 4:
		var many: int = values[i]
		var y := top + (i + 0.5) * high
		sticker(art[i], Vector2(left + high * 0.61, y), dim * (0.86 if art[i].ends_with("thug.svg") else 1.0), 1.0 if many > 0 else 0.34)
		number(many, Vector2(left + high * 1.66, y), int(high * 0.80), GlassKit.PAPER if many > 0 else GlassKit.MUTED)
		if many == 0:
			continue
		var long := many * step - gap
		var bar := ColorRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.position = Vector2(left + high * 2.13, y - tall * 0.5) - Vector2.ONE * 24.0
		bar.size = Vector2(long, tall) + Vector2.ONE * 48.0
		var m := ShaderMaterial.new()
		m.shader = shader
		for part: Array in [["dim", Vector2(long, tall)], ["count", float(many)], ["cell", step - gap], ["gap", gap], ["hot", HOT[i]], ["deep", DEEP[i]]]:
			m.set_shader_parameter(part[0], part[1])
		bar.material = m
		add_child(bar)


## The same in one line around `middle`.
func strip(middle: float, y: float, values: Array, art := HERO) -> void:
	var shader := Shader.new()
	shader.code = FileAccess.get_file_as_string(DIR + "zellen.gdshader")
	var step := 17.0
	var wide := -GAP
	for v: int in values: wide += 78.0 + v * step + GAP
	var x := middle - wide * 0.5
	for i in 4:
		var many: int = values[i]
		sticker(art[i], Vector2(x + 20.0, y), 41.0, 1.0 if many > 0 else 0.34)
		number(many, Vector2(x + 57.0, y), 33, GlassKit.PAPER if many > 0 else GlassKit.MUTED)
		if many > 0:
			var dim := Vector2(many * step - 3.0, 18.0)
			var bar := ColorRect.new()
			bar.position = Vector2(x + 78.0, y - dim.y * 0.5) - Vector2.ONE * 24.0
			bar.size = dim + Vector2.ONE * 48.0
			var m := ShaderMaterial.new()
			m.shader = shader
			for part: Array in [["dim", dim], ["count", float(many)], ["cell", step - 3.0], ["gap", 3.0], ["hot", HOT[i]], ["deep", DEEP[i]]]:
				m.set_shader_parameter(part[0], part[1])
			bar.material = m
			add_child(bar)
		x += 78.0 + many * step + GAP
