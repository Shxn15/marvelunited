extends "res://tests/wip_scene.gd"
## WIP "Symbole als Spielsteine": where the fields are printed on every threat card, which
## field a symbol covers, how the pieces lie on it, the flight and the stamp, the card that
## jumps and comes back to exactly its place, and the old flat pictures when it is off.

const CodecCheck := preload("res://scripts/core/state_codec.gd")

var tile: LocationView
var hero: HeroState


func run() -> void:
	_check_print()
	_check_rules()
	_check_lying()
	Engine.time_scale = 30
	await _start_paced()
	await _play_card(0)
	await _settle()
	Engine.time_scale = 4
	hero = g.active_hero()
	tile = board.location_views[hero.location]
	await _check_stamp()
	await _check_attack_symbol()
	await _check_two_at_once()
	await _check_beaten()
	await _check_saved()
	await _check_skip()
	await _check_switch_off()
	await _stop()
	print("THREAT_PIECES_OK")
	quit()


## Every threat card of the data that is covered with symbols: villain, horsemen, Phoenix Five.
func _cards() -> Array[ThreatCard]:
	var cards: Array[ThreatCard] = []
	var paths := Array(DirAccess.get_files_at("res://data/villains")).map(func(name: String) -> String: return "res://data/villains/" + name)
	for path: String in paths + ["res://data/phoenix_five.json"]:
		_collect(JSON.parse_string(FileAccess.get_file_as_string(path)), cards)
	return cards


func _collect(data: Variant, cards: Array[ThreatCard]) -> void:
	if data is Array:
		for item: Variant in data:
			_collect(item, cards)
	elif data is Dictionary:
		for key: String in data:
			if key in ["threats", "weakened"]:
				for entry: Variant in (data[key] if data[key] is Array else data[key].values()):
					if entry is Dictionary and not entry.get("henchman", false):
						cards.append(ThreatCard.from_dict(entry, 2))
			else:
				_collect(data[key], cards)


## Every scan has its measured fields, every piece fits on its card, and no two of them are
## in the same place. Four in a row overlap like the printed ones.
func _check_print() -> void:
	var measured: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ThreatFields.DATA))
	var cards := _cards()
	assert(cards.size() > 200)
	for card in cards:
		var symbols := card.fields()
		var at := ThreatFields.places(card)
		assert(at.size() == symbols.size())
		if symbols.is_empty():
			continue
		var key := card.art.trim_prefix(ThreatFields.ART)
		assert(card.art.is_empty() or measured.has(key), "No measured fields for " + key)
		assert(card.art.is_empty() or measured[key].size() >= symbols.size(), "Too few fields on " + key)
		var printed: int = measured[key].size() if measured.has(key) else symbols.size()
		for i in at.size():
			var most := LocationView.THREAT_SIZE * 0.5 + Vector2.ONE * 0.03
			for point in SymbolShape.outline(symbols[i]):
				var corner := (at[i] + point).abs()
				assert(corner.x < most.x and corner.y < most.y, "%s: field %d hangs over the edge" % [key, i])
			if i > 0:
				assert(at[i].x - at[i - 1].x > 0.85, "%s: fields %d and %d" % [key, i - 1, i])
				assert((ThreatFields.overlap(at, i) > 0.0) == (printed == 4), key)


func _card(requirements: Dictionary) -> ThreatCard:
	return ThreatCard.from_dict({"id": "test", "name": "Test", "requirements": requirements})


## The rules count as before; the field a symbol lies on is remembered beside it.
func _check_rules() -> void:
	var card := _card({Sym.MOVE: 1, Sym.HEROIC: 2, Sym.ATTACK: 1})
	assert(card.fields() == [Sym.MOVE, Sym.HEROIC, Sym.HEROIC, Sym.ATTACK] and card.covered().is_empty())
	assert(card.next_field(Sym.HEROIC) == 1 and card.next_field(Sym.HEROIC, 2) == 2 and card.next_field(Sym.HEROIC, 3) == 1)
	assert(card.next_field(Sym.WILD) == -1 and card.next_field(Sym.MOVE, 99) == 0)
	assert(not card.contribute(Sym.HEROIC, 2) and card.covered() == [2] and card.next_field(Sym.HEROIC, 2) == 1)
	assert(not card.contribute(Sym.ATTACK) and not card.contribute(Sym.WILD) and card.covered() == [2, 3])
	assert(not card.contribute(Sym.HEROIC, 2) and card.covered() == [2, 3, 1] and card.next_field(Sym.HEROIC) == -1)
	assert(card.contribute(Sym.MOVE) and card.cleared and card.covered() == [2, 3, 1, 0])
	# Taken off again by a rule, and a save from before the places were known.
	card = _card({Sym.HEROIC: 3})
	card.contribute(Sym.HEROIC, 2)
	card.progress[Sym.HEROIC] = 0
	assert(card.covered().is_empty())
	card.contribute(Sym.HEROIC, 1)
	assert(card.covered() == [1])
	card.placed.clear()
	card.progress[Sym.HEROIC] = 2
	assert(card.covered() == [0, 1] and card.next_field(Sym.HEROIC) == 2)
	# A henchman only has life.
	var thug := ThreatCard.from_dict({"id": "h", "henchman": true, "health": 4})
	thug.contribute(Sym.ATTACK)
	assert(thug.placed.is_empty() and thug.remaining_health() == 3)


