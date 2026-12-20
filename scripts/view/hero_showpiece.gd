extends Control

static var studio_profile := preload("res://design/studio.tres")
## Animated portrait. Preview texture immediately, then only request the
## highlighted original. Never wait for disk I/O or publish an obsolete image.
const Cache := preload("res://scripts/view/menu_preview_cache.gd")
const Draft := preload("res://scripts/view/hero_skin.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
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
var _actor_id := ""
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


func present(id: String, tint: Color, preview: Texture2D, badge: String, villain := false) -> void:
	if _actor_id != id:
		_actor_id = id
		_requested = false
		_deadline = Time.get_ticks_msec() + 85
		_full = false
		_arrival = 1.0
		_flash = 0.0
		_light.set_shader_parameter("accent", tint)
		_foil.set_shader_parameter("accent", tint)
		_foil.set_shader_parameter("villain", villain)
		_set_picture(preview)
	elif not _full:
		offer_preview(preview)
	_foil.set_shader_parameter("selected", not badge.is_empty())
	_badge.visible = not badge.is_empty()
	_badge.text = badge


func _set_picture(image: Texture2D) -> void:
	# Use the actual crop of atlas-backed villain portraits. The foil shader
	# projects the card in local UV space, then samples just this region.
	var region := Vector4(0,0,1,1)
	if image is AtlasTexture:
		var crop: Rect2 = image.region
		var dims: Vector2 = image.atlas.get_size()
		region = Vector4(crop.position.x/dims.x,crop.position.y/dims.y,crop.size.x/dims.x,crop.size.y/dims.y)
		image = image.atlas
	_foil.set_shader_parameter("region_uv", region)
	_picture.texture = image
	_picture.visible = image != null


func offer_preview(image: Texture2D) -> void:
	if _picture.texture == null and not _full and image != null:
		_set_picture(image)


func punch() -> void:
	_flash = 1.0


func pump(cache: Cache, allow: bool) -> void:
	if not pending_path.is_empty():
		var state := ResourceLoader.load_threaded_get_status(pending_path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			var image := ResourceLoader.load_threaded_get(pending_path) as Texture2D
			if _requested_id == _actor_id and image != null:
				_full = true
				_set_picture(image)
		pending_path = ""
	if _requested or _full or not allow or _actor_id.is_empty() or Time.get_ticks_msec() < _deadline:
		return
	var path := TableStyle.selection_portrait_path(_actor_id, false)
	if cache.has_pending(path):
		return
	_requested = true
	if not path.is_empty() and ResourceLoader.load_threaded_request(path,"Texture2D") == OK:
		pending_path = path
		_requested_id = _actor_id


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _plate:
		return
	_age += delta
	_arrival = move_toward(_arrival, 0, delta * studio_profile.einblendtempo)
	_flash = move_toward(_flash, 0, delta * 2.75)
	var r := _arrival * _arrival
	var pulse := _flash * _flash
	var offset := get_local_mouse_position() - (REST + _plate.size * 0.5)
	var tilt := (1.-smoothstep(135.,300.,offset.length())) * clampf(offset.x / 34., -5., 5.)
	_angle = lerpf(_angle, studio_profile.portraet_neigung + tilt, 1.0-exp(-10.*delta))
	_foil.set_shader_parameter("yaw", _angle - 9.0*r)
	_foil.set_shader_parameter("reveal", r)
	_foil.set_shader_parameter("lock_in", pulse)
	_light.set_shader_parameter("lock_in", pulse)
	_plate.position = REST + Vector2(14*r, (cos(_age*TAU/6.)-1.0)*studio_profile.schweben + 6*r)
	_plate.scale = Vector2.ONE * (1.0 - 0.042*r + 0.032*pulse)
