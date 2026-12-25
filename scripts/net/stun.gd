class_name Stun
extends RefCounted
## How a socket of this computer looks from outside. A router gives it another address there, and
## only somebody outside can tell which: public servers do (STUN, RFC 8489), with one small packet
## there and one back. The router keeps the way open for a while, also for the next socket at the
## same port. That one is then used for the match (NetLink.meet).
##
##   var stun := Stun.new()
##   while not stun.poll(): ...
##   stun.port, stun.ways   # 52311, [["203.0.113.7", 52311], ["2001:db8::17", 52311]]

## Names and ports. The first two are asked at once, the others when these say nothing.
static var servers: Array = [["stun.cloudflare.com", 3478], ["stun.l.google.com", 19302], ["stun.sipgate.net", 3478]]

const COOKIE := 0x2112A442
const HEAD := 20
## Attributes of an answer: the address, plain or hidden from routers that meddle with it.
const MAPPED := 0x0001
const HIDDEN := 0x0020
## Milliseconds: until a question is asked again, and until the others are asked too; how long a
## second answer over IPv4 or IPv6 is waited for after the first one, and the other of the two kinds
## after one of them; and until it is given up.
const AGAIN := 300
const OTHERS := 700
const SECOND := 350
const OTHER_KIND := 1200
const PATIENCE := 2500

## The own port. What others have to send to, so that it arrives there.
var port := 0
var ways: Array = []
## The router uses another port for every partner: nobody can find this computer behind it.
var fickle := false

var _socket := PacketPeerUDP.new()
var _started := Time.get_ticks_msec()
var _done := false
var _kinds: Array = [IP.TYPE_IPV4, IP.TYPE_IPV6] if _has_ipv6() else [IP.TYPE_IPV4]
## Kind -> when the first answer came.
var _answered := {}
## What is asked: {"kind", "at": resolver item or -1, "address", "port", "sign", "next", "seen"}
var _questions: Array[Dictionary] = []
var _asked := 0


func _init() -> void:
	if _socket.bind(0) != OK:
		_done = true
		return
	port = _socket.get_local_port()
	_ask(2)


## Names that are still looked up have to be handed back. (Nothing can be called here any more.)
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for question in _questions:
			if question.at >= 0:
				IP.erase_resolve_item(question.at)


## The next `count` servers, over IPv4 and, if this computer has it, over IPv6. Names are looked up
## one after the other.
func _ask(count: int) -> void:
	for kind: IP.Type in _kinds:
		for server: Array in servers.slice(_asked, _asked + count):
			var name: String = server[0]
			var question := {"kind": kind, "at": -1, "address": "", "port": server[1], "sign": Crypto.new().generate_random_bytes(12), "next": 0, "seen": []}
			if not name.is_valid_ip_address():
				question.at = IP.resolve_hostname_queue_item(name, kind)
			elif (":" in name) == (kind == IP.TYPE_IPV6):
				question.address = name
			_questions.append(question)
	_asked += count


## Addresses from 2000:: to 3fff:: lead out of the own network.
static func _has_ipv6() -> bool:
	return Array(IP.get_local_addresses()).any(func(address: String) -> bool: return ":" in address and address.find(":") == 4 and address[0] in ["2", "3"])


## True as soon as `ways` is all there is to know. Then the port is free again.
func poll() -> bool:
	if _done:
		return true
	var now := Time.get_ticks_msec()
	if _asked < servers.size() and _answered.is_empty() and now - _started > OTHERS:
		_ask(servers.size())
	for question in _questions:
		var lookup := IP.get_resolve_item_status(question.at) if question.at >= 0 else IP.RESOLVER_STATUS_WAITING
		if lookup in [IP.RESOLVER_STATUS_DONE, IP.RESOLVER_STATUS_ERROR]:
			question.address = IP.get_resolve_item_address(question.at) if lookup == IP.RESOLVER_STATUS_DONE else ""
			IP.erase_resolve_item(question.at)
			question.at = -1
		if not question.address.is_empty() and question.seen.is_empty() and now >= question.next:
			question.next = now + AGAIN
			_socket.set_dest_address(question.address, question.port)
			_socket.put_packet(_request(question.sign))
	while _socket.get_available_packet_count() > 0:
		_hear(_socket.get_packet(), now)
	var open := _questions.filter(func(question: Dictionary) -> bool: return question.seen.is_empty())
	if open.is_empty() or now - _started > PATIENCE or _knows_enough(now):
		_finish()
	return _done


func _knows_enough(now: int) -> bool:
	return not _answered.is_empty() and (now - _answered.values().min() > OTHER_KIND
		or (_answered.size() == _kinds.size() and now - _answered.values().max() > SECOND))


func _hear(packet: PackedByteArray, now: int) -> void:
	for question in _questions:
		if not question.seen.is_empty():
			continue
		var way := read(packet, question.sign)
		if way.is_empty():
			continue
		question.seen = way
		_answered[question.kind] = _answered.get(question.kind, now)
		if way not in ways:
			fickle = fickle or ways.any(func(known: Array) -> bool: return known[0] == way[0])
			ways.append(way)
		return


func _finish() -> void:
	_done = true
	_socket.close()
	for question in _questions:
		if question.at >= 0:
			IP.erase_resolve_item(question.at)
			question.at = -1


static func _request(sign: PackedByteArray) -> PackedByteArray:
	return _number(0x0001, 2) + _number(0, 2) + _number(COOKIE, 4) + sign


## The address in an answer to the question with this `sign`, [] if it is none.
static func read(packet: PackedByteArray, sign: PackedByteArray) -> Array:
	if packet.size() < HEAD or _value(packet, 0, 2) != 0x0101 or _value(packet, 4, 4) != COOKIE or packet.slice(8, HEAD) != sign:
		return []
	var found := []
	var at := HEAD
	while at + 4 <= packet.size():
		var kind := _value(packet, at, 2)
		var length := _value(packet, at + 2, 2)
		if kind in [MAPPED, HIDDEN] and length in [8, 20] and at + 4 + length <= packet.size():
			var mask := (_number(COOKIE, 4) + sign) if kind == HIDDEN else PackedByteArray()
			var way := [_address(packet.slice(at + 8, at + 4 + length), mask), _value(packet, at + 6, 2) ^ (COOKIE >> 16 if kind == HIDDEN else 0)]
			if kind == HIDDEN:
				return way
			found = way
		at += 4 + ceili(length / 4.0) * 4
	return found


static func _address(bytes: PackedByteArray, mask: PackedByteArray) -> String:
	for i in mask.size():
		if i < bytes.size():
			bytes[i] ^= mask[i]
	if bytes.size() == 4:
		return ".".join(Array(bytes).map(str))
	return ":".join(range(0, 16, 2).map(func(i: int) -> String: return "%x" % _value(bytes, i, 2)))


## Numbers in the order of the network, the highest byte first.
static func _number(value: int, bytes: int) -> PackedByteArray:
	var out := PackedByteArray()
	for i in range(bytes - 1, -1, -1):
		out.append(value >> (i * 8) & 255)
	return out


static func _value(packet: PackedByteArray, at: int, bytes: int) -> int:
	var value := 0
	for i in bytes:
		value = value << 8 | packet[at + i]
	return value
