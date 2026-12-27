extends SceneTree
## The way of a phone into the game: the little server, letting phones in, and the open line (WebSocket),
## over real connections on this machine.

const Server := preload("res://scripts/tv/local_server.gd")
const Line := preload("res://scripts/tv/live_line.gd")
const Phones := preload("res://scripts/tv/phones.gd")
const Seats := preload("res://scripts/tv/seats.gd")
const Media := preload("res://scripts/tv/media.gd")
const Qr := preload("res://scripts/tv/pairing_qr.gd")
const MEMORY := "user://test_tv_phone.cfg"

var server := Server.new()
var phones := Phones.new()
var media := Media.new()


func _init() -> void:
	run.call_deferred()


func run() -> void:
	WipSettings.use_defaults()
	phones.memory = MEMORY
	_check_addresses()
	assert(not server.open("203.0.113.1", phones, media.serve) and not server.is_open())
	assert(server.open("127.0.0.1", phones, media.serve))
	_check_pages()
	_check_pairing()
	_check_pictures()
	_check_upgrade()
	_check_frames()
	_check_answers()
	_check_same_phone()
	_check_silence()
	_check_new_code()
	_check_memory()
	_check_seats()
	server.stop()
	assert(not server.is_open() and server.authority.is_empty())
	media.leave()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MEMORY))
	print("TV_LINE_OK")
	quit()


func _check_addresses() -> void:
	for good: String in ["192.168.1.3", "172.31.0.4", "10.0.0.2"]:
		assert(Server.private_ipv4(good))
	for bad: String in ["0.0.0.0", "127.0.0.1", "172.32.0.1", "::", "example.org", "203.0.113.1"]:
		assert(not Server.private_ipv4(bad))
	var image := Qr.render("http://192.168.123.123:65535/#abcdef1234567890abcdef1234567890", 1)
	assert(image.get_size() == Vector2i(41, 41))
	assert(image.get_pixel(3, 3) == Color.WHITE and image.get_pixel(4, 4) == Color.BLACK)
	assert(image.get_pixel(5, 5) == Color.WHITE and image.get_pixel(6, 6) == Color.BLACK)


# ---------------------------------------------------------------- requests

func _connect() -> StreamPeerTCP:
	var socket := StreamPeerTCP.new()
	assert(socket.connect_to_host("127.0.0.1", server.listener.get_local_port()) == OK)
	for i in 200:
		socket.poll()
		if socket.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			break
		OS.delay_msec(1)
	assert(socket.get_status() == StreamPeerTCP.STATUS_CONNECTED)
	return socket


## What comes back within a moment; `until` ends the wait early.
func _read(socket: StreamPeerTCP, until := Callable(), patience := 400) -> PackedByteArray:
	var got := PackedByteArray()
	for i in patience:
		server.poll()
		socket.poll()
		if socket.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		var there := socket.get_available_bytes()
		if there > 0:
			got.append_array(socket.get_partial_data(there)[1])
			if until.is_valid() and until.call(got):
				break
		OS.delay_msec(1)
	return got


## One request with these lines, and the whole answer.
func _ask(first: String, lines: Array = [], host := "") -> String:
	var socket := _connect()
	var request := first + " HTTP/1.1\r\nHost: " + (server.authority if host.is_empty() else host) + "\r\n"
	for line: String in lines:
		request += line + "\r\n"
	socket.put_data((request + "\r\n").to_ascii_buffer())
	var answer := _read(socket)
	socket.disconnect_from_host()
	return answer.get_string_from_ascii()


static func _code(answer: String) -> int:
	return int(answer.get_slice(" ", 1)) if answer.begins_with("HTTP/1.1 ") else 0


func _pair_lines(word: String, id: String) -> Array:
	return ["Origin: http://" + server.authority, "X-TV: 1", "X-Ticket: " + word, "X-Phone: " + id]


static func _id(number: int) -> String:
	return ("%x" % number).repeat(32)


