extends RefCounted
## The pictures of the phones. Only the game can register one; no request ever becomes a path of a
## file. They are cut, made small and packed in threads, so that the TV does not stop for them:
## from the file itself where there is one, in a build out of the imported texture.

const HUD := ["move_sticker", "attack_sticker", "heroic_sticker", "wild_sticker", "special_sticker", "life", "masterplan", "lock", "check"]
const TOKENS := ["civilian", "thug", "doombot", "threat", "crisis", "bam", "journalist", "senator_kelly", "cerebro", "dna", "hunted", "bomb", "spider_bot", "random_card", "rick_jones",
	"spot_a", "spot_b", "spot_c", "spot_d", "spot_e", "spot_f"]
## Pictures of the empty table of the menus and of a projector on it, in blue and in red.
const STAGES := {"stage-blue": "res://assets/gui/phone/stage_blue.webp", "stage-red": "res://assets/gui/phone/stage_red.webp",
	"foot-blue": "res://assets/gui/phone/foot_blue.webp", "foot-red": "res://assets/gui/phone/foot_red.webp"}
const CACHE_LIMIT := 32 * 1024 * 1024
const WORKERS := 3
## Parts of a printed card, all of them have the same layout: the picture of a location between its
## slots and its text, the head of a henchman, the picture of a hero card.
const PLACE := Rect2(0.05, 0.265, 0.90, 0.48)
const HENCHMAN := Rect2(0.065, 0.195, 0.33, 0.465)
const MOOD := Rect2(0.186, 0.130, 0.628, 0.440)
const HEADS := "res://data/figure_heads.json"

static var _heads := {}
## Key -> [path or func() -> Texture2D, part of it, largest size, how it is packed].
var _sources := {}
var _cache := {}
var _bytes := 0
## Task of the thread pool -> the order it works on.
var _tasks := {}
var _orders := {}


enum Pack {LOSSLESS, SMALL, FINE, MASK}


class Order extends RefCounted:
	var key := ""
	var path := ""
	var image: Image
	var part := Rect2()
	var most := Vector2i.ZERO
	var pack := Pack.SMALL
	var result := []


func _init() -> void:
	for name: String in HUD:
		_add(name, HudSkin.BASE + name + ".png", Rect2(), Vector2i(192, 192), Pack.LOSSLESS)
	for name: String in TOKENS:
		_add(name, PlaceTokens.path(name), Rect2(), Vector2i(192, 192), Pack.LOSSLESS)
	for name: String in STAGES:
		_add(name, STAGES[name], Rect2(), Vector2i(1688, 780), Pack.FINE)
	_add("icon", _icon, Rect2(), Vector2i(180, 180), Pack.LOSSLESS)


func _add(key: String, source: Variant, part: Rect2, most: Vector2i, pack: Pack) -> String:
	if not _sources.has(key):
		_sources[key] = [source, part, most, pack]
	return key


# ---------------------------------------------------------------- what there is

## A hero or a villain to stand on the table: his picture, and as "m-…" its outline.
func figure(id: String) -> String:
	var name := id.replace("/", "__")
	var path := TableStyle.menu_portrait_path(id)
	_add("f-" + name, path if not path.is_empty() else TableStyle.portrait.bind(id), Rect2(), Vector2i(760, 760), Pack.SMALL)
	var mask := HoloStand.mask_path(id)
	if ResourceLoader.exists(mask):
		_add("m-" + name, mask, Rect2(), Vector2i(760, 760), Pack.MASK)
	return name


## Only his head, small, for the band of the selection.
func head(id: String) -> String:
	var path := TableStyle.menu_portrait_path(id)
	return _add("b-" + id.replace("/", "__"), path if not path.is_empty() else TableStyle.portrait.bind(id), _head_part(id), Vector2i(230, 252), Pack.SMALL)


## Where the head is (data/figure_heads.json): left, right and top, as parts of the picture.
static func head_box(id: String) -> Array:
	if _heads.is_empty():
		_heads = JSON.parse_string(FileAccess.get_file_as_string(HEADS))
	return _heads.get(id, _heads.get(id.trim_suffix("_hero"), [0.14, 0.86, 0.03]))


static func _head_part(id: String) -> Rect2:
	var box := head_box(id)
	var wide: float = clampf((box[1] - box[0]) * 1.06, 0.55, 1.0)
	var left := clampf((box[0] + box[1] - wide) * 0.5, 0.0, 1.0 - wide)
	# As high as the key it is seen on, for portraits of 5 to 7.
	return Rect2(left, maxf(0.0, box[2] - 0.03), wide, wide * 0.77)


func place(loc: LocationState) -> String:
	return _add("o-" + loc.id, loc.texture, PLACE, Vector2i(900, 480), Pack.SMALL)


func card(front: HeroCard) -> String:
	return art(front.art, ActionArt.front.bind(front))


## Any printed card. `fallback`: func() -> Texture2D, for art that lies beside the game.
func art(path: String, fallback := Callable()) -> String:
	var source: Variant = path if ResourceLoader.exists(path) else fallback
	return _add("c-" + path.sha256_text().left(20), source, Rect2(), Vector2i(960, 960), Pack.FINE)


func henchman(threat: ThreatCard) -> String:
	return _add("t-" + threat.art.sha256_text().left(20), threat.art, HENCHMAN, Vector2i(300, 300), Pack.SMALL)


