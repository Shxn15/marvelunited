class_name NetLink
extends RefCounted
## The wire of an online match (ENet, UDP). The host listens on one port; a guest knocks at all
## addresses of a code at once and keeps the first that answers. What goes over it are messages:
## arrays of plain data whose first entry says what they are. Each arrives, in the order they were
## sent. Who may say what is up to OnlineSession.

signal opened(peer: int)
signal received(peer: int, message: Array)
signal closed(peer: int)
## Guest: nobody has answered at any of the addresses.
signal unanswered

## A computer that builds its table answers nothing for seconds, so it takes this long (at least,
## at most; milliseconds) until a silent one is given up.
const PATIENCE := Vector2i(20000, 45000)
const KNOCKING := 8000
## Nothing the game sends comes near this many bytes.
const LARGEST := 1 << 20
const MOST_PEERS := 8

## One for the host; a guest has one for every address until somebody answers.
var _wires: Array[ENetConnection] = []
var _peers := {}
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
					_shut(wire, peer)
				_:
					break
	if not _hosting and _peers.is_empty() and not _wires.is_empty() and Time.get_ticks_msec() > _give_up:
		_fail()


func send(peer: int, message: Array) -> void:
	if _peers.has(peer):
		(_peers[peer] as ENetPacketPeer).send(0, var_to_bytes(message), ENetPacketPeer.FLAG_RELIABLE)
		for wire in _wires:
			wire.flush()


func peers() -> Array:
	return _peers.keys()


## Milliseconds there and back, -1 for nobody.
func ping(peer: int) -> int:
	return int((_peers[peer] as ENetPacketPeer).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if _peers.has(peer) else -1


## Sends what was said last, then hangs up; `closed` tells when.
func drop(peer: int) -> void:
	if _peers.has(peer):
		(_peers[peer] as ENetPacketPeer).peer_disconnect_later()


## Hangs up on everybody. Nothing is emitted.
func close() -> void:
	for wire in _wires:
		wire.flush()
		for peer in wire.get_peers():
			if peer.is_active():
				peer.peer_disconnect_now()
		wire.flush()
		wire.destroy()
	_wires.clear()
	_peers.clear()
	_hosting = false


func _open(wire: ENetConnection, peer: ENetPacketPeer) -> void:
	peer.set_timeout(0, PATIENCE.x, PATIENCE.y)
	if not _hosting:
		# The others were ways to the same host.
		for other in _wires:
			if other != wire:
				other.destroy()
		_wires = [wire]
	_peers[peer.get_instance_id()] = peer
	opened.emit(peer.get_instance_id())


func _take(peer: ENetPacketPeer) -> void:
	var packet := peer.get_packet()
	var message: Variant = bytes_to_var(packet) if packet.size() <= LARGEST else null
	if message is Array and not message.is_empty() and message[0] is String and _peers.has(peer.get_instance_id()):
		received.emit(peer.get_instance_id(), message)


func _shut(wire: ENetConnection, peer: ENetPacketPeer) -> void:
	var known := _peers.erase(peer.get_instance_id())
	if not _hosting:
		_wires.erase(wire)
	if known:
		closed.emit(peer.get_instance_id())
	elif not _hosting and _wires.is_empty():
		_fail()


func _fail() -> void:
	close()
	unanswered.emit()
