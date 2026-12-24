extends Control
## Edge-anchored banner in 1600 × 900 design units. Only the paint and
## particle paths change direction. Neither type nor portraits are flipped.

const Impulse := preload("res://scripts/view/turn/turn_impulse.gd")
const Strike := preload("res://scripts/view/turn/turn_strike.gd")
const FLAME := preload("res://scripts/view/turn/flame.gdshader")
const MEDALLION := preload("res://scripts/view/turn/medallion.gdshader")
const LETTERING := preload("res://scripts/view/turn/lettering.gdshader")
const RADIUS := 155.0
const HUB := 222.0
const LETTERS := HUB + RADIUS + 37.0
const TITLE_WIDTH := 456.0
const IMPACT := 0.165
const INK := Color("#07132b")
const WINE := Color("#24091d")
const HINT := "KLICKEN ODER LEERTASTE  ·  WEITER"

var villain := false
var _dir := 1.0
var _edge := 0.0
var _ink: Color
var _accent: Color
var _impulse := Impulse.new()
var _sheet: TextureRect
var _face: TextureRect
var _paint := ShaderMaterial.new()
var _ring := ShaderMaterial.new()
var _shine := ShaderMaterial.new()
var _title := ""
var _role := ""
var _headline := _type(0)
var _caption := _type(8)
var _title_scale := Vector2.ONE
var _title_width := 0.0
var _role_width := 0.0
var _role_scale := Vector2.ONE
var _hint_panel: StyleBoxTexture
var _age := 0.0
var _out := 0.0
var _held := false
var _hub: Vector2


static func _type(tracking: int) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = HudSkin.count_font
	font.variation_embolden = 0.46
	font.variation_transform = Transform2D(Vector2(1,0.245), Vector2.DOWN, Vector2.ZERO)
	font.spacing_glyph = tracking
	return font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shine.shader = LETTERING
	material = _shine
	_paint.shader = FLAME
	_paint.set_shader_parameter("album", load("res://assets/gui/hud/turn_impulses.png"))
	_ring.shader = MEDALLION
	_sheet = HudSkin.picture(self, load("res://assets/gui/hud/turn_flames.webp"), Rect2(0,-222,1330,444))
	_sheet.show_behind_parent = true
	_sheet.material = _paint
	_face = HudSkin.picture(self, null, Rect2(Vector2.ZERO, Vector2.ONE*RADIUS*2.6))
	_face.pivot_offset = _face.size*0.5
	_face.material = _ring
	add_child(_impulse)
	_hint_panel = HudSkin.panel("panel_dark")


func prepare(id: String, title: String, hostile: bool) -> void:
	villain = hostile
	_dir = -1.0 if villain else 1.0
	_ink = WINE if villain else INK
	_accent = Color("#ff533c") if villain else Color("#20eeff")
	_shine.set_shader_parameter("reflection", _accent)
	_paint.set_shader_parameter("villain", villain)
	_ring.set_shader_parameter("villain", villain)
	_title = title.to_upper()
	_role = "SCHURKENZUG" if villain else "HELDENZUG"
	# Keep short names at full cap height. Longer names use a little more
	# condensation before shrinking, with the same clear gap to the ring.
	var width := _headline.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 108).x
	var fit := minf(1.0, TITLE_WIDTH / maxf(width, 1.0))
	_title_scale = Vector2(fit, minf(1.0, fit*1.35))
	_title_width = width * fit
	_fit_role(TITLE_WIDTH * 2.0)
	_portrait(id)