func _check_pages() -> void:
	var page := _ask("GET /")
	assert(_code(page) == 200 and page.contains("text/html") and page.contains("default-src 'none'") and page.contains("no-store"))
	assert(_code(_ask("GET /?k=abc&p=def")) == 200, "The icon on the home screen opens the page with its key")
	for file: String in Server.FILES:
		assert(FileAccess.file_exists(Server.FOLDER + file))
		assert(_code(_ask("GET /" + file)) == 200)
	var there := Array(DirAccess.get_files_at(Server.FOLDER)).filter(func(f: String) -> bool: return not f.ends_with(".import"))
	assert(there.size() == Server.FILES.size(), "Every file of the page is one the server knows")
	assert(_code(_ask("GET /comic.ttf")) == 200)
	for path: String in ["/../project.godot", "/project.godot", "/media/f-iron_man", "/line", "/state"]:
		assert(_code(_ask("GET " + path)) == 403, "Nothing else without having been let in")
	assert(_code(_ask("GET /", [], "example.org")) == 400)
	assert(_code(_ask("PUT /")) == 400)
	assert(_code(_ask("GET /", ["Content-Length: 5"])) == 400 and _code(_ask("GET /", ["Transfer-Encoding: chunked"])) == 400)
	assert(_ask("GET /" + "a".repeat(9000)).is_empty(), "Too long a request gets no answer")


# ---------------------------------------------------------------- being let in

func _check_pairing() -> void:
	assert(_code(_ask("POST /pair", _pair_lines("", _id(1)))) == 403, "No code is on show")
	phones.show_code()
	var word := phones.ticket
	assert(word.length() == 32 and server.url().ends_with("/#" + word))
	var good := _pair_lines(word, _id(1))
	assert(_code(_ask("POST /pair", _pair_lines(word + "0", _id(1)))) == 403)
	assert(_code(_ask("POST /pair", [good[0].replace("127.0.0.1", "example.org")] + good.slice(1))) == 403)
	assert(_code(_ask("POST /pair", good.filter(func(l: String) -> bool: return not l.begins_with("X-TV")))) == 403)
	assert(_code(_ask("POST /pair", _pair_lines(word, "nonsense"))) == 409)
	assert(phones.all.is_empty())
	for i in Phones.MOST:
		var answer := _ask("POST /pair", _pair_lines(word, _id(i + 1)))
		assert(_code(answer) == 200 and answer.contains("HttpOnly; SameSite=Strict"))
		assert(int(JSON.parse_string(answer.get_slice("\r\n\r\n", 1)).n) == i + 1)
	assert(_code(_ask("POST /pair", _pair_lines(word, _id(9)))) == 409, "Four are enough")
	# With the key the same phone comes back to its place, without a code on the TV.
	var cookie := phones.of_number(2).cookie
	assert(_code(_ask("POST /pair", _pair_lines(phones.key(), _id(2)))) == 200)
	assert(phones.all.size() == 4 and phones.of_number(2).cookie != cookie)
	# Others have just scanned the code when the window closes. A little later it is worth nothing.
	phones.hide_code()
	assert(phones.may_enter(word))
	phones._until = Time.get_ticks_msec() - 1
	assert(not phones.may_enter(word) and phones.may_enter(phones.key()) and not phones.may_enter(""))
	# Whoever has been gone for the longest time makes room.
	phones.of_number(3).lost_at = Time.get_ticks_msec() - Phones.PATIENCE_MS - 1
	assert(_code(_ask("POST /pair", _pair_lines(phones.key(), _id(9)))) == 200 and phones.of_number(3).id == _id(9))


