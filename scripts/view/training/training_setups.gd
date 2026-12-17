extends RefCounted
## Saved training setups: three slots in user://training_setups.cfg. A setup is the
## seed, scenario and journal of the table, so loading replays it exactly.

const Kit := preload("res://scripts/view/training/training_kit.gd")
const Overlay := preload("res://scripts/view/training/training_overlay.gd")
const PATH := "user://training_setups.cfg"
const SLOTS := 3


static func capture(g: GameController) -> Dictionary:
	return {
		"seed": g.initial_seed,
		"scenario": g.scenario.duplicate(true),
		"journal": g.journal.duplicate(true),
		"label": "%s gegen %s" % [" & ".join(g.heroes.map(func(h: HeroState) -> String: return h.name)), g.villain.name],
		"saved": Time.get_datetime_string_from_system(false, true),
	}


static func load_slot(slot: int, path := PATH) -> Dictionary:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return {}
	var data: Variant = config.get_value("slot_%d" % slot, "setup", {})
	return data if data is Dictionary else {}


static func save_slot(slot: int, data: Dictionary, path := PATH) -> bool:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("slot_%d" % slot, "setup", data)
	return config.save(path) == OK


static func open(room: TrainingRoom) -> void:
	var w := Overlay.window(room.host(), "TRAININGS-AUFBAUTEN", Vector2(900, 560))
	_render(room, w)


static func _render(room: TrainingRoom, w: Dictionary) -> void:
	var body: VBoxContainer = w.body
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	body.add_child(Kit.note("Speichert den kompletten Tisch (Helden, Hände, Orte, Marker, Schurke und alle Trainingsschritte). Laden baut ihn exakt wieder auf.", 16))
	for slot in range(1, SLOTS + 1):
		var data := load_slot(slot)
		var box := Kit.section(body, "PLATZ %d" % slot)
		var r := Kit.row(box, 10)
		var text := "Leer" if data.is_empty() else "%s\n%s · %d Schritte" % [data.get("label", "?"), str(data.get("saved", "")), (data.get("journal", []) as Array).size()]
		var info := Kit.note(text, 16)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(info)
		var save := Kit.button("SPEICHERN", "paper", 16)
		save.disabled = room.game.is_busy()
		var target := slot
		save.pressed.connect(func():
			save_slot(target, capture(room.game))
			_render(room, w))
		r.add_child(save)
		var load := Kit.button("LADEN", "primary", 16)
		load.disabled = data.is_empty()
		load.pressed.connect(func():
			w.root.queue_free()
			room.load_requested.emit(data))
		r.add_child(load)
