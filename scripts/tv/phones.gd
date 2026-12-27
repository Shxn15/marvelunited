extends RefCounted
## The phones of the living room, up to four. Each one brings a secret name of its own and keeps it,
## so it is the same player again after a pause, a restart of the game or a new connection. Let in is
## who has read the code on the TV, or was let in before and still has the key. A new code
## (forget()) shuts all of them out.

const Line := preload("res://scripts/tv/live_line.gd")
const MOST := 4
const MEMORY := "user://tv_phone.cfg"
## So long a phone may be gone (its screen went dark) before another one plays for it.
const PATIENCE_MS := 15000
## The code still lets in for so long after it has left the TV: the first who is ready closes the
## window, and others have just scanned it.
const GRACE_MS := 60000

## Somebody has come, gone or come back.
signal changed


class Phone extends RefCounted:
	var id := ""
	## 1 to 4, as it is called on the TV.
	var number := 1
	var cookie := ""
	var line: Line
	## When its line broke; 0 while it is open.
	var lost_at := 0
	## Its player has seen the first page and wants to begin.
	var ready := false

	func here() -> bool:
		return line != null and line.open

	## Here, or away only for a moment.
	func with_us() -> bool:
		return here() or (lost_at > 0 and Time.get_ticks_msec() - lost_at < PATIENCE_MS)


var all: Array[Phone] = []
## In the code on the TV. Good while that is on show and a moment longer.
var ticket := ""
## When it ends; 0 while the code is on show.
var _until := 0
var memory := MEMORY
var _key := ""


# ---------------------------------------------------------------- who is let in

func show_code() -> void:
	if not _ticket_holds():
		ticket = _secret()
	_until = 0


func hide_code() -> void:
	if _until == 0:
		_until = Time.get_ticks_msec() + GRACE_MS


func _ticket_holds() -> bool:
	return not ticket.is_empty() and (_until == 0 or Time.get_ticks_msec() < _until)


## The phone that may come in with this word, null if it may not or all places are taken.
func admit(word: String, id: String, port: int) -> Phone:
	if not may_enter(word) or not is_name(id):
		return null
	var phone := of_id(id)
	if phone == null:
		phone = _place()
		if phone == null:
			return null
		phone.id = id
		phone.ready = false
	phone.cookie = "tv_%d=%s" % [port, _secret()]
	if phone.lost_at == 0 and not phone.here():
		phone.lost_at = Time.get_ticks_msec()
	if _key.is_empty():
		_key = _secret()
	changed.emit()
	return phone


func may_enter(word: String) -> bool:
	return not word.is_empty() and ((_ticket_holds() and word == ticket) or word == key())


static func is_name(id: String) -> bool:
	return id.length() == 32 and id.is_valid_hex_number()


## A free place, or that of the phone that has been gone for the longest time.
func _place() -> Phone:
	if all.size() < MOST:
		var fresh := Phone.new()
		var taken := all.map(func(p: Phone) -> int: return p.number)
		while fresh.number in taken:
			fresh.number += 1
		all.append(fresh)
		all.sort_custom(func(a: Phone, b: Phone) -> bool: return a.number < b.number)
		return fresh
	var oldest: Phone = null
	for phone in all:
		if not phone.with_us() and (oldest == null or phone.lost_at < oldest.lost_at):
			oldest = phone
	return oldest


## Its line is open. An older one of the same phone (another tab) ends.
func attach(phone: Phone, line: Line) -> void:
	if phone.here():
		phone.line.close(Line.ELSEWHERE)
	phone.line = line
	phone.lost_at = 0
	changed.emit()


## Once a frame: what the phones have said, as [phone, text].
func poll() -> Array:
	var said := []
	for phone in all:
		if phone.line == null:
			continue
		for text in phone.line.poll():
			said.append([phone, text])
		if not phone.line.open:
			phone.line = null
			phone.lost_at = Time.get_ticks_msec()
			changed.emit()
	return said


# ---------------------------------------------------------------- who is there

func of_id(id: String) -> Phone:
	for phone in all:
		if phone.id == id:
			return phone
	return null


func of_number(number: int) -> Phone:
	for phone in all:
		if phone.number == number:
			return phone
	return null


## The phone that shows one of these cookies.
func of_cookies(cookies: PackedStringArray) -> Phone:
	for phone in all:
		if not phone.cookie.is_empty() and phone.cookie in cookies:
			return phone
	return null


func here() -> Array[Phone]:
	return all.filter(func(p: Phone) -> bool: return p.here())


## Those who count as players: here, or away only for a moment.
func with_us() -> Array[Phone]:
	return all.filter(func(p: Phone) -> bool: return p.with_us())


## Who chooses what only one can choose, such as the opponent.
func leader() -> Phone:
	var present := here()
	return present[0] if not present.is_empty() else null


## All lines end. The phones may come back with their key.
func leave(code := Line.OUT) -> void:
	ticket = ""
	for phone in all:
		if phone.line != null:
			phone.line.close(code)
	all.clear()


# ---------------------------------------------------------------- what is remembered

## The key that lets a phone in again, "" as long as none was let in.
func key() -> String:
	if _key.is_empty():
		_key = str(recall("key", ""))
	return _key


## All phones need the code on the TV again.
func forget() -> void:
	leave()
	_key = ""
	if _keeps() and FileAccess.file_exists(memory):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(memory))


func recall(what: String, otherwise: Variant) -> Variant:
	var file := ConfigFile.new()
	return file.get_value("phone", what, otherwise) if _keeps() and file.load(memory) == OK else otherwise


## `on`: whether the game listens for the phones by itself when it starts.
func keep(address: String, on: bool) -> void:
	if not _keeps():
		return
	var file := ConfigFile.new()
	file.set_value("phone", "key", key())
	file.set_value("phone", "address", address)
	file.set_value("phone", "on", on)
	if file.save(memory) != OK:
		push_warning("Das gekoppelte Handy konnte nicht gemerkt werden.")


## Scripts (tests) never touch the file of a player.
func _keeps() -> bool:
	return WipSettings.persist or memory != MEMORY


static func _secret() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()