func _fit_role(room: float) -> void:
	var width := _caption.get_string_size(_role, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	var fit := minf(1.0, room / maxf(width, 1.0))
	_role_scale = Vector2(fit, minf(1.0, fit * 1.35))
	_role_width = width * fit


## The same banner as the headline of the end screen: a short result is written larger.
func prepare_result(id: String, title: String, role: String, hostile: bool) -> void:
	prepare(id, title, hostile)
	_role = role.to_upper()
	_fit_role(TITLE_WIDTH + 24.0)
	_impulse.endless = true
	_paint.set_shader_parameter("wild", 1.0)
	var more := clampf(TITLE_WIDTH * 0.85 / maxf(_title_width, 1.0), 1.0, 1.34)
	_title_scale *= Vector2(more, 1.0 + (more - 1.0) * 0.65)
	_title_width *= more
	_sheet.pivot_offset = Vector2(_sheet.size.x if villain else 0.0, _sheet.size.y * 0.5)


## Keeps the headline at its place, `middle` in design units from the top; it never flies out.
## `reach` lengthens the flames: 1 ends them where the beaten villain's ring is.
func pose_result(view: Vector2, elapsed: float, zoom: float, middle: float, reach := 1.0) -> void:
	pose(view, elapsed, 0.0, true)
	_held = false
	# The flames end where the beaten villain's ring is, also on a wide screen.
	_sheet.scale.x = (1.62 if villain else 1.34) * (1.0 + maxf(0.0, view.x / scale.x - 1600.0) / 2652.0) * reach
	position = Vector2(view.x * (1.0 - zoom) if villain else 0.0, view.y * 0.5 + (middle - 450.0) * scale.y)
	scale *= zoom


func _portrait(id: String) -> void:
	# Use the full card back/turn art and the same face landmarks as the HUD.
	# In particular, avoid enlarging the small menu previews in exported builds.
	var path := TableStyle.selection_portrait_path(id, false)
	var art: Texture2D
	if path.is_empty() or path.ends_with(".tres"):
		art = TableStyle.portrait(id)
	else:
		art = load(path)
	var uv := Vector4(0.5, 0.5, 0.74, 0.74)
	if art != null:
		uv = face_crop(id, art)
	else:
		# Group turns, e.g. S.H.I.E.L.D., have no individual card back.
		var sigil := "res://assets/gui/%s/sigil.svg" % id
		art = load(sigil) if ResourceLoader.exists(sigil) else HudSkin.art("heroic_sticker")
	_face.texture = art
	_ring.set_shader_parameter("crop", uv)


## Middle of the face and what the ring shows around it, as parts of the picture.
static func face_crop(id: String, art: Texture2D) -> Vector4:
	var crop: Vector2 = HudSkin.CROP.get(id, Vector2(0.5, 1.0))
	var aspect := float(art.get_height()) / art.get_width()
	var span := minf(minf(1.0, crop.y + 0.095), aspect)
	var height := span / aspect
	var cx := clampf(crop.x, span*0.5, 1.0-span*0.5)
	return Vector4(cx, minf(1.0-height*0.5, height*0.5 + 0.044), span/1.81, height/1.81)


func clear() -> void:
	_face.texture = null


func pose(view: Vector2, elapsed: float, departure: float, held: bool) -> void:
	_out = departure
	_held = held
	# Keep the drawing origin inside the viewport. Placing it exactly at
	# the right edge can cull the lettering at 1.2x and 2.4x canvas scale.
	position = Vector2(0, view.y*0.47)
	scale = Vector2.ONE * minf(view.x/1600.0, view.y/900.0)
	# Follow the last streak through the far edge, also on an ultrawide.
	var canvas := view / maxf(scale.x, 0.001)
	_edge = canvas.x if villain else 0.0
	var age := _impulse.pose(elapsed, held, _edge, _dir, _paint)
	_age = age
	var shine_x := clampf((age-0.2)*1.95, 0, 1)*_sheet.size.x
	var center := (_edge + _dir*shine_x) / maxf(canvas.x, 1.0)
	_shine.set_shader_parameter("sweep", Vector4(center, 0.47, _dir*canvas.x, canvas.y*0.45))
	var runway := canvas.x - 0.78*_sheet.size.x
	var launch := smoothstep(0.28, 1.0, departure)
	_sheet.position.x = (_edge-_sheet.size.x if villain else 0.0) + _dir*runway*launch
	_paint.set_shader_parameter("departure", departure)
	var leave := smoothstep(0.0, 0.61, departure)
	var impact := smoothstep(0.135, IMPACT, age) * (1.0-smoothstep(IMPACT, 0.32, age))
	# The portrait is hammered on from in front of the table and rattles in its ring.
	var beat := _impulse.shown
	var steady := WipSettings.enabled(WipSettings.TURN_BEAT)
	var loose := Strike.rattle(beat, 0.0) + (Strike.redrawn(beat, 0) if steady else Vector3.ZERO)
	_hub = Vector2(_edge + _dir*(HUB + 155.0*leave*leave), 0)
	_face.position = _hub - _face.pivot_offset + Vector2(loose.x, loose.y)
	_face.rotation = loose.z*0.0042
	_face.scale = Vector2.ONE * (Strike.swell(Strike.FACE_BEATS if steady else Strike.FACE, beat) - 0.35*leave)
	_sheet.position.y = -222.0 + 0.6*Strike.rattle(beat, 2.0).y
	_ring.set_shader_parameter("age", age)
	_ring.set_shader_parameter("impact", impact)
	_ring.set_shader_parameter("opacity", (1.0 if beat >= 3 else 0.0)*(1.0-leave))
	queue_redraw()


func _draw() -> void:
	_flecks()
	var leave := smoothstep(0.0, 0.49, _out)
	# Both lines are stamped on one after the other, in full ink from the first exposure.
	var beat := _impulse.shown
	var steady := WipSettings.enabled(WipSettings.TURN_BEAT)
	var line := Strike.redrawn(beat, 1) if steady else Vector3.ZERO
	var x := LETTERS + 80.0*leave*leave
	var baseline := 13.0 - 31.0*(1.0-_title_scale.y)
	if beat >= Strike.HIT:
		var zoom := Strike.swell(Strike.TITLE_BEATS if steady else Strike.TITLE, beat)
		var loose := Strike.rattle(beat, 1.3)*0.7 + line
		_word(_title, _headline, 108, _title_scale*zoom, _title_width*zoom,
			x + _dir*loose.x, baseline + 35.0*(zoom-1.0) + loose.y, 1.0-leave)
	if beat >= (Strike.ROLE - 1 if steady else Strike.ROLE):
		var zoom := Strike.swell(Strike.CAPTION_BEATS if steady else Strike.CAPTION, beat)
		var loose := Strike.rattle(beat, 4.1)*0.7 + line
		_word(_role, _caption, 38, _role_scale*zoom, _role_width*zoom,
			x + _dir*loose.x, 56.0 + 29.0*(zoom-1.0) + loose.y, 1.0-leave)
	if _held:
		_hint()


func _word(text: String, font: Font, fs: int, factor: Vector2, width: float, x: float, y: float, alpha: float) -> void:
	if alpha <= 0.0:
		return
	draw_set_transform(Vector2(_edge-x-width if villain else x, y), 0, factor)
	draw_string(font, Vector2(0,2.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Color.WHITE, 0.42*alpha))
	draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(_ink, alpha))
	draw_set_transform(Vector2.ZERO)


