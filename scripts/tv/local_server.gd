extends RefCounted
## One opt-in IPv4 listener for the phones of the living room: their page, its pictures, letting
## them in (phones.gd), and the request that turns a connection into an open line (live_line.gd).
## Requests have no body, never block the game thread and are closed after one response.

const Line := preload("res://scripts/tv/live_line.gd")
const Phones := preload("res://scripts/tv/phones.gd")
const MAX_PEERS := 24
const MAX_HEADER := 8192
## A picture that is still being made may take so long.
const MEDIA_MS := 9000
## The same port every time, so that the icon on a phone's home screen still finds the game.
const PORT := 47810
const PORT_TRIES := 5
const FOLDER := "res://web/tv/"
const TYPES := {"html": "text/html; charset=utf-8", "css": "text/css; charset=utf-8", "js": "text/javascript; charset=utf-8"}
## All files of the page; nothing else in the folder is ever sent.
const FILES := ["index.html", "phone.css", "app.js", "kit.js", "screen.js", "line.js", "touch.js", "figure.js", "table.js", "keys.js",
	"near.js", "hand.js", "stage.js", "awake.js", "match.js", "choose.js", "ask.js", "scheme.js", "sheets.js"]
const FONTS := {"/comic.ttf": "res://assets/fonts/BarlowCondensed-Bold.ttf", "/read.ttf": "res://assets/fonts/OpenSans-Semibold.ttf"}
## Words in the names of adapters that lead to no phone.
const VIRTUAL := ["virtual", "vmware", "vethernet", "hyper-v", "wsl", "docker", "vpn", "tap-", "zerotier", "tailscale", "hamachi", "wireguard", "loopback"]
const JSON_TYPE := "application/json; charset=utf-8"
const POLICY := "default-src 'none'; script-src 'self'; connect-src 'self' ws://%s; img-src 'self' data: blob:; font-src 'self'; media-src data:; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"

## A phone was let in.
signal paired
var listener := TCPServer.new()
var authority := ""
var _phones: Phones
var _media: Callable
var _clients: Array[Request] = []


class Request extends RefCounted:
	var socket: StreamPeerTCP
	var deadline := Time.get_ticks_msec() + 5000
	var header := PackedByteArray()
	var output := PackedByteArray()
	var sent := 0
	var policy := ""
	## The picture it waits for.
	var picture := ""
	## Handed over to an open line.
	var gone := false

	func respond(code: int, data: PackedByteArray = PackedByteArray(), mime: String = "text/plain", extra: String = "") -> void:
		var head := "HTTP/1.1 %d %s\r\n" % [code, "OK" if code < 400 else "Error"]
		head += "Connection: close\r\nContent-Type: %s\r\nContent-Length: %d\r\n" % [mime, data.size()]
		head += "X-Content-Type-Options: nosniff\r\nReferrer-Policy: same-origin\r\n"
		head += "Content-Security-Policy: " + policy + "\r\n"
		if not extra.begins_with("Cache-Control"):
			head += "Cache-Control: no-store\r\n"
		output = (head + extra + "\r\n").to_utf8_buffer()
		output.append_array(data)
		deadline = Time.get_ticks_msec() + 8000

	func flush() -> bool:
		var part := socket.put_partial_data(output.slice(sent, mini(sent + 131072, output.size())))
		sent += int(part[1])
		return part[0] == OK and sent < output.size()


static func private_ipv4(address: String) -> bool:
	if not address.is_valid_ip_address() or address.contains(":"):
		return false
	var octets := address.split(".")
	return address.begins_with("10.") or address.begins_with("192.168.") or (
		octets[0] == "172" and int(octets[1]) >= 16 and int(octets[1]) <= 31)


## The addresses of this computer in private networks, the likeliest one for a phone first: those of a
## router at home, and at the end adapters that only exist inside of the computer.
static func interfaces() -> Array:
	var homes := []
	var others := []
	var inside := []
	for adapter: Dictionary in IP.get_local_interfaces():
		var words := ("%s %s" % [adapter.friendly, adapter.name]).to_lower()
		var virtual := VIRTUAL.any(func(word: String) -> bool: return words.contains(word))
		for address: String in adapter.addresses:
			if private_ipv4(address) and address not in homes + others + inside:
				(inside if virtual else homes if address.begins_with("192.168.") else others).append(address)
	return homes + others + inside


## `media`: func(key) -> [bytes, type], [] for a picture there is not, null while it is made.
func open(address: String, phones: Phones, media: Callable) -> bool:
	stop()
	if address != "127.0.0.1" and not private_ipv4(address):
		return false
	var listens := false
	for i in PORT_TRIES:
		listens = listener.listen(PORT + i, address) == OK
		if listens:
			break
	if not listens and listener.listen(0, address) != OK:
		return false
	authority = "%s:%d" % [address, listener.get_local_port()]
	_phones = phones
	_media = media
	return true


func is_open() -> bool:
	return listener.is_listening()


func address() -> String:
	return authority.get_slice(":", 0)


## What the code on the TV says.
func url() -> String:
	return "http://" + authority + "/#" + _phones.ticket


func stop() -> void:
	for client in _clients:
		client.socket.disconnect_from_host()
	_clients.clear()
	if listener.is_listening():
		listener.stop()
	authority = ""


