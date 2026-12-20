class_name ContentDB
extends RefCounted
## Laedt alle Spielinhalte aus JSON-Dateien unter res://data.
## Neue Helden/Schurken/Orte/Maps: einfach eine JSON-Datei in den passenden Ordner legen.
## Eine Datei darf ein einzelnes Objekt oder ein Array von Objekten enthalten (jeweils mit "id").

const DATA_ROOT := "res://data"

var heroes: Dictionary = {}
var villains: Dictionary = {}
var locations: Dictionary = {}
## 3D maps under the board (data/maps): scene, sky, traffic, music playlist.
var maps: Dictionary = {}
var scenario: Dictionary = {}
var chaos: Dictionary = {}


func load_all(root: String = DATA_ROOT) -> void:
	if FileAccess.file_exists(root + "/chaos.json"):
		chaos = _load_json(root + "/chaos.json")
	heroes = _load_dir(root + "/heroes")
	villains = _load_dir(root + "/villains")
	locations = _load_dir(root + "/locations")
	maps = _load_dir(root + "/maps")
	var sc = _load_json(root + "/scenario.json")
	scenario = sc if sc is Dictionary else {}


func _load_dir(path: String) -> Dictionary:
	var result := {}
	var dir := DirAccess.open(path)
	if dir == null:
		push_warning("ContentDB: Ordner nicht gefunden: " + path)
		return result
	var files := Array(dir.get_files())
	files.sort()
	for f in files:
		if not str(f).ends_with(".json"):
			continue
		var data = _load_json(path + "/" + f)
		var items: Array = data if data is Array else [data]
		for item in items:
			if item is Dictionary and item.has("id"):
				result[str(item["id"])] = item
	return result


func _load_json(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("ContentDB: Datei nicht lesbar: " + path)
		return null
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	if err != OK:
		push_error("ContentDB: JSON-Fehler in %s (Zeile %d): %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data
