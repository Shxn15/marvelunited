extends RefCounted
## One opt-in IPv4 listener. Requests have no body, never block the game thread
## and are closed after one response. A long poll waits for a new view revision.
const MAX_PEERS := 18
const MAX_HEADER := 8192
const WAIT_MS := 2500
const STATIC := {
	"/": ["index.html", "text/html; charset=utf-8"],
	"/tv.css": ["tv.css", "text/css; charset=utf-8"],
	"/tv.js": ["tv.js", "text/javascript; charset=utf-8"],
}
## The same port every time, so that the icon on a phone's home screen still finds the game.
const PORT := 47810
const PORT_TRIES := 5
const JSON_TYPE := "application/json; charset=utf-8"
const POLICY := "default-src 'none'; script-src 'self'; connect-src 'self'; img-src 'self'; font-src 'self'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"

signal paired
var listener := TCPServer.new()
var authority := ""
var ticket := ""
## Where the paired phone and the chosen network are remembered.
var memory := "user://tv_phone.cfg"
## Lets the paired phone in again after a restart, while the TV mode is on; forget() ends that.
var _key := ""
var _cookie := ""
var _clients: Array = []
var _read_state: Callable
var _select: Callable
var _media: Callable


class Request extends RefCounted:
	var socket: StreamPeerTCP
	var deadline := Time.get_ticks_msec() + 5000
	var header := PackedByteArray()
	var output := PackedByteArray()
	var sent := 0
	var waiting_for := -1

	func respond(code: int, data: PackedByteArray = PackedByteArray(), mime: String = "text/plain", extra: String = "") -> void:
		var head := "HTTP/1.1 %d %s\r\n" % [code, "OK" if code < 400 else "Error"]
		head += "Connection: close\r\nContent-Type: %s\r\nContent-Length: %d\r\n" % [mime, data.size()]
		head += "X-Content-Type-Options: nosniff\r\nReferrer-Policy: same-origin\r\n"
		head += "Content-Security-Policy: " + POLICY + "\r\n"
		if not extra.begins_with("Cache-Control"):
			head += "Cache-Control: no-store\r\n"
		output = (head + extra + "\r\n").to_utf8_buffer()
		output.append_array(data)
		deadline = Time.get_ticks_msec() + 8000

	func flush() -> bool:
		var part := socket.put_partial_data(output.slice(sent, mini(sent+65536, output.size())))
		sent += int(part[1])
		return part[0] == OK and sent < output.size()


static func private_ipv4(address: String) -> bool:
	if not address.is_valid_ip_address() or address.contains(":"):
		return false
	var octets := address.split(".")
	return address.begins_with("10.") or address.begins_with("192.168.") or (
		octets[0] == "172" and int(octets[1]) >= 16 and int(octets[1]) <= 31)


static func interfaces() -> Array:
	var result := []
	for address in IP.get_local_addresses():
		if private_ipv4(address) and address not in result:
			if address.begins_with("192.168."):
				result.push_front(address)
			else:
				result.append(address)
	return result


func open(address: String, read_state: Callable, select: Callable, media: Callable) -> bool:
	stop()
	if address != "127.0.0.1" and not private_ipv4(address):
		return false
	var open_port := false
	for i in PORT_TRIES:
		open_port = listener.listen(PORT + i, address) == OK
		if open_port:
			break
	if not open_port and listener.listen(0, address) != OK:
		return false
	authority = "%s:%d" % [address, listener.get_local_port()]
	_read_state = read_state
	_select = select
	_media = media
	ticket = Crypto.new().generate_random_bytes(16).hex_encode()
	_key = str(_remembered("key", ""))
	return true


func knows_phone() -> bool:
	return not str(_remembered("key", "")).is_empty()


## The network of the last pairing: the address on the phone belongs to it.
func last_address() -> String:
	return str(_remembered("address", ""))


## The phones paired so far need a new code.
func forget() -> void:
	_key = ""
	if FileAccess.file_exists(memory):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(memory))


func _remembered(what: String, otherwise: Variant) -> Variant:
	var file := ConfigFile.new()
	return file.get_value("phone", what, otherwise) if file.load(memory) == OK else otherwise


func _remember() -> void:
	if _key.is_empty():
		_key = Crypto.new().generate_random_bytes(16).hex_encode()
	var file := ConfigFile.new()
	file.set_value("phone", "key", _key)
	file.set_value("phone", "address", authority.get_slice(":", 0))
	if file.save(memory) != OK:
		push_warning("Das gekoppelte Handy konnte nicht gemerkt werden.")


