class_name InviteCode
extends RefCounted
## What a host gives to friends so that they find the lobby: the addresses of the computer in its
## own network, the port and a password made for this one lobby. No server knows the codes, all of
## it is in the text. Written in 32 signs that are hard to mix up, with a check at the end: a typing
## error is noticed before anybody tries to connect. From another home the password alone leads to
## the lobby (Rendezvous); therefore it is long.
##
##   var text := InviteCode.write(["192.168.178.24"], 52431, InviteCode.fresh_secret())
##   var where := InviteCode.read(text)   # {"addresses", "port", "secret"}, {} if it is no code

const SIGNS := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
## Not among the signs, but easily typed for one of them.
const ALIKE := {"O": "0", "I": "1", "L": "1"}
## A later kind of code gets another number, so that this version can tell it from a typing error.
const FORMAT := 2
const MOST_ADDRESSES := 4
## Bytes of the password.
const SECRET := 8
## Where a host listens, if nothing else does. This one needs no room in the code.
const PORT := 24816
## Signs of the check at the end.
const CHECK := 2
const GROUP := 4

enum Net {HOME, OFFICE, ANY}


## "" when none of the addresses is an IPv4 address.
static func write(addresses: Array, port: int, secret: PackedByteArray) -> String:
	var known: Array = addresses.map(_octets).filter(func(part: Array) -> bool: return part.size() == 4).slice(0, MOST_ADDRESSES)
	if known.is_empty():
		return ""
	var bits := Bits.new()
	bits.put(FORMAT, 3)
	bits.put(known.size() - 1, 2)
	for part: Array in known:
		# Most computers are in a home network, where half of the address says nothing.
		var net := Net.HOME if part[0] == 192 and part[1] == 168 else Net.OFFICE if part[0] == 10 else Net.ANY
		bits.put(net, 2)
		for octet: int in part.slice(2 if net == Net.HOME else 1 if net == Net.OFFICE else 0):
			bits.put(octet, 8)
	bits.put(int(port != PORT), 1)
	if port != PORT:
		bits.put(port, 16)
	for byte in secret:
		bits.put(byte, 8)
	var signs := ""
	while bits.left() > 0:
		signs += SIGNS[bits.take(5)]
	signs += _check(signs)
	var groups := PackedStringArray()
	for at in range(0, signs.length(), GROUP):
		groups.append(signs.substr(at, GROUP))
	return "-".join(groups)


## {"addresses": ["192.168.178.24"], "port": 52431, "secret": eight bytes}; {} when it is no code.
static func read(text: String) -> Dictionary:
	var signs := plain(text)
	if signs.length() <= CHECK or _check(signs.left(-CHECK)) != signs.right(CHECK):
		return {}
	var bits := Bits.new()
	for sign in signs.left(-CHECK):
		bits.put(SIGNS.find(sign), 5)
	if bits.take(3) != FORMAT:
		return {}
	var addresses := []
	for i in bits.take(2) + 1:
		var part: Array = {Net.HOME: [192, 168], Net.OFFICE: [10]}.get(bits.take(2), []).duplicate()
		while part.size() < 4:
			part.append(bits.take(8))
		addresses.append(".".join(part.map(str)))
	var port := bits.take(16) if bits.take(1) == 1 else PORT
	var secret := PackedByteArray()
	for i in SECRET:
		secret.append(bits.take(8))
	# What is left over only fills up the last sign.
	if bits.left() < 0 or bits.left() >= 5 or port == 0:
		return {}
	return {"addresses": addresses, "port": port, "secret": secret}


## The signs alone, as they were meant; "" when there is something in it that is none.
static func plain(text: String) -> String:
	var signs := ""
	for sign in text.to_upper():
		sign = ALIKE.get(sign, sign)
		if sign in SIGNS:
			signs += sign
		elif sign not in "- \t\r\n":
			return ""
	return signs


static func fresh_secret() -> PackedByteArray:
	return Crypto.new().generate_random_bytes(SECRET)


## Shows that somebody knows the password without sending it: `question` is new every time.
static func proof(secret: PackedByteArray, question: PackedByteArray) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, secret, question)


## The number that the signs make, modulo a prime: one wrong sign or two neighbours that changed
## places never lead to the same rest.
static func _check(signs: String) -> String:
	var rest := 617
	for sign in signs:
		rest = (rest * 32 + SIGNS.find(sign)) % 1021
	return SIGNS[rest >> 5] + SIGNS[rest & 31]


static func _octets(address: String) -> Array:
	return Array(address.split(".")).map(func(part: String) -> int: return int(part)) if address.is_valid_ip_address() and "." in address and ":" not in address else []


## Numbers one after the other in as many bits as they need.
class Bits extends RefCounted:
	var _bits := PackedByteArray()
	var _at := 0

	func put(value: int, count: int) -> void:
		for i in range(count - 1, -1, -1):
			_bits.append(value >> i & 1)

	## Zeros past the end.
	func take(count: int) -> int:
		var value := 0
		for i in count:
			value = value << 1 | (_bits[_at] if _at < _bits.size() else 0)
			_at += 1
		return value

	## Bits not taken yet; below 0 when more was asked for than there is.
	func left() -> int:
		return _bits.size() - _at
