extends RefCounted
## Only the PC can register an image. No URL is ever converted to a file path.
## Use imported textures (also available in a PCK) and a bounded encoded cache.
const HUD := [
	"window_dark","panel_dark","hero_ribbon","mark","portrait_frame_arctic","portrait_frame_ruby",
	"move_sticker","attack_sticker","heroic_sticker","wild_sticker","special_sticker",
	"wedge_move","wedge_attack","wedge_heroic","wedge_wild","wedge_special","wedge_muted",
	"action_selected","life","masterplan","lock","check","target","go","heroic_highlight","move_highlight",
	"scroll_track_v","scroll_thumb_v_normal","scroll_thumb_v_hover","scroll_thumb_v_pressed",
]
const CACHE_LIMIT := 8 * 1024 * 1024
var visible := {}
var _fixed := {}
var _cache := {}
var _bytes := 0


func _init() -> void:
	for name in HUD:
		_fixed[name] = HudSkin.BASE + name + ".png"
	for button in ["btn_primary", "btn_paper", "action", "choice"]:
		for state in ["normal", "hover", "pressed", "disabled"]:
			var key: String = button + "_" + state
			_fixed[key] = HudSkin.BASE + key + ".png"
	for token in ["civilian","thug","threat","crisis","bam"]:
		_fixed[token] = "res://assets/textures/tokens/%s.svg" % token
	_fixed.logo = "res://assets/gui/brand_logo.png"


func begin() -> void:
	visible.clear()


func portrait(id: String) -> String:
	var key := "p-" + id
	visible[key] = HudSkin.portrait.bind(id)
	return key


func location(loc: LocationState) -> String:
	var key := "l-" + loc.id
	var path := "res://assets/previews/locations/%s.webp" % loc.id
	visible[key] = path if ResourceLoader.exists(path) else loc.texture
	return key


func front(card: HeroCard) -> String:
	var key := "c-" + card.owner_id + "-" + card.art.sha256_text().left(16)
	visible[key] = ActionArt.front.bind(card)
	return key


## The game's logo on its dark blue, as the icon on a home screen.
func _icon() -> Image:
	var logo := (load(_fixed.logo) as Texture2D).get_image()
	if logo.is_compressed():
		logo.decompress()
	logo.clear_mipmaps()
	logo.convert(Image.FORMAT_RGBA8)
	logo.resize(156, roundi(156.0 * logo.get_height() / logo.get_width()), Image.INTERPOLATE_LANCZOS)
	var icon := Image.create(180, 180, false, Image.FORMAT_RGBA8)
	icon.fill(Color("#07152a"))
	icon.blend_rect(logo, Rect2i(Vector2i.ZERO, logo.get_size()), (icon.get_size() - logo.get_size()) / 2)
	return icon


func serve(key: String) -> Array:
	if key == "icon":
		if not _cache.has(key):
			_cache[key] = [_icon().save_png_to_buffer(), "image/png"]
			_bytes += _cache[key][0].size()
		return _cache[key]
	if key not in _fixed and key not in visible and key not in ["title.ttf","body.ttf"]:
		return []
	if _cache.has(key):
		return _cache[key]
	var result: Array
	if key in ["title.ttf","body.ttf"]:
		# Agency is imported as .fontdata in the Windows export. The body
		# font is packaged as raw TTF by the project's export filter.
		if key == "title.ttf":
			var title := load("res://assets/fonts/AgencyFB-Bold.ttf") as FontFile
			result = [title.data, "font/ttf"]
		else:
			result = [FileAccess.get_file_as_bytes("res://assets/fonts/Manrope-Regular.ttf"), "font/ttf"]
	else:
		var source: Variant = _fixed.get(key, visible.get(key))
		var tex: Texture2D
		if source is Callable:
			tex = source.call()
		elif source != "" and ResourceLoader.exists(source):
			tex = load(source)
		if tex == null:
			return []
		var image := tex.get_image()
		if image == null or image.is_empty():
			return []
		if image.is_compressed() and image.decompress() != OK:
			return []
		image.clear_mipmaps()
		var limit := 960 if key.begins_with("c-") else 360
		if key not in _fixed and image.get_height() > limit:
			image.resize(roundi(limit * float(image.get_width()) / image.get_height()), limit, Image.INTERPOLATE_BILINEAR)
		if key in _fixed:
			result = [image.save_png_to_buffer(), "image/png"]
		else:
			result = [image.save_webp_to_buffer(true, 0.9), "image/webp"]
	_bytes += result[0].size()
	_cache[key] = result
	while _bytes > CACHE_LIMIT and not _cache.is_empty():
		var oldest: String = _cache.keys().front()
		_bytes -= _cache[oldest][0].size()
		_cache.erase(oldest)
	return result