func url() -> String:
	return "http://" + authority + "/#" + ticket


func stop() -> void:
	for client in _clients:
		client.socket.disconnect_from_host()
	_clients.clear()
	if listener.is_listening():
		listener.stop()
	authority = ""
	ticket = ""
	_cookie = ""


func poll(revision: int) -> void:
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
	# Expensive media encodes yield to the next frame after a small budget.
	var started := Time.get_ticks_usec()
	for client: Request in _clients.duplicate():
		if not _advance(client, revision):
			client.socket.disconnect_from_host()
			_clients.erase(client)
		if Time.get_ticks_usec()-started > 4000:
			break


func _advance(client: Request, revision: int) -> bool:
	var socket := client.socket
	if socket.poll() != OK or socket.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	var expired := Time.get_ticks_msec() >= client.deadline
	if not client.output.is_empty():
		return not expired and client.flush()
	if client.waiting_for >= 0:
		if revision != client.waiting_for:
			client.respond(200, _read_state.call(), JSON_TYPE)
		elif expired:
			client.respond(204)
		else:
			return true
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
		_route(client, header.trim_suffix("\r\n\r\n"), revision)
	return client.output.is_empty() or client.flush()


func _route(client: Request, header: String, revision: int) -> void:
	var lines := header.split("\r\n")
	var parts := lines[0].split(" ")
	if parts.size() != 3 or parts[2] != "HTTP/1.1":
		client.respond(400)
		return
	var path := parts[1]
	var fields := {}
	for i in range(1, lines.size()):
		var pair := lines[i].split(":", true, 1)
		if pair.size() != 2:
			client.respond(400)
			return
		var key := pair[0].to_lower()
		if fields.has(key):
			client.respond(400)
			return
		fields[key] = pair[1].strip_edges()
	if fields.get("host") != authority or fields.has("transfer-encoding") or fields.get("content-length", "0") != "0":
		client.respond(400)
		return
	# The icon on the home screen opens the page with its key (tv.js reads it).
	if parts[0] == "GET" and path.begins_with("/?"):
		path = "/"
	if parts[0] == "GET" and STATIC.has(path):
		var item: Array = STATIC[path]
		client.respond(200, FileAccess.get_file_as_bytes("res://web/tv/" + item[0]), item[1])
		return
	if parts[0] == "GET" and path == "/icon.png":
		var icon: Array = _media.call("icon")
		client.respond(200 if not icon.is_empty() else 404, icon[0] if not icon.is_empty() else PackedByteArray(), "image/png")
		return
	var write := parts[0] == "POST"
	if write and (fields.get("origin") != "http://" + authority or fields.get("x-tv") != "1"):
		client.respond(403)
		return
	var word := str(fields.get("x-ticket", ""))
	if write and path == "/pair" and not word.is_empty() and word in [ticket, _key]:
		ticket = ""
		# An iPhone keeps the page in the browser and the one on the home screen apart: both
		# are the same phone and share one session.
		if _cookie.is_empty():
			_cookie = "tv_%d=" % listener.get_local_port() + Crypto.new().generate_random_bytes(24).hex_encode()
		_remember()
		client.respond(200, JSON.stringify({"key": _key}).to_utf8_buffer(), JSON_TYPE, "Set-Cookie: " + _cookie + "; HttpOnly; SameSite=Strict; Path=/\r\n")
		paired.emit()
		return
	var cookies := str(fields.get("cookie", "")).split("; ")
	if _cookie.is_empty() or _cookie not in cookies:
		client.respond(403)
		return
	var route := path.split("/")
	if write and path == "/pair":
		client.respond(204)
	elif write and route.size() == 4 and route[1] == "do" and route[2].is_valid_int() and route[3].is_valid_int():
		if _select.call(int(route[2]), int(route[3])):
			client.respond(204)
		else:
			client.respond(409)
	elif parts[0] == "GET" and route.size() == 3 and route[1] == "state" and route[2].is_valid_int():
		if int(route[2]) == revision:
			client.waiting_for = revision
			client.deadline = Time.get_ticks_msec() + WAIT_MS
		else:
			client.respond(200, _read_state.call(), JSON_TYPE)
	elif parts[0] == "GET" and path.begins_with("/media/"):
		var result: Array = _media.call(path.trim_prefix("/media/"))
		if result.is_empty():
			client.respond(404)
		else:
			client.respond(200, result[0], result[1], "Cache-Control: private, max-age=3600\r\n")
	else:
		client.respond(404)
