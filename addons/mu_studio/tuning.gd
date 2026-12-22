@tool
extends EditorDebuggerPlugin
## Only the debugged game sees these overrides. No project or user files are written.
const PROFILE := preload("res://design/studio.tres")
## Property names are plain ASCII; the picker shows them in proper German.
const UMLAUTS := {"Portraet": "Porträt", "Unschaerfe": "Unschärfe", "Staerke": "Stärke", "staerke": "stärke", "Hoehe": "Höhe", "Daempfung": "Dämpfung", "Zurueck": "Zurück", "Rueck": "Rück", "stoss": "stoß", "groesse": "größe", "Groesse": "Größe"}
var fields := {}
var overrides := {}
var picker: OptionButton
var slider: HSlider
var readout: Label


func build(panel: Container) -> void:
	var row := HBoxContainer.new()
	panel.add_child(row)
	var title := Label.new()
	title.text = "Live testen"
	row.add_child(title)
	picker = OptionButton.new()
	row.add_child(picker)
	slider = HSlider.new()
	slider.custom_minimum_size.x = 150
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	readout = Label.new()
	readout.custom_minimum_size.x = 56
	row.add_child(readout)
	var reset := Button.new()
	reset.text = "Live-Werte zurücksetzen"
	row.add_child(reset)
	for property in PROFILE.get_property_list():
		if property.type == TYPE_FLOAT and property.hint == PROPERTY_HINT_RANGE:
			var key := str(property.name)
			fields[key] = str(property.hint_string).split(",")
			picker.add_item(_label(key))
	if fields.is_empty():
		row.hide()
		return
	picker.item_selected.connect(_select)
	slider.value_changed.connect(_change)
	reset.pressed.connect(_reset)
	_select(0)


func _label(key: String) -> String:
	var text := key.capitalize()
	for spelling: String in UMLAUTS:
		text = text.replace(spelling, UMLAUTS[spelling])
	return text


func _select(index: int) -> void:
	var key: String = fields.keys()[index]
	var spec: PackedStringArray = fields[key]
	slider.set_block_signals(true)
	slider.min_value = float(spec[0])
	slider.max_value = float(spec[1])
	slider.step = float(spec[2])
	slider.value = overrides.get(key, PROFILE.get(key))
	slider.set_block_signals(false)
	readout.text = "%.2f" % slider.value


func _change(value: float) -> void:
	overrides[fields.keys()[picker.selected]] = value
	readout.text = "%.2f" % value
	_send()


func _reset() -> void:
	overrides.clear()
	_select(picker.selected)
	_send()


func _send() -> void:
	for session: EditorDebuggerSession in get_sessions():
		if session.is_active():
			session.send_message("mu_studio:preview", [overrides.duplicate()])


func _has_capture(channel: String) -> bool:
	return channel == "mu_studio"


func _capture(message: String, _data: Array, session_id: int) -> bool:
	if message != "mu_studio:ready":
		return false
	get_session(session_id).send_message("mu_studio:preview", [overrides.duplicate()])
	return true
