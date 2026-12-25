class_name NetLink
extends RefCounted
## The wire of an online match (ENet, UDP). The host listens on one port; a guest knocks at all
## addresses of a code at once and keeps the first that answers. In different homes the routers
## stand in between: there both sides meet() (Rendezvous). What goes over the wire are messages:
## arrays of plain data whose first entry says what they are. Each arrives, in the order they were
## sent. Who may say what is up to OnlineSession.

signal opened(peer: int)
signal received(peer: int, message: Array)
## `for_good`: the other side has hung up. Otherwise the line went dead, and it may be picked up again.
signal closed(peer: int, for_good: bool)

## A computer that builds its table answers nothing for seconds, so it takes this long (at least,
## at most; milliseconds) until a silent one is given up.
static var patience := Vector2i(20000, 45000)
const KNOCKING := 8000
## So long two sides try to meet, and the pause between two greetings (milliseconds).
const MEETING := 7000
const MEET_AGAIN := 150
## Means nothing: only the router is to see that somebody here wants to hear from there.
const HELLO := [0x4D, 0x55]
## Nothing the game sends comes near this many bytes.
const LARGEST := 1 << 20
## More than ever come in: a guest knocks at every address of a code at once.
const MOST_PEERS := 32
## Goes with hanging up, so that it is not taken for a dead line.
const BYE := 1
## Round trips (milliseconds) up to which a line is as good as 4, 3 and 2.
const QUALITY := [60, 120, 250]

## One for the host, and one more for every guest from another home; a guest has one for every
## address until somebody answers.
var _wires: Array[ENetConnection] = []
## Wire of a meeting -> {"ways", "until", "next"}
var _meetings := {}
var _peers := {}
## Peer -> when it last said something (milliseconds).
var _heard := {}
var _hosting := false
var _give_up := 0


func host(port := 0) -> Error:
	close()
	var wire := ENetConnection.new()
	var problem := wire.create_host_bound("*", port, MOST_PEERS, 1)
	if problem == OK:
		_hosting = true
		_wires.append(wire)
	return problem


static func is_free(some_port: int) -> bool:
	var probe := PacketPeerUDP.new()
	var free := probe.bind(some_port) == OK
	probe.close()
	return free


func port() -> int:
	return _wires[0].get_local_port() if not _wires.is_empty() else 0


func knock(addresses: Array, at_port: int) -> void:
	close()
	for address: String in addresses:
		var wire := ENetConnection.new()
		if wire.create_host(1, 1) == OK and wire.connect_to_host(address, at_port, 1) != null:
			_wires.append(wire)
	_give_up = Time.get_ticks_msec() + KNOCKING


## With somebody in another home: a further wire at `own_port`, while the other side does the same.
## `ways` lead to its socket: [address, port, …], the best first. Both sides go on sending to all of
## them until something comes in, so that their routers take the knocking of the other side for an
## answer. A wire can knock at one address only, the first.
func meet(own_port: int, ways: Array) -> void:
	var wire := ENetConnection.new()
	if ways.is_empty() or wire.create_host_bound("*", own_port, MOST_PEERS, 1) != OK:
		return
	_wires.append(wire)
	_meetings[wire] = {"ways": ways, "until": Time.get_ticks_msec() + MEETING, "next": 0}
	_give_up = maxi(_give_up, _meetings[wire].until)
	wire.connect_to_host(ways[0][0], ways[0][1], 1)


func is_open() -> bool:
	return not _wires.is_empty()


## Once per frame. A listener may close the link at any moment.
func poll() -> void:
	for wire: ENetConnection in _wires.duplicate():
		while wire in _wires:
			var event := wire.service()
			var peer := event[1] as ENetPacketPeer
			match event[0]:
				ENetConnection.EVENT_CONNECT:
					_open(wire, peer)
				ENetConnection.EVENT_RECEIVE:
					_take(peer)
				ENetConnection.EVENT_DISCONNECT:
					_shut(wire, peer, event[2] == BYE)
				_:
					break
	for wire: ENetConnection in _meetings.keys():
		_go_on_meeting(wire, _meetings[wire])
	if not _hosting and _peers.is_empty() and not _wires.is_empty() and Time.get_ticks_msec() > _give_up:
		close()


