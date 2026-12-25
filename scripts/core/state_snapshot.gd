class_name StateSnapshot
extends RefCounted
## In-place copy of a match's state, for undo. capture() records the script variables
## of the controller and of every state object reachable from it (heroes, locations,
## villain, threats, decks, cards, six, gauntlet, behaviours). Containers are copied;
## a container shared by two places (the turn's entry is also a storyline entry) stays
## shared. restore() writes the values back into the same objects, so views keep their
## references. Content, effects, presentation and the step queue are left out.

## Controller variables that are not match state (content, presentation, timing, undo).
const SKIP := ["db", "effects", "scenario", "paced", "spectator", "_replaying", "waiting", "flowing", "flow_open", "_queue",
	"_staging", "_in_step", "_processing", "_collecting_placements", "_placement_cues", "_shown",
	"elapsed_before_ms", "match_started_ms", "undo_stack", "undo_enabled", "bot_heroes",
	"away_heroes", "away_questions"]

## [object, {property: copied value}] in capture order, without the controller: the
## controller keeps the snapshot (undo stack), so holding it here would be a cycle.
var _fields: Array = []
var _root_values: Dictionary = {}
var _rng_state := 0
## Copies of containers by content hash: [[original, copy], ...], to keep sharing.
var _containers := {}
var _visited := {}
static var _variables := {}
## The bot thinks on another thread (BotMind).
static var _guard := Mutex.new()


static func capture(g: GameController) -> StateSnapshot:
	var snapshot := StateSnapshot.new()
	snapshot._rng_state = g.rng.state
	snapshot._visit(g)
	snapshot._containers.clear()
	snapshot._visited.clear()
	return snapshot


## Puts every recorded value back. A snapshot is restored at most once.
func restore(g: GameController) -> void:
	for property in _root_values:
		g.set(property, _root_values[property])
	for entry in _fields:
		var target: Object = entry[0]
		var values: Dictionary = entry[1]
		for property in values:
			target.set(property, values[property])
	g.rng.state = _rng_state
	_fields.clear()
	_root_values.clear()


## The script variables of `target` that are match state (the controller without SKIP).
## Cached per script: get_property_list() is the slow part of a capture.
static func variables(target: Object) -> PackedStringArray:
	var script: Script = target.get_script()
	_guard.lock()
	var known: Variant = _variables.get(script)
	_guard.unlock()
	if known != null:
		return known
	var names := PackedStringArray()
	var root := target is GameController
	for property in target.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not (root and property.name in SKIP):
			names.append(property.name)
	_guard.lock()
	_variables[script] = names
	_guard.unlock()
	return names


func _is_state(value: Object) -> bool:
	return value is RefCounted and value.get_script() != null \
		and not value is ContentDB and not value is EffectLibrary


func _visit(target: Object) -> void:
	if not _is_state(target) or _visited.has(target.get_instance_id()):
		return
	_visited[target.get_instance_id()] = true
	var values := {}
	for name: String in variables(target):
		values[name] = _copy(target.get(name))
	if target is GameController:
		_root_values = values
	else:
		_fields.append([target, values])


func _copy(value: Variant) -> Variant:
	match typeof(value):
		TYPE_OBJECT:
			if value != null:
				_visit(value)
			return value
		TYPE_ARRAY, TYPE_DICTIONARY:
			var key := hash(value)
			for known in _containers.get(key, []):
				if is_same(known[0], value):
					return known[1]
			var copy: Variant = value.duplicate(false)
			if not _containers.has(key):
				_containers[key] = []
			_containers[key].append([value, copy])
			if value is Array:
				for i in value.size():
					copy[i] = _copy(value[i])
			else:
				for item in value:
					if item is Object:
						_visit(item)
					copy[item] = _copy(value[item])
			return copy
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, \
				TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY, \
				TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY:
			return value.duplicate()
	return value