## One of the four faces a hero makes on his cards; every symbol has a picture of its own.
func mood(hero_id: String, path: String) -> String:
	return _add("r-%s-%s" % [hero_id, path.sha256_text().left(12)], path, MOOD, Vector2i(260, 260), Pack.SMALL)


# ---------------------------------------------------------------- how it gets to a phone

## [bytes, type], [] if there is none, null while it is made.
func serve(key: String) -> Variant:
	if _cache.has(key):
		return _cache[key]
	if not _sources.has(key):
		return []
	_collect()
	if _cache.has(key):
		return _cache[key]
	if not _orders.has(key) and _tasks.size() < WORKERS:
		var order := _order(key)
		if order == null:
			return []
		_orders[key] = order
		_tasks[WorkerThreadPool.add_task(_make.bind(order))] = order
	return null


func _order(key: String) -> Order:
	var source: Array = _sources[key]
	var order := Order.new()
	order.key = key
	order.part = source[1]
	order.most = source[2]
	order.pack = source[3]
	if source[0] is String and FileAccess.file_exists(source[0]) and str(source[0]).get_extension().to_lower() in ["webp", "png", "jpg", "jpeg"]:
		order.path = source[0]
		return order
	return order if _read_texture(order, source[0]) else null


## A build has no original files, only textures.
static func _read_texture(order: Order, source: Variant) -> bool:
	if source is Callable:
		var made: Variant = source.call() if source.is_valid() else null
		if made is Image:
			order.image = made
		elif made is Texture2D:
			order.image = made.get_image()
	elif not str(source).is_empty() and ResourceLoader.exists(source):
		order.image = (load(source) as Texture2D).get_image()
	return order.image != null and not order.image.is_empty()


func _collect() -> void:
	for task: int in _tasks.keys():
		if not WorkerThreadPool.is_task_completed(task):
			continue
		WorkerThreadPool.wait_for_task_completion(task)
		var order: Order = _tasks[task]
		_tasks.erase(task)
		_orders.erase(order.key)
		if order.result.is_empty() and not order.path.is_empty() and _read_texture(order, _sources[order.key][0]):
			# The file is something else than its name says: the way over the imported texture.
			order.path = ""
			_orders[order.key] = order
			_tasks[WorkerThreadPool.add_task(_make.bind(order))] = order
			continue
		_keep(order.key, order.result)


func _keep(key: String, result: Array) -> void:
	_cache[key] = result
	if result.is_empty():
		return
	_bytes += result[0].size()
	while _bytes > CACHE_LIMIT and _cache.size() > 1:
		var oldest: String = _cache.keys().front()
		_bytes -= _cache[oldest][0].size() if not _cache[oldest].is_empty() else 0
		_cache.erase(oldest)


## In a thread.
static func _make(order: Order) -> void:
	var image := order.image
	if image == null:
		image = _read_file(order.path)
		if image == null:
			return
		if order.pack == Pack.FINE and not order.part.has_area() and order.path.ends_with(".webp") \
				and image.get_width() <= order.most.x and image.get_height() <= order.most.y:
			# As good and as small as it gets already.
			order.result = [FileAccess.get_file_as_bytes(order.path), "image/webp"]
			return
	if image.is_compressed() and image.decompress() != OK:
		return
	image.clear_mipmaps()
	if order.part.has_area():
		var size := Vector2(image.get_size())
		image = image.get_region(Rect2i(Rect2(order.part.position * size, order.part.size * size)))
	var factor := minf(1.0, minf(float(order.most.x) / image.get_width(), float(order.most.y) / image.get_height()))
	if factor < 1.0:
		image.resize(maxi(1, roundi(image.get_width() * factor)), maxi(1, roundi(image.get_height() * factor)), Image.INTERPOLATE_LANCZOS)
	match order.pack:
		Pack.MASK:
			image.convert(Image.FORMAT_L8)
			order.result = [image.save_png_to_buffer(), "image/png"]
		Pack.LOSSLESS:
			order.result = [image.save_png_to_buffer(), "image/png"]
		Pack.SMALL:
			# Seven times as fast as WebP, and a list of heroes asks for many at once.
			order.result = [image.save_jpg_to_buffer(0.88), "image/jpeg"]
		_:
			order.result = [image.save_webp_to_buffer(true, 0.90), "image/webp"]


static func _read_file(path: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(path)
	var image := Image.new()
	var state := ERR_FILE_UNRECOGNIZED
	match path.get_extension().to_lower():
		"webp":
			state = image.load_webp_from_buffer(bytes)
		"png":
			state = image.load_png_from_buffer(bytes)
		"jpg", "jpeg":
			state = image.load_jpg_from_buffer(bytes)
	return image if state == OK else null


## The game's logo on its dark blue, for the home screen of a phone.
static func _icon() -> Image:
	var logo := (load("res://assets/gui/brand_logo.png") as Texture2D).get_image()
	if logo.is_compressed():
		logo.decompress()
	logo.clear_mipmaps()
	logo.convert(Image.FORMAT_RGBA8)
	logo.resize(156, roundi(156.0 * logo.get_height() / logo.get_width()), Image.INTERPOLATE_LANCZOS)
	var icon := Image.create(180, 180, false, Image.FORMAT_RGBA8)
	icon.fill(Color("#07152a"))
	icon.blend_rect(logo, Rect2i(Vector2i.ZERO, logo.get_size()), (icon.get_size() - logo.get_size()) / 2)
	return icon


## Nothing may still work when the game ends.
func leave() -> void:
	for task: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()
	_orders.clear()
