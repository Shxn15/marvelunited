class_name RouterDoor
extends RefCounted
## Asks the own router to let everybody in at one port (UPnP). That helps where two homes do not
## find to each other otherwise, because one of the routers uses another port for every partner. Many
## routers do it only if their owner has allowed it. Looking for the router takes a while, so all of
## it happens in a thread. The door shuts by itself after LEASE seconds; who is inside stays there.
##
##   var door := RouterDoor.new(52311)
##   while not door.poll(): ...
##   door.way   # ["203.0.113.7", 52311], [] if the router does not do it

const LOOKING := 1000
const LEASE := 600
const TITLE := "Marvel United"

## Scripted runs (tests, screenshot tool) leave the router of the player alone.
static var allowed := not OS.get_cmdline_args().has("--script")
## Those that still ask. They come to an end even if nobody wants to know any more: waiting for them
## would hold up the picture.
static var _asking: Array[RouterDoor] = []

var way: Array = []

var _port := 0
var _thread := Thread.new()


func _init(port: int) -> void:
	_port = port
	if allowed and _thread.start(_run) == OK:
		_asking.append(self)


## True when there is an answer.
func poll() -> bool:
	return self not in _asking


func _run() -> void:
	_on_answer.call_deferred(_ask())


func _on_answer(p_way: Array) -> void:
	_thread.wait_to_finish()
	way = p_way
	_asking.erase(self)


## Only when the game ends in between.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _thread.is_started():
		_thread.wait_to_finish()


func _ask() -> Array:
	var finder := UPNP.new()
	if finder.discover(LOOKING, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS:
		return []
	var router := finder.get_gateway()
	if router == null or not router.is_valid_gateway():
		return []
	var address := router.query_external_address()
	if not is_public(address) or router.add_port_mapping(_port, _port, TITLE, "UDP", LEASE) != UPNP.UPNP_RESULT_SUCCESS:
		return []
	return [address, _port]


## Not one of a network behind another router.
static func is_public(address: String) -> bool:
	if not address.is_valid_ip_address() or ":" in address:
		return false
	var part := Array(address.split(".")).map(func(number: String) -> int: return int(number))
	return not (part[0] in [0, 10, 127] or (part[0] == 192 and part[1] == 168) or (part[0] == 172 and part[1] in range(16, 32))
		or (part[0] == 100 and part[1] in range(64, 128)) or (part[0] == 169 and part[1] == 254))
