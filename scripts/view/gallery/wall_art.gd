class_name WallArt
extends RefCounted
## The large pictures of the gallery, a few at a time from a thread, so that nothing stops while they
## come. What is no file of the project is made by its own loader. Kept until forget().

const AT_ONCE := 3
signal come(key: String, picture: Texture2D)

var _known := {}
var _wanted: Array[Dictionary] = []
## Path -> the key it is loaded for.
var _loading := {}


## `path` names the picture; `maker` makes it where there is no such file, or something else out of it.
func want(key: String, path: String, maker := Callable()) -> void:
	if _known.has(key):
		come.emit(key, _known[key])
	elif not _wanted.any(func(job: Dictionary) -> bool: return job.key == key) and key not in _loading.values():
		_wanted.append({"key": key, "path": path, "maker": maker})


func picture(key: String) -> Texture2D:
	return _known.get(key)


## Another actor: the pictures of the last one go. What a thread is still loading comes in vain.
func forget() -> void:
	_known.clear()
	_wanted.clear()
	for path: String in _loading:
		_loading[path] = ""


func busy() -> bool:
	return not _wanted.is_empty() or not _loading.is_empty()


## Once a frame.
func pump() -> void:
	for path: String in _loading.keys():
		var state := ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var key: String = _loading[path]
		_loading.erase(path)
		var art := ResourceLoader.load_threaded_get(path) as Texture2D if state == ResourceLoader.THREAD_LOAD_LOADED else null
		_keep(key, art)
	# The dummy textures of a run without a window do not bear several at once.
	var limit := 1 if DisplayServer.get_name() == "headless" else AT_ONCE
	while not _wanted.is_empty() and _loading.size() < limit:
		var job: Dictionary = _wanted.pop_front()
		if job.maker.is_valid():
			_keep(job.key, job.maker.call())
			# One of those in a frame.
			return
		if _loading.has(job.path):
			_wanted.push_back(job)
			return
		if ResourceLoader.exists(job.path) and ResourceLoader.load_threaded_request(job.path, "Texture2D") == OK:
			_loading[job.path] = job.key


func _keep(key: String, art: Texture2D) -> void:
	if key.is_empty() or art == null:
		return
	_known[key] = art
	come.emit(key, art)


## The paths a thread still works on, for whoever sees to them after the gallery is gone.
func leave() -> Array:
	var paths := _loading.keys()
	_loading.clear()
	_wanted.clear()
	_known.clear()
	return paths
