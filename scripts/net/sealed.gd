class_name Sealed
extends RefCounted
## Notes for a place where everybody can look (Mailbox). Only those who know the password of the
## lobby (InviteCode) can read them, and a seal shows whether somebody has changed one.

const BLOCK := 16
const SEAL := 32

var _key: PackedByteArray
var _stamp: PackedByteArray


func _init(password: PackedByteArray) -> void:
	_key = derive(password, "note")
	_stamp = derive(password, "seal")


## Something else for every purpose, from which nobody finds back to the password.
static func derive(password: PackedByteArray, purpose: String) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, password, purpose.to_utf8_buffer())


func write(note: Dictionary) -> String:
	var plain := var_to_bytes(note)
	var fill := BLOCK - plain.size() % BLOCK
	for i in fill:
		plain.append(fill)
	var start := Crypto.new().generate_random_bytes(BLOCK)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _key, start)
	var body := start + aes.update(plain)
	aes.finish()
	return Marshalls.raw_to_base64(body + _seal(body))


## {} if the note is none of this lobby.
func read(text: String) -> Dictionary:
	if text.length() % 4 != 0 or not RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$").search(text):
		return {}
	var all := Marshalls.base64_to_raw(text)
	var body := all.slice(0, maxi(0, all.size() - SEAL))
	if body.size() < BLOCK * 2 or body.size() % BLOCK != 0 or _seal(body) != all.slice(-SEAL):
		return {}
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _key, body.slice(0, BLOCK))
	var plain := aes.update(body.slice(BLOCK))
	aes.finish()
	var note: Variant = bytes_to_var(plain.slice(0, plain.size() - plain[-1]))
	return note if note is Dictionary else {}


func _seal(body: PackedByteArray) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, _stamp, body)