func _check_pictures() -> void:
	var cookie := "Cookie: " + phones.of_number(1).cookie
	assert(_code(_ask("GET /media/f-iron_man", [cookie])) == 404, "Only pictures the game has named")
	assert(media.figure("iron_man") == "iron_man")
	var answer := _ask("GET /media/f-iron_man", [cookie])
	assert(_code(answer) == 200 and answer.contains("image/jpeg"))
	assert(_code(_ask("GET /media/m-iron_man", [cookie])) == 200)
	assert(_code(_ask("GET /media/../../project.godot", [cookie])) == 404)
	assert(_code(_ask("GET /media/stage-blue")) == 200, "The empty stage is behind the first page too")
	assert(_code(_ask("GET /elsewhere", [cookie])) == 404)
	# A build for Windows has no original files, only textures: that way leads to the same pictures.
	var db := ContentDB.new()
	db.load_all()
	var deck: Array = db.heroes.iron_man.deck
	for key: String in ["f-iron_man", "m-iron_man", media.head("iron_man"), media.head("ultron"), media.art(str(deck[0].art)), "stage-red", "foot-blue", "bam", "move_sticker", "icon"]:
		var source: Array = media._sources[key]
		var order := Media.Order.new()
		order.part = source[1]
		order.most = source[2]
		order.pack = source[3]
		assert(Media._read_texture(order, source[0]), key)
		Media._make(order)
		assert(order.result.size() == 2 and order.result[0].size() > 500, key)


# ---------------------------------------------------------------- the open line

func _line_request(cookie: String, more: Array = []) -> Array:
	return ["Origin: http://" + server.authority, "Cookie: " + cookie, "Upgrade: websocket", "Connection: Upgrade",
		"Sec-WebSocket-Version: 13", "Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ=="] + more


func _check_upgrade() -> void:
	# The example of RFC 6455.
	assert(Line.proof("dGhlIHNhbXBsZSBub25jZQ==") == "s3pPLMBiTxaQ9kYGzzhZRbK+xOo=")
	assert(Line.is_key("dGhlIHNhbXBsZSBub25jZQ==") and not Line.is_key("abc") and not Line.is_key(""))
	var good := _line_request(phones.of_number(1).cookie)
	assert(_code(_ask("GET /line", good.filter(func(l: String) -> bool: return not l.begins_with("Cookie")))) == 403)
	assert(_code(_ask("GET /line", [good[0].replace("127.0.0.1", "example.org")] + good.slice(1))) == 403)
	assert(_code(_ask("GET /line", good.filter(func(l: String) -> bool: return not l.begins_with("Upgrade")))) == 400)
	assert(_code(_ask("GET /line", good.map(func(l: String) -> String: return l.replace("Version: 13", "Version: 8")))) == 400)
	assert(not phones.of_number(1).here())


## A phone with an open line.
func _open(number: int) -> StreamPeerTCP:
	var socket := _connect()
	socket.put_data(("GET /line HTTP/1.1\r\nHost: %s\r\n%s\r\n\r\n" % [server.authority, "\r\n".join(_line_request(phones.of_number(number).cookie))]).to_ascii_buffer())
	var answer := _read(socket, func(got: PackedByteArray) -> bool: return got.get_string_from_ascii().ends_with("\r\n\r\n")).get_string_from_ascii()
	assert(_code(answer) == 101 and answer.contains("s3pPLMBiTxaQ9kYGzzhZRbK+xOo="))
	assert(phones.of_number(number).here())
	return socket


## A frame as a browser sends it, with a mask over it.
static func _frame(kind: int, data: PackedByteArray, last := true, masked := true) -> PackedByteArray:
	var frame := PackedByteArray([(0x80 if last else 0) | kind])
	var hidden := 0x80 if masked else 0
	if data.size() < 126:
		frame.append(hidden | data.size())
	elif data.size() < 65536:
		frame.append_array([hidden | 126, data.size() >> 8, data.size() & 0xff])
	else:
		frame.append_array([hidden | 127, 0, 0, 0, 0, 0, data.size() >> 16, data.size() >> 8 & 0xff, data.size() & 0xff])
	if not masked:
		return frame + data
	var mask := PackedByteArray([7, 200, 31, 90])
	frame.append_array(mask)
	for i in data.size():
		frame.append(data[i] ^ mask[i % 4])
	return frame


## What the phones have said after a moment.
func _said(patience := 60) -> Array:
	var said := []
	for i in patience:
		server.poll()
		said.append_array(phones.poll())
		if not said.is_empty():
			break
		OS.delay_msec(1)
	return said