## Pieces side by side lie flat. Overlapping ones lean on the neighbours that were there
## first, and never cut through each other, in whatever order they are placed.
func _check_lying() -> void:
	var thick := 0.09
	var row := ThreatFields.places(_card({Sym.HEROIC: 3}))
	for i in 3:
		var flat := ThreatFields.lie(row, i, [2, 0, 1], thick)
		assert(flat.basis.is_equal_approx(Basis.IDENTITY) and flat.origin.is_equal_approx(Vector3(row[i].x, 0, row[i].y)))
	var four := ThreatFields.places(_card({Sym.HEROIC: 4}))
	var shape := SymbolShape.outline(Sym.HEROIC)
	for order: Array[int] in [[0, 1, 2, 3] as Array[int], [3, 2, 1, 0] as Array[int], [0, 2, 1, 3] as Array[int], [1, 3, 0, 2] as Array[int]]:
		var below: Array[Transform3D] = []
		for n in order.size():
			var lies := ThreatFields.lie(four, order[n], order, thick)
			for corner in shape:
				assert((lies * Vector3(corner.x, 0, corner.y)).y > -0.012, "%s: %d sinks into the card" % [order, order[n]])
			for other in n:
				for corner in shape:
					var point := lies * Vector3(corner.x, 0, corner.y)
					var inside := below[other].affine_inverse() * point
					if Geometry2D.is_point_in_polygon(Vector2(inside.x, inside.z), shape):
						assert(inside.y > thick - 0.02, "%s: %d cuts %d" % [order, order[n], order[other]])
			below.append(lies)


func _threat(requirements: Dictionary) -> ThreatCard:
	var card := _card(requirements)
	card.art = "res://assets/textures/ultron/threat_1.webp"
	g.locations[hero.location].threat = card
	g.turn.pool = {Sym.ATTACK: 4, Sym.HEROIC: 6, Sym.MOVE: 2}
	g.process()
	assert(tile.has_pieces() == WipSettings.enabled(WipSettings.THREAT_STONES))
	return card


func _drops() -> Array:
	return board.get_children().filter(func(n: Node) -> bool: return n is SymbolDrop and not n.is_queued_for_deletion())


## The blow is one of light, the glitter of a single symbol is still drawn.
func _impacts(kind: ComicImpact.Kind) -> Array:
	if kind == ComicImpact.Kind.STRIKE:
		return board.get_children().filter(func(n: Node) -> bool: return n is HoloHit and not n.is_queued_for_deletion())
	return hud._root.get_children().filter(func(n: Node) -> bool: return n is ComicImpact and n.kind == kind and not n.is_queued_for_deletion())


## One symbol: from the hero in an arc, down on exactly its field, the card jumps, a small
## glitter, no blow.
func _check_stamp() -> void:
	var card := _threat({Sym.HEROIC: 3})
	var home := tile.threat_card.transform
	assert(tile._stamps.size() == 3 and tile._stamps.all(func(s: Node3D) -> bool: return not s.visible))
	g.perform({"kind": "threat", "symbol": Sym.HEROIC, "field": 2})
	assert(card.covered() == [2] and not g.waiting)
	while _drops().is_empty():
		await process_frame
	var drop: SymbolDrop = _drops()[0]
	var pawn: Puck = board.hero_pucks[hero.index]
	assert(drop._start.distance_to(pawn.global_position + Vector3.UP * SymbolDrop.HAND) < 0.01)
	var end := tile.piece_at_rest(2).origin
	assert(tile.threat_card.to_local(end).is_equal_approx(Vector3(tile._places[2].x, LocationView.THREAT_TOP, tile._places[2].y)))
	var highest := 0.0
	while is_instance_valid(drop) and not drop.is_queued_for_deletion():
		highest = maxf(highest, drop._piece.global_position.y - end.y)
		assert(not tile._stamps[2].visible)
		await process_frame
	assert(highest > 0.8 and tile._stamps[2].visible and not tile._stamps[0].visible)
	assert(tile._stamps[2].global_position.is_equal_approx(end) or not tile._twitch.at_rest())
	assert(_impacts(ComicImpact.Kind.GLINT).size() == 1 and _impacts(ComicImpact.Kind.STRIKE).is_empty())
	var jump := 0.0
	while not tile._twitch.at_rest():
		jump = maxf(jump, tile.threat_card.position.y - home.origin.y)
		assert(tile.threat_card.position.y >= home.origin.y)
		await process_frame
	assert(jump > 0.02 and tile.threat_card.transform == home)
	await _settle()