func poll() -> void:
	if not listener.is_listening():
		return
	for _i in 6:
		if _clients.size() >= MAX_PEERS or not listener.is_connection_available():
			break
		var socket := listener.take_connection()
		if socket == null:
			break
		var ip := socket.get_connected_host().trim_prefix("::ffff:")
		if ip != "127.0.0.1" and not private_ipv4(ip):
			socket.disconnect_from_host()
			continue
		var client := Request.new()
		client.socket = socket
		_clients.append(client)
	var started := Time.get_ticks_usec()
	for client: Request in _clients.duplicate():
		if not _advance(client):
			if not client.gone:
				client.socket.disconnect_from_host()
			_clients.erase(client)
		if Time.get_ticks_usec() - started > 4000:
			break


func _advance(client: Request) -> bool:
	var socket := client.socket
	if socket.poll() != OK or socket.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	var expired := Time.get_ticks_msec() >= client.deadline
	if not client.output.is_empty():
		return not expired and client.flush()
	if not client.picture.is_empty():
		_send_picture(client, expired)
	elif expired:
		return false
	else:
		var available := socket.get_available_bytes()
		if available <= 0:
			return true
		if available + client.header.size() > MAX_HEADER:
			return false
		var part := socket.get_partial_data(available)
		if part[0] != OK:
			return false
		client.header.append_array(part[1])
		var header := client.header.get_string_from_ascii()
		if not header.ends_with("\r\n\r\n"):
			return true
		_route(client, header.trim_suffix("\r\n\r\n"))
	if client.gone:
		return false
	return client.output.is_empty() or client.flush()


func _send_picture(client: Request, expired: bool) -> void:
	var result: Variant = _media.call(client.picture)
	if result == null and not expired:
		return
	if result == null or (result as Array).is_empty():
		client.respond(404)
	else:
		client.respond(200, result[0], result[1], "Cache-Control: private, max-age=3600\r\n")


## The fields of a request, {} if it is none we take.
func _fields(lines: PackedStringArray) -> Dictionary:
	var fields := {}
	for i in range(1, lines.size()):
		var pair := lines[i].split(":", true, 1)
		if pair.size() != 2 or fields.has(pair[0].to_lower()):
			return {}
		fields[pair[0].to_lower()] = pair[1].strip_edges()
	if fields.get("host") != authority or fields.has("transfer-encoding") or fields.get("content-length", "0") != "0":
		return {}
	return fields


func _route(client: Request, header: String) -> void:
	client.policy = POLICY % authority
	var lines := header.split("\r\n")
	var parts := lines[0].split(" ")
	var fields := _fields(lines)
	if parts.size() != 3 or parts[2] != "HTTP/1.1" or fields.is_empty() or parts[0] not in ["GET", "POST"]:
		client.respond(400)
		return
	var path := parts[1]
	var own: bool = fields.get("origin", "") == "http://" + authority
	if parts[0] == "POST":
		if path != "/pair":
			client.respond(404)
		elif not own or fields.get("x-tv") != "1":
			client.respond(403)
		else:
			_pair(client, str(fields.get("x-ticket", "")), str(fields.get("x-phone", "")))
		return
	# The icon on the home screen opens the page with its key (line.js reads it).
	if path == "/" or path.begins_with("/?"):
		path = "/index.html"
	if path.trim_prefix("/") in FILES:
		client.respond(200, FileAccess.get_file_as_bytes(FOLDER + path), TYPES[path.get_extension()])
		return
	if FONTS.has(path):
		client.respond(200, FileAccess.get_file_as_bytes(FONTS[path]), "font/ttf", "Cache-Control: max-age=86400\r\n")
		return
	if path == "/icon.png":
		client.picture = "icon"
		_send_picture(client, false)
		return
	if path.begins_with("/media/stage-"):
		client.picture = path.trim_prefix("/media/")
		client.deadline = Time.get_ticks_msec() + MEDIA_MS
		_send_picture(client, false)
		return
	var phone := _phones.of_cookies(str(fields.get("cookie", "")).split("; "))
	if phone == null:
		client.respond(403)
	elif path == "/line":
		_upgrade(client, phone, fields, own)
	elif path.begins_with("/media/"):
		client.picture = path.trim_prefix("/media/")
		client.deadline = Time.get_ticks_msec() + MEDIA_MS
		_send_picture(client, false)
	else:
		client.respond(404)


## The word is the ticket out of the code, or the key a phone was given before.
func _pair(client: Request, word: String, id: String) -> void:
	if not _phones.may_enter(word):
		client.respond(403)
		return
	var phone := _phones.admit(word, id, listener.get_local_port())
	if phone == null:
		client.respond(409)
		return
	var answer := JSON.stringify({"key": _phones.key(), "n": phone.number}).to_utf8_buffer()
	client.respond(200, answer, JSON_TYPE, "Set-Cookie: " + phone.cookie + "; HttpOnly; SameSite=Strict; Path=/\r\n")
	paired.emit()


## From here on the connection is an open line. Only the page itself may ask for one.
func _upgrade(client: Request, phone: Phones.Phone, fields: Dictionary, own: bool) -> void:
	var key := str(fields.get("sec-websocket-key", ""))
	if not own or str(fields.get("upgrade", "")).to_lower() != "websocket" or fields.get("sec-websocket-version") != "13" or not Line.is_key(key):
		client.respond(403 if not own else 400)
		return
	client.output = ("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: %s\r\n\r\n" % Line.proof(key)).to_ascii_buffer()
	if client.socket != null:
		client.socket.put_data(client.output)
	client.gone = true
	_phones.attach(phone, Line.new(client.socket))