func _check_frames() -> void:
	var one := phones.of_number(1)
	var socket := _open(1)
	socket.put_data(_frame(1, "Grüße".to_utf8_buffer()))
	var said := _said()
	assert(said.size() == 1 and said[0][0] == one and said[0][1] == "Grüße")
	# Two at once, then one that comes in halves.
	socket.put_data(_frame(1, "a".to_ascii_buffer()) + _frame(1, "b".repeat(300).to_ascii_buffer()))
	said = _said()
	assert(said.size() == 2 and str(said[1][1]).length() == 300)
	var whole := _frame(1, "halves".to_ascii_buffer())
	socket.put_data(whole.slice(0, 5))
	assert(_said(20).is_empty())
	socket.put_data(whole.slice(5))
	assert(_said()[0][1] == "halves")
	# A message in pieces, with a ping in between.
	socket.put_data(_frame(1, "ab".to_ascii_buffer(), false) + _frame(9, "?".to_ascii_buffer()) + _frame(0, "cd".to_ascii_buffer()))
	assert(_said()[0][1] == "abcd")
	var pong := _read(socket, func(got: PackedByteArray) -> bool: return got.size() >= 3)
	assert(pong == PackedByteArray([0x8a, 1, "?".unicode_at(0)]))
	# An end is answered with an end.
	socket.put_data(_frame(8, PackedByteArray([3, 232])))
	_said(30)
	assert(not one.here() and one.lost_at > 0 and one.with_us())
	assert(_read(socket, Callable(), 60) == PackedByteArray([0x88, 2, 3, 232]))
	# Whatever is against the rules ends the line, and says why.
	for wrong: Array in [[_frame(1, "x".to_ascii_buffer(), true, false), Line.BROKEN], [_frame(2, "x".to_ascii_buffer()), Line.BROKEN], [_frame(0, "x".to_ascii_buffer()), Line.BROKEN],
			[PackedByteArray([0xc1, 0x81, 0, 0, 0, 0, 1]), Line.BROKEN], [_frame(1, "x".repeat(3000).to_ascii_buffer()), Line.TOO_LARGE]]:
		var bad := _open(1)
		bad.put_data(wrong[0])
		assert(_said(30).is_empty() and not one.here())
		var end := _read(bad, Callable(), 60)
		assert(end.size() == 4 and end[0] == 0x88 and (end[2] << 8 | end[3]) == wrong[1])
	var flood := _open(1)
	flood.put_data(_frame(1, "x".repeat(70000).to_ascii_buffer()))
	assert(_said(30).is_empty() and not one.here())


func _check_answers() -> void:
	var socket := _open(2)
	for size: int in [5, 125, 126, 5000, 70000]:
		phones.of_number(2).line.say("x".repeat(size))
		var head := 2 if size < 126 else 4 if size < 65536 else 10
		var got := PackedByteArray()
		for i in 800:
			phones.poll()
			socket.poll()
			if socket.get_available_bytes() > 0:
				got.append_array(socket.get_partial_data(socket.get_available_bytes())[1])
			if got.size() >= head + size:
				break
			OS.delay_msec(1)
		assert(got.size() == head + size and got[0] == 0x81)
		var told := int(got[1])
		if told == 126:
			told = got[2] << 8 | got[3]
		elif told == 127:
			told = got[6] << 24 | got[7] << 16 | got[8] << 8 | got[9]
		assert(told == size and got[-1] == "x".unicode_at(0))


## The same phone in another window: there it goes on.
func _check_same_phone() -> void:
	var before := phones.of_number(2).line
	var first := _connect()
	first.disconnect_from_host()
	var again := _open(2)
	assert(phones.of_number(2).line != before and not before.open and phones.here().size() == 1)
	again.put_data(_frame(1, "here".to_ascii_buffer()))
	assert(_said()[0][1] == "here")


