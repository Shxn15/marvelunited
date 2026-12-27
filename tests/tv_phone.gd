extends RefCounted
## A phone of the TV mode for tests, without any network: what the game tells it, and what it says.

const View := preload("res://scripts/tv/controller_view.gd")
const Line := preload("res://scripts/tv/live_line.gd")


## A line that ends right here.
class Wire extends Line:
	var told: Array[Dictionary] = []
	var why := 0

	func _init() -> void:
		super(null)

	func say(text: String) -> void:
		assert(not text.contains("res://") and not text.contains("Callable") and not text.contains("RefCounted"))
		told.append(JSON.parse_string(text))

	func poll() -> PackedStringArray:
		return PackedStringArray()

	func close(code := NORMAL) -> void:
		why = code
		open = false


var view: View
var phone: View.Phones.Phone
var wire := Wire.new()


## Scans the code and is ready to play. `id`: the same phone again.
func _init(p_view: View, id := "") -> void:
	view = p_view
	view.phones.show_code()
	phone = view.phones.admit(view.phones.ticket, id if not id.is_empty() else Crypto.new().generate_random_bytes(16).hex_encode(), 1)
	assert(phone != null)
	view.phones.attach(phone, wire)
	say({"t": "ready"})


## What is on its page now.
func state() -> Dictionary:
	view.check_dialog()
	view.tell()
	return last("state")


## The newest message of this kind, {} if there was none.
func last(kind: String) -> Dictionary:
	for i in range(wire.told.size() - 1, -1, -1):
		if wire.told[i].t == kind:
			return wire.told[i]
	return {}


func say(what: Dictionary) -> void:
	view.hear(phone, JSON.stringify(what))


## Does what this name stands for. False if the game says no.
func tap(k: String) -> bool:
	var before := wire.told.size()
	say({"t": "do", "k": k})
	return not wire.told.slice(before).any(func(m: Dictionary) -> bool: return m.t == "no")


## Out of reach, for so many milliseconds already.
func leave(since := 0) -> void:
	wire.open = false
	phone.line = null
	phone.lost_at = Time.get_ticks_msec() - since
	view.phones.changed.emit()


func come_back() -> void:
	wire = Wire.new()
	view.phones.attach(phone, wire)