## The fist is put down like every other symbol: the hero stays where he is.
func _check_attack_symbol() -> void:
	_threat({Sym.MOVE: 1, Sym.HEROIC: 1, Sym.ATTACK: 1})
	var pawn: Puck = board.hero_pucks[hero.index]
	var stand := pawn.global_position
	g.perform({"kind": "threat", "symbol": Sym.ATTACK})
	while g.flow_open:
		assert(pawn.global_position.is_equal_approx(stand) and _impacts(ComicImpact.Kind.STRIKE).is_empty())
		await process_frame
	assert(tile._stamps[2].visible and tile.symbol_on(2) == Sym.ATTACK)


## Two clicks right after each other: both are in the air at once, each for its own field.
func _check_two_at_once() -> void:
	var card := _threat({Sym.HEROIC: 3})
	var home := tile.threat_card.transform
	g.perform({"kind": "threat", "symbol": Sym.HEROIC, "field": 1})
	g.perform({"kind": "threat", "symbol": Sym.HEROIC, "field": 0})
	assert(card.covered() == [1, 0])
	var most := 0
	while g.flow_open:
		most = maxi(most, _drops().size())
		await process_frame
	assert(most == 2 and tile._stamps[0].visible and tile._stamps[1].visible and not tile._stamps[2].visible)
	while not tile._twitch.at_rest():
		await process_frame
	assert(tile.threat_card.transform == home)


## The last symbol is the blow: strike, tear, and the pieces jump off.
func _check_beaten() -> void:
	for tears: bool in [true, false]:
		WipSettings.set_enabled(WipSettings.THREAT_TEAR, tears)
		_threat({Sym.HEROIC: 1, Sym.MOVE: 1})
		g.perform({"kind": "threat", "symbol": Sym.MOVE})
		await _settle()
		while not _impacts(ComicImpact.Kind.GLINT).is_empty():
			await process_frame
		g.perform({"kind": "threat", "symbol": Sym.HEROIC})
		var struck := false
		var loose := 0
		while g.flow_open:
			struck = struck or not _impacts(ComicImpact.Kind.STRIKE).is_empty()
			assert(_impacts(ComicImpact.Kind.GLINT).is_empty())
			for node in board.get_children():
				if node is ThreatTear:
					loose = node._loose.size()
			await process_frame
		assert(struck and loose == (2 if tears else 0) and not tile.threat_card.visible and tile._check.visible)
	WipSettings.set_enabled(WipSettings.THREAT_TEAR, true)
	while board.get_children().any(func(n: Node) -> bool: return n is ThreatTear):
		await process_frame


## The places survive a save; undo takes the last piece off again.
func _check_saved() -> void:
	var card := _threat({Sym.HEROIC: 3})
	g.perform({"kind": "threat", "symbol": Sym.HEROIC, "field": 1})
	g.perform({"kind": "threat", "symbol": Sym.HEROIC, "field": 2})
	await _settle()
	var saved := CodecCheck.encode(g)
	assert(not saved.is_empty())
	assert(TurnUndo.can_undo(g))
	TurnUndo.undo(g)
	await _settle()
	assert(g.locations[hero.location].threat.covered() == [1])
	assert(tile._stamps[1].visible and not tile._stamps[2].visible)
	assert(CodecCheck.decode(g, saved))
	g.changed.emit()
	await process_frame
	hero = g.active_hero()
	tile = board.location_views[hero.location]
	assert(g.locations[hero.location].threat.covered() == [1, 2])
	assert(tile._stamps[1].visible and tile._stamps[2].visible and not tile._stamps[0].visible)


## Ended early, everything is in its place at once.
func _check_skip() -> void:
	_threat({Sym.HEROIC: 3})
	var home := tile.threat_card.transform
	g.perform({"kind": "threat", "symbol": Sym.HEROIC})
	await process_frame
	await process_frame
	main.playback.finish_lanes()
	assert(not g.flow_open and tile._stamps[0].visible and tile.threat_card.transform == home)
	await process_frame
	assert(_drops().is_empty())


## Off: flat pictures in even steps, the hero strikes for a fist, and no piece anywhere. The
## switch rebuilds the card at once.
func _check_switch_off() -> void:
	var card := _threat({Sym.HEROIC: 2, Sym.ATTACK: 1})
	card.contribute(Sym.HEROIC)
	WipSettings.set_enabled(WipSettings.THREAT_STONES, false)
	assert(not tile.has_pieces() and tile._stamps.size() == 3 and tile._stamps[0].visible and not tile._stamps[1].visible)
	assert((tile._stamps[0] as MeshInstance3D).mesh is PlaneMesh and is_zero_approx(tile._stamps[1].position.x))
	var pawn: Puck = board.hero_pucks[hero.index]
	var stand := pawn.global_position
	var moved := false
	g.perform({"kind": "threat", "symbol": Sym.ATTACK})
	while g.flow_open:
		assert(_drops().is_empty())
		moved = moved or pawn.global_position.distance_to(stand) > 0.05
		await process_frame
	assert(moved and tile._stamps[2].visible)
	WipSettings.set_enabled(WipSettings.THREAT_STONES, true)
	assert(tile.has_pieces() and tile._stamps[0].visible and tile._stamps[2].visible and not tile._stamps[1].visible)
