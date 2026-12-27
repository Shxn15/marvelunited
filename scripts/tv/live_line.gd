extends RefCounted
## The open line to one phone: the game's side of a WebSocket (RFC 6455). local_server.gd has read
## and checked the request already, which Godot's own WebSocketPeer cannot take over. Only short
## texts come in, whole states go out. Nothing here waits: poll() is called once a frame.

const GUID := "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
## Bytes of one message of a phone; it only ever sends a few words.
const LARGEST := 2048
## Bytes that may wait to go out. A phone that takes nothing for so long is not there any more.
const BACKLOG := 4 * 1024 * 1024
## Without a sign of the phone it is asked after a while, and later given up.
const ASK_MS := 4000
const GIVE_UP_MS := 12000
## Why a line ends: usual end, against the rules, too large, taken over by another window of the
## same phone, the PC does not want the phone any more.
const NORMAL := 1000
const BROKEN := 1002
const TOO_LARGE := 1009
const ELSEWHERE := 4001
const OUT := 4003

enum Kind {MORE = 0, TEXT = 1, BINARY = 2, CLOSE = 8, PING = 9, PONG = 10}

var open := true
var _socket: StreamPeerTCP
var _in := PackedByteArray()
var _out := PackedByteArray()
## A message that comes in several pieces.
var _pieces := PackedByteArray()
var _in_pieces := false
var _heard := Time.get_ticks_msec()
var _asked := 0
## The end is said; the line only empties itself.
var _ending := false


func _init(socket: StreamPeerTCP) -> void:
	_socket = socket
	if socket != null:
		socket.set_no_delay(true)


## What the answer to the request has to prove.
static func proof(key: String) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA1)
	hash.update((key + GUID).to_ascii_buffer())
	return Marshalls.raw_to_base64(hash.finish())


## A key of a browser: 16 bytes.
static func is_key(key: String) -> bool:
	return key.length() == 24 and Marshalls.base64_to_raw(key).size() == 16


## Queues a text for the phone.
func say(text: String) -> void:
	_send(Kind.TEXT, text.to_utf8_buffer())


## Tells the phone why, and ends the line.
func close(code := NORMAL) -> void:
	if open and not _ending:
		_send(Kind.CLOSE, PackedByteArray([code >> 8, code & 0xff]))
		_ending = true
		_flush()
	_drop()


## The texts that have come since the last frame.
func poll() -> PackedStringArray:
	var texts := PackedStringArray()
	if not open:
		return texts
	if _socket.poll() != OK or _socket.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_drop()
		return texts
	var waiting := _socket.get_available_bytes()
	if waiting > 0:
		var part := _socket.get_partial_data(mini(waiting, LARGEST * 8))
		if part[0] != OK:
			_drop()
			return texts
		_in.append_array(part[1])
		_heard = Time.get_ticks_msec()
		_asked = 0
	while open and _read(texts):
		pass
	var silent := Time.get_ticks_msec() - _heard
	if silent > GIVE_UP_MS:
		_drop()
	elif silent > ASK_MS and _asked == 0:
		_asked = 1
		_send(Kind.PING, PackedByteArray())
	_flush()
	return texts


## One frame off the front of what came in. False while there is no whole one.
func _read(texts: PackedStringArray) -> bool:
	if _in.size() < 2:
		return false
	var last := _in[0] & 0x80 != 0
	var kind := _in[0] & 0x0f
	var size := _in[1] & 0x7f
	# No extension was agreed on, and a browser always hides what it sends.
	if _in[0] & 0x70 != 0 or _in[1] & 0x80 == 0:
		close(BROKEN)
		return false
	var at := 2
	if size == 126:
		if _in.size() < 4:
			return false
		size = _in[2] << 8 | _in[3]
		at = 4
	elif size == 127:
		size = LARGEST + 1
	if size > LARGEST:
		close(TOO_LARGE)
		return false
	if _in.size() < at + 4 + size:
		return false
	var mask := _in.slice(at, at + 4)
	var data := _in.slice(at + 4, at + 4 + size)
	_in = _in.slice(at + 4 + size)
	for i in size:
		data[i] ^= mask[i & 3]
	return _take(kind, last, data, texts)


func _take(kind: int, last: bool, data: PackedByteArray, texts: PackedStringArray) -> bool:
	match kind:
		Kind.PING when last and data.size() < 126:
			_send(Kind.PONG, data)
		Kind.PONG when last:
			pass
		Kind.CLOSE:
			close(NORMAL)
			return false
		Kind.TEXT when not _in_pieces:
			_pieces = data
			_in_pieces = not last
		Kind.MORE when _in_pieces and _pieces.size() + data.size() <= LARGEST:
			_pieces.append_array(data)
			_in_pieces = not last
		_:
			close(BROKEN)
			return false
	if kind in [Kind.TEXT, Kind.MORE] and last:
		texts.append(_pieces.get_string_from_utf8())
		_pieces = PackedByteArray()
	return true


func _send(kind: int, data: PackedByteArray) -> void:
	if not open or _ending:
		return
	var head := PackedByteArray([0x80 | kind])
	var size := data.size()
	if size < 126:
		head.append(size)
	elif size < 65536:
		head.append_array([126, size >> 8, size & 0xff])
	else:
		head.append(127)
		for i in range(7, -1, -1):
			head.append(size >> (8 * i) & 0xff)
	_out.append_array(head)
	_out.append_array(data)
	if _out.size() > BACKLOG:
		_drop()


func _flush() -> void:
	if not open or _out.is_empty():
		return
	var part := _socket.put_partial_data(_out)
	if part[0] != OK:
		_drop()
	elif int(part[1]) > 0:
		_out = _out.slice(int(part[1]))


func _drop() -> void:
	if open:
		open = false
		_socket.disconnect_from_host()
