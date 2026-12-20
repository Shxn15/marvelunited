extends RefCounted
## Owns the compact menu texture queue, in-flight requests and cache.
## The selection view decides when complete groups become visible.
## Call clear only after transferring outstanding requests to the session.

const PREVIEW_CONCURRENCY := 6
var _preview_queue: Array[Dictionary] = []
var _preview_pending: Dictionary = {}
var _preview_textures: Dictionary = {}
var _preview_remaining := {"actor": 0, "location": 0}

func enqueue(kind: String, id: String, path: String, compact: bool) -> void:
	_preview_queue.append({"kind": kind, "key": kind + ":" + id, "path": path, "compact": compact})
	_preview_remaining[kind] += 1


func _complete_preview(job: Dictionary, texture: Texture2D) -> void:
	if texture != null:
		# In the editor, resize a fallback original and release the full-size reference.
		if not job.compact:
			var image := texture.get_image()
			texture = null
			if image != null and not image.is_empty():
				if not image.is_compressed() or image.decompress() == OK:
					var dimensions := Vector2(image.get_size())
					var factor := minf(1.0, minf(320.0 / dimensions.x, 320.0 / dimensions.y))
					if factor < 1.0:
						image.resize(maxi(1, roundi(dimensions.x * factor)), maxi(1, roundi(dimensions.y * factor)), Image.INTERPOLATE_LANCZOS)
					image.generate_mipmaps()
					texture = ImageTexture.create_from_image(image)
		if texture != null:
			_preview_textures[job.key] = texture
	_preview_remaining[job.kind] -= 1


func pump(launching: bool, hover_request_path: String) -> void:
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
	_preview_pending.clear()
	_preview_queue.clear()
	_preview_textures.clear()