## The wire goes when nobody has come, or when the other side has left.
func _go_on_meeting(wire: ENetConnection, meeting: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	if wire not in _wires:
		_meetings.erase(wire)
	elif wire.get_peers().any(func(peer: ENetPacketPeer) -> bool: return peer.get_state() == ENetPacketPeer.STATE_CONNECTED):
		return
	elif now > meeting.until:
		_meetings.erase(wire)
		_wires.erase(wire)
		_cut(wire)
	elif now >= meeting.next:
		meeting.next = now + MEET_AGAIN
		for way: Array in meeting.ways:
			wire.socket_send(way[0], way[1], PackedByteArray(HELLO))


func send(peer: int, message: Array) -> void:
	if _peers.has(peer):
		(_peers[peer] as ENetPacketPeer).send(0, var_to_bytes(message), ENetPacketPeer.FLAG_RELIABLE)
		for wire in _wires:
			wire.flush()


func peers() -> Array:
	return _peers.keys()


## Where `peer` is: at "home", or over the internet, "v4" or "v6".
func whereabouts(peer: int) -> String:
	var address: String = (_peers[peer] as ENetPacketPeer).get_remote_address() if _peers.has(peer) else ""
	return "home" if ":" not in address and not RouterDoor.is_public(address) else "v6" if ":" in address else "v4"


## Milliseconds there and back, -1 for nobody.
func ping(peer: int) -> int:
	return int((_peers[peer] as ENetPacketPeer).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if _peers.has(peer) else -1


## How good the line to `peer` is, from 4 down to 1, and 0 after `silent` milliseconds without a word.
func quality(peer: int, silent: int) -> int:
	return 0 if silence(peer) > silent else QUALITY.size() + 1 - QUALITY.bsearch(ping(peer))


## Milliseconds since `peer` last said something; 0 for nobody.
func silence(peer: int) -> int:
	return Time.get_ticks_msec() - int(_heard[peer]) if _heard.has(peer) else 0


## Sends what was said last, then hangs up; `closed` tells when.
func drop(peer: int) -> void:
	if _peers.has(peer):
		(_peers[peer] as ENetPacketPeer).peer_disconnect_later(BYE)


## Hangs up on everybody. Nothing is emitted.
func close() -> void:
	for wire in _wires:
		_cut(wire)
	_wires.clear()
	_meetings.clear()
	_peers.clear()
	_heard.clear()
	_hosting = false


func _cut(wire: ENetConnection) -> void:
	wire.flush()
	for peer in wire.get_peers():
		if peer.is_active():
			peer.peer_disconnect_now(BYE)
	wire.flush()
	wire.destroy()


func _open(wire: ENetConnection, peer: ENetPacketPeer) -> void:
	if not _hosting:
		# The others were ways to the same host.
		if not _peers.is_empty():
			peer.peer_disconnect_now(BYE)
			return
		for other in _wires:
			if other != wire:
				_cut(other)
		_wires = [wire]
		for other in wire.get_peers():
			if other != peer:
				other.peer_disconnect_now(BYE)
	peer.set_timeout(0, patience.x, patience.y)
	_peers[peer.get_instance_id()] = peer
	_heard[peer.get_instance_id()] = Time.get_ticks_msec()
	opened.emit(peer.get_instance_id())


func _take(peer: ENetPacketPeer) -> void:
	var packet := peer.get_packet()
	_heard[peer.get_instance_id()] = Time.get_ticks_msec()
	var message: Variant = bytes_to_var(packet) if packet.size() <= LARGEST else null
	if message is Array and not message.is_empty() and message[0] is String and _peers.has(peer.get_instance_id()):
		received.emit(peer.get_instance_id(), message)


func _shut(wire: ENetConnection, peer: ENetPacketPeer, for_good: bool) -> void:
	var known := _peers.erase(peer.get_instance_id())
	_heard.erase(peer.get_instance_id())
	if not _hosting and (known or not wire.get_peers().any(func(other: ENetPacketPeer) -> bool: return other != peer and other.is_active())):
		_wires.erase(wire)
	if known:
		closed.emit(peer.get_instance_id(), for_good)
	elif not _hosting and _wires.is_empty():
		close()
