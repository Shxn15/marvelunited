class_name StateCodec
extends RefCounted
## The whole rule state of a match as plain data (only numbers, strings, arrays and
## dictionaries, safe for FileAccess.store_var without objects), and back. Saves keep
## it next to the move journal: when a later version plays the journal differently,
## the game continues from this state instead of losing the save.
##
## Walks the same variables as StateSnapshot (script variables of the controller and of
## every state object reachable from it). Objects become {"@o": n}, arrays and
## dictionaries {"@c": n} so shared containers (a solo hand, the turn's storyline entry)
## stay shared. Only an idle table can be encoded: a waiting choice or queued step holds
## callbacks, which have no data form.

const VERSION := 1
const SKIP := StateSnapshot.SKIP

var _objects: Array = []        # [{"script": ..., "fields": {...}}]
var _object_ids := {}           # instance id -> index
var _containers: Array = []     # [{"a": [...]}] or [{"d": [[k, v], ...]}]
var _container_ids: Array = []  # [[original, index], ...]
var _inner := {}                # inner-class script -> "inner:<outer path>:<name>"
var error := ""


## Plain data for the idle table `g`, or {} with the reason in `error`.
static func encode(g: GameController, codec: StateCodec = null) -> Dictionary:
	var c := codec if codec != null else StateCodec.new()
	if g.is_busy() and not g.game_over:
		c.error = "busy"
		return {}
	c._object(g)
	if not c.error.is_empty():
		return {}
	return {"version": VERSION, "objects": c._objects, "containers": c._containers}


## Writes `data` into `g`, which must be set up for the same scenario (it supplies
## content and effects). Returns false, leaving `g` untouched, when the data is unusable.
static func decode(g: GameController, data: Dictionary) -> bool:
	if int(data.get("version", 0)) != VERSION or not data.get("objects") is Array or not data.get("containers") is Array:
		return false
	var entries: Array = data.objects
	if entries.is_empty():
		return false
	var made: Array = [g]
	for i in range(1, entries.size()):
		var object := _instantiate(str(entries[i].get("script", "")))
		if object == null:
			return false
		made.append(object)
	var containers: Array = []
	for entry: Dictionary in data.containers:
		containers.append([] if entry.has("a") else {})
	for i in containers.size():
		var entry: Dictionary = data.containers[i]
		if entry.has("a"):
			for item: Variant in entry.a:
				containers[i].append(_value(item, made, containers))
		else:
			for pair: Array in entry.d:
				containers[i][_value(pair[0], made, containers)] = _value(pair[1], made, containers)
	for i in entries.size():
		var target: Object = made[i]
		var fields: Dictionary = entries[i].get("fields", {})
		for name: String in fields:
			if i == 0 and name in SKIP:
				continue
			_assign(target, name, _value(fields[name], made, containers))
	# The encoded table was idle: nothing of the fresh setup's own run may remain.
	g._queue.clear()
	g._staging.clear()
	g.waiting = false
	if not fields_have(entries[0], "pending"):
		g.pending = {}
	return true


static func fields_have(entry: Dictionary, name: String) -> bool:
	return (entry.get("fields", {}) as Dictionary).has(name)


func _object(target: Object) -> Variant:
	if target is RandomNumberGenerator:
		return {"@rng": [str(target.seed), str(target.state)]}
	if not target is RefCounted or target.get_script() == null or target is ContentDB or target is EffectLibrary:
		error = "no data form for %s" % target
		return null
	var key := target.get_instance_id()
	if _object_ids.has(key):
		return {"@o": _object_ids[key]}
	var index := _objects.size()
	_object_ids[key] = index
	var entry := {"script": _script_key(target.get_script()), "fields": {}}
	_objects.append(entry)
	var root := target is GameController
	for property in target.get_property_list():
		if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var name: String = property.name
		if root and name in SKIP:
			continue
		entry.fields[name] = _encode(target.get(name))
	return {"@o": index}


func _encode(value: Variant) -> Variant:
	match typeof(value):
		TYPE_OBJECT:
			return null if value == null else _object(value)
		TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			error = "no data form for %s" % type_string(typeof(value))
			return null
		TYPE_ARRAY, TYPE_DICTIONARY:
			for known: Array in _container_ids:
				if is_same(known[0], value):
					return {"@c": known[1]}
			var index := _containers.size()
			_container_ids.append([value, index])
			var entry := {}
			_containers.append(entry)
			if value is Array:
				entry.a = (value as Array).map(func(item: Variant) -> Variant: return _encode(item))
			else:
				var pairs: Array = []
				for k: Variant in value:
					pairs.append([_encode(k), _encode(value[k])])
				entry.d = pairs
			return {"@c": index}
	return value


func _script_key(script: Script) -> String:
	if not script.resource_path.is_empty():
		_note_inner(script)
		return script.resource_path
	if not _inner.has(script):
		for global: Dictionary in ProjectSettings.get_global_class_list():
			_note_inner(load(str(global.path)) as Script)
	if not _inner.has(script):
		error = "unknown inner class"
		return ""
	return _inner[script]


func _note_inner(script: Script) -> void:
	if script == null:
		return
	var constants := script.get_script_constant_map()
	for name: String in constants:
		var inner: Variant = constants[name]
		if inner is Script and (inner as Script).resource_path.is_empty() and not _inner.has(inner):
			_inner[inner] = "inner:%s:%s" % [script.resource_path, name]


static func _instantiate(key: String) -> Object:
	var script: Script
	if key.begins_with("inner:"):
		var parts := key.split(":")
		var outer := parts.slice(1, parts.size() - 1)
		var path := ":".join(outer)
		if not ResourceLoader.exists(path):
			return null
		script = (load(path) as Script).get_script_constant_map().get(parts[-1]) as Script
	elif ResourceLoader.exists(key):
		script = load(key) as Script
	if script == null or not script.can_instantiate():
		return null
	return script.new()


static func _value(item: Variant, made: Array, containers: Array) -> Variant:
	if item is Dictionary:
		if item.has("@o"):
			return made[int(item["@o"])] if int(item["@o"]) < made.size() else null
		if item.has("@c"):
			return containers[int(item["@c"])] if int(item["@c"]) < containers.size() else null
		if item.has("@rng"):
			var rng := RandomNumberGenerator.new()
			rng.seed = int(str(item["@rng"][0]))
			rng.state = int(str(item["@rng"][1]))
			return rng
	return item


## Sets one variable; a variable a newer version renamed or removed is skipped, and a
## typed array keeps its type.
static func _assign(target: Object, name: String, value: Variant) -> void:
	if not name in target:
		return
	var current: Variant = target.get(name)
	if current is Array and (current as Array).is_typed() and value is Array:
		var typed: Array = (current as Array).duplicate()
		typed.clear()
		typed.append_array(value)
		target.set(name, typed)
	elif current is RandomNumberGenerator and value is RandomNumberGenerator:
		current.seed = value.seed
		current.state = value.state
	else:
		target.set(name, value)
