class_name Mailbox
extends RefCounted
## A place on the internet where two computers that know the same name leave each other notes. It is
## ntfy.sh, which is free, needs no account and may be used by programs like this one
## (https://docs.ntfy.sh/faq/). Everybody can look there: names have to be hard to guess, and notes
## are Sealed. Only a few go through it until two sides have met (Rendezvous).

signal arrived(note: String)

## %s: the name of the place. Scripted runs (tests, screenshot tool) never go there by themselves.
static var ear := "" if OS.get_cmdline_args().has("--script") else "wss://ntfy.sh/%s/ws"
static var slot := "" if OS.get_cmdline_args().has("--script") else "https://ntfy.sh/%s"

## They keep nothing there and send nothing on to telephones.
const QUIETLY := ["Cache: no", "Firebase: no"]
## Seconds between two signs of life, and pauses until it is tried again (milliseconds).
const PULSE := 30.0
const PAUSES := [1000, 2000, 5000, 10000, 30000]
## A note that cannot be left after so many tries is lost.
const TRIES := 3
const PATIENCE := 6000

## Notes left by others arrive.
var listening := false

var _name := ""
var _socket: WebSocketPeer
var _retry_at := 0
var _failed := 0
var _notes: Array[String] = []
var _letter: HTTPClient
var _tries := 0
var _give_up := 0
var _under_way := false


static func exists() -> bool:
	return not ear.is_empty()


func open(name: String) -> void:
	close()
	_name = name


func close() -> void:
	if _socket != null:
		_socket.close()
	_socket = null
	_letter = null
	_name = ""
	_notes.clear()
	listening = false
	_failed = 0
	_retry_at = 0


## For all who listen at the same place, oneself included.
func leave(note: String) -> void:
	_notes.append(note)


func poll() -> void:
	if _name.is_empty() or not exists():
		return
	_listen()
	_deliver()


func _listen() -> void:
	var now := Time.get_ticks_msec()
	if _socket == null:
		if now < _retry_at:
			return
		_socket = WebSocketPeer.new()
		_socket.heartbeat_interval = PULSE
		_socket.connect_to_url(ear % _name)
	_socket.poll()
	while _socket != null and _socket.get_available_packet_count() > 0:
		_hear(_socket.get_packet().get_string_from_utf8())
	if _socket != null and _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_socket = null
		listening = false
		_retry_at = now + int(PAUSES[mini(_failed, PAUSES.size() - 1)])
		_failed += 1


func _hear(text: String) -> void:
	var event: Variant = JSON.parse_string(text)
	if not event is Dictionary:
		return
	if event.get("event") == "open":
		listening = true
		_failed = 0
	elif event.get("event") == "message":
		arrived.emit(str(event.get("message", "")))


## One after the other, over one connection.
func _deliver() -> void:
	if _notes.is_empty():
		return
	var now := Time.get_ticks_msec()
	if _letter == null:
		var where := slot.split("://")
		_letter = HTTPClient.new()
		_letter.connect_to_host(where[1].get_slice("/", 0).get_slice(":", 0), int(where[1].get_slice("/", 0).get_slice(":", 1)) if ":" in where[1] else -1,
			TLSOptions.client() if where[0] == "https" else null)
		_give_up = now + PATIENCE
		_under_way = false
	_letter.poll()
	match _letter.get_status():
		HTTPClient.STATUS_CONNECTED:
			if _under_way:
				_delivered(_letter.get_response_code() == HTTPClient.RESPONSE_OK)
			else:
				_under_way = true
				_give_up = now + PATIENCE
				_letter.request(HTTPClient.METHOD_POST, "/" + (slot % _name).get_slice("://", 1).split("/", true, 1)[1], QUIETLY, _notes[0])
		HTTPClient.STATUS_BODY:
			_letter.read_response_body_chunk()
		HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING:
			if now > _give_up:
				_delivered(false)
		_:
			_delivered(false)


func _delivered(good: bool) -> void:
	_under_way = false
	_tries = 0 if good else _tries + 1
	if good or _tries >= TRIES:
		_notes.pop_front()
		_tries = 0
	if not good:
		_letter = null
