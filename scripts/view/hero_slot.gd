extends BaseButton
## One stable node per seat, so the impact stays on the newly filled seat
## even when the remaining team portraits refresh in the same frame.
const Draft := preload("res://scripts/view/hero_skin.gd")
const Breakdown := preload("res://scripts/view/hero_breakdown.gd")

signal preview_requested(id: String)
signal toggle_requested(id: String)
var position_number: int
var hero: Breakdown
var portrait: Texture2D
var ghost := false
var locked := false
var review := false
var _remove: Button
var _pulse: Tween
var _impact := 1.0


func setup(number: int) -> void:
	position_number = number
	pivot_offset = size * 0.5
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_remove = Draft.button(self, "", Rect2(size.x-42, 28, 40, 44), 24, "flat")
	_remove.pressed.connect(func() -> void: toggle_requested.emit(hero.hero_id))
	_remove.tooltip_text = "Aus dem Team entfernen"
	_remove.draw.connect(func() -> void:
		var color := Draft.GOLD if _remove.is_hovered() else Draft.PALE
		_remove.draw_line(Vector2(15,16), Vector2(26,27), color, 2.0, true)
		_remove.draw_line(Vector2(26,16), Vector2(15,27), color, 2.0, true))
	pressed.connect(func() -> void:
		if ghost:
			toggle_requested.emit(hero.hero_id)
		else:
			preview_requested.emit(hero.hero_id))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func assign(info: Breakdown, image: Texture2D, preview: bool, unavailable: bool) -> void:
	if hero != info or ghost != preview:
		_reset_impact()
	hero = info
	portrait = image
	ghost = preview
	locked = unavailable
	disabled = hero == null
	_remove.visible = not disabled and not ghost and not review
	mouse_default_cursor_shape = CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
	tooltip_text = ""
	if hero:
		tooltip_text = hero.title + (" hinzufügen" if ghost else " anzeigen")
	queue_redraw()


func punch() -> void:
	_reset_impact()
	_pulse = create_tween()
	_pulse.tween_method(_animate, 0.0, 1.0, 0.50)


func _reset_impact() -> void:
	if _pulse and _pulse.is_valid():
		_pulse.kill()
	_pulse = null
	_animate(1.0)


func _animate(t: float) -> void:
	_impact = t
	var kick := sin(t * PI * 4.0) * pow(1.0-t, 3.0)
	scale = Vector2.ONE * (1.0 + 0.073 * kick - 0.10 * pow(1.0-t, 22.0))
	queue_redraw()


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	var hot := not disabled and (is_hovered() or has_focus())
	var filled := hero != null and not ghost
	var bg := Color("#071a32de") if not locked else Color("#071428a0")
	if review:
		bg = Color("#2d0b18de") if not locked else Color("#200a12bc")
	var rim := Draft.GOLD if filled else Color("#4883ad") if ghost else Color("#31527788")
	if review and not filled:
		rim = Color("#aa495588")
	if hot:
		rim = Draft.WHITE
	if filled:
		bg = (Color("#360d19") if review else Color("#0b2643")).lerp(hero.tint, 0.095)
	if not locked and not filled:
		draw_colored_polygon(Draft.shape(area, 20), bg)
		var pts := Draft.shape(area, 20)
		pts.append(pts[0])
		for i in range(1, pts.size()):
			draw_dashed_line(pts[i-1], pts[i], rim, 1.6, 6)
	else:
		draw_style_box(Draft.panel(bg, rim, 20), area)
	if locked:
		draw_texture_rect(HudSkin.art("lock"), Rect2(16, 40, 18, 20), false, Draft.ROSE if review else Color("#7193b6"))
		Draft.text(self, Draft.body, Vector2(51,55), "Platz %d ab Teamgröße %d" % [position_number, position_number], 14, 228, Color("#ce9da2") if review else Color("#94afc9"))
		return
	if filled:
		var stripe := Draft.panel(Color(hero.tint, 0.28), Color.TRANSPARENT, 19)
		stripe.corner_radius_bottom_right = 0
		draw_style_box(stripe, Rect2(1,1,44,size.y-2))
		draw_rect(Rect2(44,1,1,size.y-2), Color("#ffffff25"))
	Draft.text(self, Draft.bold, Vector2(0,51), str(position_number), 35, 45, Draft.GOLD if filled else Draft.PALE, true)
	Draft.text(self, Draft.bold, Vector2(0,69), "ZUG", 13, 45, Draft.GOLD if filled else Draft.PALE, true)
	if not hero:
		Draft.text(self, Draft.bold, Vector2(57,46), "HELD WÄHLEN", 20, 200, Draft.PALE)
		Draft.text(self, Draft.body, Vector2(57,67), "Im Raster auswählen", 13, 208, Color("#92b0ce"))
		return
	var face := Rect2(54, 11, 59, 78)
	draw_colored_polygon(Draft.shape(face.grow(1),14), Color(hero.tint, 0.8))
	Draft.photo(self, face, portrait, Color.WHITE if filled else Color(0.75,0.84,0.96,0.68))
	var w := size.x - (162 if filled and not review else 132)
	var line := hero.title
	var first := line.rfind(" ")
	var split := first > 0 and Draft.title.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x > w
	if split:
		Draft.text(self, Draft.title, Vector2(122,34), line.left(first), 20, w, Draft.WHITE)
		line = line.substr(first+1)
	Draft.text(self, Draft.title, Vector2(122,54 if split else 45), line, 21, w, Draft.WHITE)
	var base := 75 if split else 67
	if ghost:
		Draft.text(self, Draft.bold, Vector2(123,base), "+  HINZUFÜGEN", 14, w, Draft.PALE)
	else:
		draw_circle(Vector2(127, base-5), 4, hero.tint.lightened(0.22))
		Draft.text(self, Draft.bold, Vector2(136,base), Breakdown.ROLES[hero.role], 14, w-12, Draft.ROSE if review else Draft.PALE)
	if _impact < 1.0:
		_burst(area)


func _burst(area: Rect2) -> void:
	var t := _impact
	var strength := (1.0-t) * (1.0-t)
	var center := Vector2(83, 50)
	var glow := hero.tint.lerp(Draft.GOLD, 0.52)
	draw_style_box(Draft.panel(Color(glow, 0.46*strength), Color(Draft.WHITE, 0.85*strength), 20), area.grow(1))
	draw_arc(center, 20+48*(1.0-strength), 0, TAU, 48, Color(Draft.WHITE, strength), 1+6*strength, true)
	for i in 16:
		var direction := Vector2.from_angle(i * TAU / 16.0 + 0.13)
		var tail := center + direction * (20.0 + 50.0 * (1.0-strength))
		var tip := tail + direction * (16 + (i*37)%43) * (1.0-t)
		var side := direction.orthogonal() * (1.0+4.0*strength)
		var ink := Draft.GOLD if i % 2 else Draft.WHITE
		draw_colored_polygon(PackedVector2Array([tail-side, tip, tail+side]), Color(ink, 1.0-t))
	var x := lerpf(22, size.x-14, t)
	draw_colored_polygon(PackedVector2Array([Vector2(x-32,99), Vector2(x,1), Vector2(x+12,1), Vector2(x-15,99)]), Color(Draft.WHITE, strength * 0.65))
