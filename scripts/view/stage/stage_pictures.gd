class_name StagePictures
extends RefCounted
## Portraits in full size for the stage of the menus. A thread loads them, so that nothing stops
## while the pointer runs over a hundred heroes; until one is there the small picture of the menu
## shows. Only the last few are kept.

const KEPT := 10
const AT_ONCE := 2
## Of an actor: its small picture, or null (MenuPreviewCache).
var small := Callable()
var _known := {}
var _wanted: Array[String] = []
var _loading := {}


## The picture of an actor, as good as there is one by now. The full one comes later, see news().
func of(id: String) -> Texture2D:
	if _known.has(id):
		# The last one asked for is the last one to go.
		var picture: Texture2D = _known[id]
		_known.erase(id)
		_known[id] = picture
		return picture
	var path := TableStyle.menu_portrait_path(id)
	if path.is_empty() or DisplayServer.get_name() == "headless" or not small.is_valid():
		_keep(id, load(path) as Texture2D if not path.is_empty() else TableStyle.portrait(id))
		return _known[id]
	if id not in _wanted and path not in _loading:
		_wanted.append(id)
	return small.call(id)


## The outline that belongs to it; null where the whole picture is the figure.
static func outline(id: String) -> Texture2D:
	var path := HoloStand.mask_path(id)
	return load(path) if ResourceLoader.exists(path) else null


## Whether the full picture is there.
func full(id: String) -> bool:
	return _known.has(id)


## Once a frame. The actors whose full picture has come. `busy`: a path somebody else is loading.
func news(busy := Callable()) -> Array[String]:
	var come: Array[String] = []
	for path: String in _loading.keys():
		var state := ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var id: String = _loading[path]
		_loading.erase(path)
		var picture := ResourceLoader.load_threaded_get(path) as Texture2D if state == ResourceLoader.THREAD_LOAD_LOADED else null
		_keep(id, picture if picture != null else small.call(id))
		come.append(id)
	# The newest wish first: who the pointer has left behind can wait.
	while not _wanted.is_empty() and _loading.size() < AT_ONCE:
		var id: String = _wanted.pop_back()
		var path := TableStyle.menu_portrait_path(id)
		if busy.is_valid() and busy.call(path):
			_wanted.push_back(id)
			break
		if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			_loading[path] = id
		_wanted = _wanted.slice(-3)
	return come


func _keep(id: String, picture: Texture2D) -> void:
	_known[id] = picture
	while _known.size() > KEPT:
		_known.erase(_known.keys()[0])


## The paths a thread still works on, for whoever sees to them after the menu is gone.
func leave() -> Array:
	var paths := _loading.keys()
	_loading.clear()
	_wanted.clear()
	_known.clear()
	return paths
