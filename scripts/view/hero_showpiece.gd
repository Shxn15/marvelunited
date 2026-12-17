extends Control
## Animated portrait. Preview texture immediately, then only request the
## highlighted original. Never wait for disk I/O or publish an obsolete image.
const Cache := preload("res://scripts/view/menu_preview_cache.gd")
const Draft := preload("res://scripts/view/hero_skin.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Breakdown := preload("res://scripts/view/hero_breakdown.gd")
const REST := Vector2(330, -18)
const FOIL := preload("res://scripts/view/hero_foil.gdshader")
const LIGHT := preload("res://scripts/view/hero_spotlight.gdshader")

var _plate: Control
var _picture: TextureRect
var _badge: Label
var _foil := ShaderMaterial.new()
var _light := ShaderMaterial.new()
var _arrival := 0.0
var _flash := 0.0
var _angle := -12.0
var _age := 0.0
var _hero_id := ""
var _full := false
var _requested := false
var _requested_id := ""
var _deadline := 0
var pending_path := ""


func build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow := ColorRect.new()
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.shader = LIGHT
	glow.material = _light
	Layout.place(self, glow, Rect2(233,-20,590,590))
	_plate = Control.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.place(self, _plate, Rect2(REST,Vector2(396,536)))
	_plate.pivot_offset = _plate.size * 0.5
	_plate.rotation_degrees = 1.5
	_picture = HudSkin.picture(_plate, null, Rect2(Vector2.ZERO, _plate.size))
	_foil.shader = FOIL
	_picture.material = _foil
	_badge = Draft.label(_plate,"",Rect2(251,42,103,34),18,Draft.INK,Draft.bold,true)
	var badge_bg := Draft.panel(Draft.GOLD, Draft.INK, 0)
	badge_bg.corner_radius_bottom_left = 12
	_badge.add_theme_stylebox_override("normal",badge_bg)
	_badge.hide()


func present(hero: Breakdown, preview: Texture2D, order: int) -> void:
	if _hero_id != hero.hero_id:
		_hero_id = hero.hero_id
		_requested = false
		_deadline = Time.get_ticks_msec() + 85
		_full = false
		_arrival = 1.0
		_flash = 0.0
		_light.set_shader_parameter("accent", hero.tint)
		_foil.set_shader_parameter("accent", hero.tint)
	if not _full:
		_picture.texture = preview
	_picture.visible = _picture.texture != null
	_foil.set_shader_parameter("selected", order > 0)
	_badge.visible = order > 0
	_badge.text = "ZUG  %d" % order


func offer_preview(image: Texture2D) -> void:
	if _picture.texture == null and not _full and image != null:
		_picture.texture = image
		_picture.show()


func punch() -> void:
	_flash = 1.0


func pump(cache: Cache, allow: bool) -> void:
	if not pending_path.is_empty():
		var state := ResourceLoader.load_threaded_get_status(pending_path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			var image := ResourceLoader.load_threaded_get(pending_path) as Texture2D
			if _requested_id == _hero_id and image != null:
				_full = true
				_picture.texture = image
				_picture.show()
		pending_path = ""
	if _requested or _full or not allow or _hero_id.is_empty() or Time.get_ticks_msec() < _deadline:
		return
	var path := TableStyle.selection_portrait_path(_hero_id, false)
	if cache.has_pending(path):
		return
	_requested = true
	if not path.is_empty() and ResourceLoader.load_threaded_request(path,"Texture2D") == OK:
		pending_path = path
		_requested_id = _hero_id


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _plate:
		return
	_age += delta
	_arrival = move_toward(_arrival, 0, delta * 4.4)
	_flash = move_toward(_flash, 0, delta * 2.75)
	var r := _arrival * _arrival
	var pulse := _flash * _flash
	var offset := get_local_mouse_position() - (REST + _plate.size * 0.5)
	var tilt := (1.-smoothstep(135.,300.,offset.length())) * clampf(offset.x / 34., -5., 5.)
	_angle = lerpf(_angle, -12.0 + tilt, 1.0-exp(-10.*delta))
	_foil.set_shader_parameter("yaw", _angle - 9.0*r)
	_foil.set_shader_parameter("reveal", r)
	_foil.set_shader_parameter("lock_in", pulse)
	_light.set_shader_parameter("lock_in", pulse)
	_plate.position = REST + Vector2(14*r, -4.5+cos(_age*TAU/6.)*4.5 + 6*r)
	_plate.scale = Vector2.ONE * (1.0 - 0.042*r + 0.032*pulse)