func _hint() -> void:
	var alpha := smoothstep(0.27,0.42,_age)
	var width := HudSkin.heading.get_string_size(HINT, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	_hint_panel.modulate_color = Color(Color.WHITE, alpha)
	draw_style_box(_hint_panel, Rect2(LETTERS-26,130,width+52,60))
	draw_string(HudSkin.heading, Vector2(LETTERS,169), HINT, HORIZONTAL_ALIGNMENT_LEFT, -1, 30,
		Color(TableStyle.PAPER,alpha*(0.91 + 0.09*sin(_age*3.2))))


func _flecks() -> void:
	# Deterministic paths never consume match RNG. The hard first print sheds
	# chips in a fan, followed by thin strokes travelling towards the point.
	var burst := clampf((_impulse.fleck_time-IMPACT)/0.38,0,1)
	if burst > 0.0 and burst < 1.0:
		for i in 17:
			var ray := Vector2.from_angle(i*2.4)
			var radius := RADIUS + (1.0-pow(1.0-burst,3))*(42.0 + (i*37)%105)
			var center := _hub + ray*radius
			var color := Color.WHITE if i%4 == 0 else _accent
			_shard(center, ray, 9.0+(i*7)%17, 3.5, Color(color, 1.0-burst))
	var fade := smoothstep(0.14,0.3,_impulse.fleck_time)*(1.0-smoothstep(0.0,0.85,_out))
	for i in 12:
		var f := fposmod(_impulse.fleck_time*(1.05 + (i%5)*0.19) + i*0.379, 1.0)
		var side := 1.0 if i%2 else -1.0
		var point := Vector2(_edge + _dir*(260.0+f*995.0),side*(135.0+(i*23)%74)*(1.0-f))
		var tint := Color.WHITE if i%3 == 0 else _accent
		_shard(point, Vector2(_dir,-side*0.17), 18.0 + (i*13)%82, 1.6, Color(tint,sin(PI*f)*fade*0.84))


func _shard(at: Vector2, ray: Vector2, length_px: float, thickness: float, color: Color) -> void:
	var normal := ray.orthogonal()*thickness
	draw_colored_polygon(PackedVector2Array([at-ray*length_px, at+normal, at+ray*length_px*0.31, at-normal]),color)