func _check_silence() -> void:
	var socket := _open(2)
	var line := phones.of_number(2).line
	assert(socket.get_status() == StreamPeerTCP.STATUS_CONNECTED)
	line._heard = Time.get_ticks_msec() - Line.ASK_MS - 1
	line.poll()
	assert(line.open and line._asked == 1, "It is asked first")
	line._heard = Time.get_ticks_msec() - Line.GIVE_UP_MS - 1
	phones.poll()
	assert(not line.open and not phones.of_number(2).here())
	# Away for a moment only. Later others play for it.
	assert(phones.of_number(2).with_us())
	phones.of_number(2).lost_at -= Phones.PATIENCE_MS
	assert(not phones.of_number(2).with_us())


func _check_new_code() -> void:
	var socket := _open(1)
	phones.show_code()
	var key := phones.key()
	var ticket := phones.ticket
	phones.forget()
	assert(phones.all.is_empty() and not phones.may_enter(key) and not phones.may_enter(ticket))
	var end := _read(socket, Callable(), 60)
	assert((end[2] << 8 | end[3]) == Line.OUT)
	phones.show_code()
	assert(phones.ticket != ticket and phones.may_enter(phones.ticket))


func _check_memory() -> void:
	assert(phones.admit(phones.ticket, _id(5), 1) != null)
	phones.keep("192.168.1.3", true)
	var later := Phones.new()
	later.memory = MEMORY
	assert(later.key() == phones.key() and later.recall("on", false) and later.recall("address", "") == "192.168.1.3")
	assert(later.admit(later.key(), _id(5), 1).number == 1)
	later.forget()
	assert(not FileAccess.file_exists(MEMORY) and later.key().is_empty() and not later.may_enter(phones.key()))
	# Tests never touch the file of a player.
	var others := Phones.new()
	assert(not others._keeps() and others.key().is_empty())


# ---------------------------------------------------------------- who plays whom

func _check_seats() -> void:
	var db := ContentDB.new()
	db.load_all()
	db.scenario.heroes = ["iron_man", "black_widow", "hulk"]
	db.scenario.villain = "red_skull"
	var g := GameController.new()
	g.setup(db, 5)
	var at_home := Phones.new()
	at_home.memory = MEMORY
	at_home.show_code()
	var one := at_home.admit(at_home.ticket, _id(1), 1)
	var seats := Seats.new(at_home)
	# A single phone plays everybody.
	assert(seats.give_out(g, true).is_empty() and seats.of_phone(one) == [0, 1, 2] and not seats.shared)
	var two := at_home.admit(at_home.ticket, _id(2), 1)
	assert(seats.of_phone(two).is_empty() and seats.name_of(0) == "HANDY 1")
	seats.take(two, 1)
	assert(seats.of_phone(two) == [1] and seats.of_phone(one) == [0, 2] and not seats.stands_in(two, 1))
	# Two of them, each with the hero he has chosen; the third belongs to the bot.
	seats.chosen = {"iron_man": 2, "black_widow": 1, "hulk": Seats.BOT}
	assert(seats.give_out(g, true) == [2] and seats.of_phone(two) == [0] and seats.of_phone(one) == [1])
	assert(seats.name_of(2).is_empty())
	# Where the bot may not play, somebody else does.
	assert(seats.give_out(g, false).is_empty() and seats.of_phone(one).size() + seats.of_phone(two).size() == 3)
	# Nobody has chosen anything, such as in a match that goes on.
	seats.chosen.clear()
	assert(seats.give_out(g, true) == [2] and seats.of_phone(one) == [0] and seats.of_phone(two) == [1])
	# One is gone for too long: another one stands in, until it is back.
	two.lost_at = Time.get_ticks_msec() - Phones.PATIENCE_MS - 1
	one.line = Line.new(null)
	assert(seats.of_phone(one) == [0, 1] and seats.stands_in(one, 1) and not seats.stands_in(one, 0))
	two.lost_at = Time.get_ticks_msec()
	assert(seats.of_phone(one) == [0] and seats.plays(two, 1))
	one.line = null
