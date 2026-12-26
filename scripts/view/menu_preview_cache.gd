extends RefCounted
## Owns the compact menu texture queue, in-flight requests and cache.
## The selection view decides when complete groups become visible.
## Call clear only after transferring outstanding requests to the session.
##
## A build has the small pictures ready. In the editor they are made from the originals, in threads,
## so that the menu does not stop for each of them.

const PREVIEW_CONCURRENCY := 6
const SHRINKERS := 3
const LARGEST := 320.0
var _preview_queue: Array[Dictionary] = []
var _preview_pending: Dictionary = {}
var _preview_textures: Dictionary = {}
var _preview_remaining := {"actor": 0, "location": 0}
## Task of the thread pool -> the job whose original it makes small.
var _shrinking := {}


func enqueue(kind: String, id: String, path: String, compact: bool) -> void:
	var original := not compact and path.get_extension().to_lower() in ["webp", "png", "jpg", "jpeg"] and FileAccess.file_exists(path)
	_preview_queue.append({"kind": kind, "key": kind + ":" + id, "path": path, "compact": compact, "original": original})
	_preview_remaining[kind] += 1


## These are seen now: they come before all others.
func hurry(kind: String, ids: Array) -> void:
	var wanted := {}
	for id: String in ids:
		wanted[kind + ":" + id] = true
	var first := _preview_queue.filter(func(job: Dictionary) -> bool: return wanted.has(job.key))
	if first.is_empty():
		return
	_preview_queue = _preview_queue.filter(func(job: Dictionary) -> bool: return not wanted.has(job.key))
	first.append_array(_preview_queue)
	_preview_queue.assign(first)


## As small as the menu shows it.
static func _small(image: Image) -> Image:
	if image == null or image.is_empty() or (image.is_compressed() and image.decompress() != OK):
		return null
	var dimensions := Vector2(image.get_size())
	var factor := minf(1.0, minf(LARGEST / dimensions.x, LARGEST / dimensions.y))
	if factor < 1.0:
		image.resize(maxi(1, roundi(dimensions.x * factor)), maxi(1, roundi(dimensions.y * factor)), Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()
	return image


## In a thread: reads the picture of the project itself. Without "image" afterwards it was none.
static func _shrink(job: Dictionary) -> void:
	var bytes := FileAccess.get_file_as_bytes(job.path)
	var image := Image.new()
	var state := ERR_FILE_UNRECOGNIZED
	match str(job.path).get_extension().to_lower():
		"webp":
			state = image.load_webp_from_buffer(bytes)
		"png":
			state = image.load_png_from_buffer(bytes)
		"jpg", "jpeg":
			state = image.load_jpg_from_buffer(bytes)
	if state == OK:
		job["image"] = _small(image)


func _complete_preview(job: Dictionary, texture: Texture2D) -> void:
	# Release the full-size reference of a fallback original.
	if texture != null and not job.compact:
		var image := _small(texture.get_image())
		texture = ImageTexture.create_from_image(image) if image != null else null
	if texture != null:
		_preview_textures[job.key] = texture
	_preview_remaining[job.kind] -= 1


func _collect_shrunk() -> void:
	for task: int in _shrinking.keys():
		if not WorkerThreadPool.is_task_completed(task):
			continue
		WorkerThreadPool.wait_for_task_completion(task)
		var job: Dictionary = _shrinking[task]
		_shrinking.erase(task)
		if job.get("image") == null:
			# Something else than its name says: the way over the imported resource.
			job.original = false
			_preview_queue.push_front(job)
			continue
		_preview_textures[job.key] = ImageTexture.create_from_image(job.image)
		job.erase("image")
		_preview_remaining[job.kind] -= 1


func pump(launching: bool, hover_request_path: String) -> void:
	_collect_shrunk()
	for path in _preview_pending.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var texture: Texture2D = null
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			texture = ResourceLoader.load_threaded_get(path) as Texture2D
		_complete_preview(_preview_pending[path], texture)
		_preview_pending.erase(path)
	if launching:
		return
	# Godot 4.3's dummy texture storage does not support concurrent uploads.
	# Keep the six workers in rendered builds, serialize only the headless queue.
	var limit := 1 if DisplayServer.get_name() == "headless" else PREVIEW_CONCURRENCY
	var budget := limit
	while not _preview_queue.is_empty() and _preview_pending.size() < limit and budget > 0:
		var job: Dictionary = _preview_queue.front()
		if job.original:
			if _shrinking.size() >= SHRINKERS:
				break
			_preview_queue.pop_front()
			_shrinking[WorkerThreadPool.add_task(_shrink.bind(job))] = job
			continue
		var path: String = job.path
		if _preview_pending.has(path) or path == hover_request_path:
			break
		_preview_queue.pop_front()
		budget -= 1
		if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			_preview_pending[path] = job
		else:
			_complete_preview(job, null)


func texture(kind: String, id: String) -> Texture2D:
	return _preview_textures.get(kind + ":" + id) as Texture2D


func group_ready(kind: String) -> bool:
	return _preview_remaining[kind] == 0


func has_pending(path: String) -> bool:
	return _preview_pending.has(path)


func cached_count() -> int:
	return _preview_textures.size()


func pending_paths() -> Array:
	return _preview_pending.keys()


func clear() -> void:
	for task: int in _shrinking:
		WorkerThreadPool.wait_for_task_completion(task)
	_shrinking.clear()
	_preview_pending.clear()
	_preview_queue.clear()
	_preview_textures.clear()
