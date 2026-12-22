class_name BamSymbol
extends ComicImpact
## The BAM! symbol of the villain's blow (BamBlow): bursts out large in the impact,
## trembles and is gone. The small signs of the consequences (bam.visual) come out of it a
## moment later and stay a little longer; the heroes thrown back below remain in sight.

## Seconds after the impact, for the default length of the blow.
const TREMBLE := 0.42
const LEAVE := 0.50
const GONE := 0.63
const SIGNS := 0.46
const SIGNS_GONE := 1.25

## Upper edge of the table on the screen: the symbol never slips under the HUD.
var top := 0.0
var pace := 1.0


static func burst(hud: Control, cam: Camera3D, at: Vector3, tint: Color, visual: String, p_top: float, p_pace: float) -> BamSymbol:
	var fx := BamSymbol.new()
	fx.camera = cam
	fx.origin = at
	fx.kind = Kind.BAM
	fx.radius = 1.0
	fx.accent = tint
	fx.bam_visual = visual
	fx.top = p_top
	fx.pace = maxf(0.05, p_pace)
	fx.duration = (GONE if visual.is_empty() else SIGNS_GONE) * fx.pace
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hud.add_child(fx)
	hud.move_child(fx, 0)
	return fx


func _draw() -> void:
	if not is_instance_valid(camera) or camera.is_position_behind(origin):
		return
	var t := elapsed / pace
	var c := camera.unproject_position(origin)
	var unit := c.distance_to(camera.unproject_position(origin + camera.global_basis.x))
	var size: float = clampf(unit * 7.6, 230.0, 430.0) * studio_profile.bam_symbolgroesse
	var screen := get_viewport_rect().size
	c.x = clampf(c.x, size * 0.56, screen.x - size * 0.56)
	c.y = maxf(c.y - size * 0.24, top + size * 0.42)
	if t < GONE:
		_burst(c, size, t)
	if t >= SIGNS and not bam_visual.is_empty():
		_signs(c + Vector2(0, size * 0.08), size, t - SIGNS)


func _burst(c: Vector2, size: float, t: float) -> void:
	# Already large in the first picture, a little too large in the second.
	var pop := lerpf(0.72, 1.24, smoothstep(0.0, 0.045, t)) if t < 0.045 else 1.0 + 0.24 * exp(-(t - 0.045) * 21.0) * cos((t - 0.045) * 27.0)
	var calm := pow(maxf(0.0, 1.0 - t / TREMBLE), 2.0)
	var leave := smoothstep(LEAVE, GONE, t)
	var shiver := Vector2(sin(t * 97.0), sin(t * 121.0 + 1.3)) * size * 0.021 * calm
	if t < 0.115:
		_star(c, size * (0.66 - 4.0 * maxf(0.0, t - 0.055)))
	draw_set_transform(c + shiver, -0.085 + 0.055 * sin(t * 83.0) * calm, Vector2.ONE * maxf(0.001, pop * (1.0 + 0.12 * sin(PI * leave) - leave * leave)))
	draw_texture_rect(BAM_ICON, Rect2(-size * 0.5, -size / 3.0, size, size * 2.0 / 3.0), false)
	draw_set_transform(Vector2.ZERO)


func _signs(at: Vector2, size: float, t: float) -> void:
	var fade := 1.0 - smoothstep(SIGNS_GONE - SIGNS - 0.16, SIGNS_GONE - SIGNS, t)
	match bam_visual:
		"thugs":
			for i in 3:
				var side := size * 0.22 * _pop(t - i * 0.055)
				_sign(LocationView.TOKENS[Sym.THUG], at + Vector2((i - 1) * size * 0.26, 0), side, fade)
		"crisis":
			_sign(CRISIS, at, size * 0.30 * _pop(t), fade)
		"fear":
			var fs := maxi(1, int(size * 0.125 * _pop(t)))
			var box := at - Vector2(size * 0.5, -fs * 0.35)
			draw_string_outline(TableStyle.display_font, box, "FURCHT +2", HORIZONTAL_ALIGNMENT_CENTER, size, fs, 9, Color(INK, fade))
			draw_string(TableStyle.display_font, box, "FURCHT +2", HORIZONTAL_ALIGNMENT_CENTER, size, fs, Color(Color("#ffaf81"), fade))


func _sign(texture: Texture2D, at: Vector2, side: float, fade: float) -> void:
	draw_texture_rect(texture, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(1, 1, 1, fade))


func _pop(t: float) -> float:
	return smoothstep(0.0, 0.07, t) * (1.0 + 0.3 * exp(-maxf(0.0, t - 0.05) * 16.0))
