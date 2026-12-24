extends "res://tests/wip_scene.gd"
## WIP "Symbolfelder anklicken": which fields light up, that a click lays the symbol on
## exactly the field below the pointer, that covered, unsuitable and double-clicked fields do
## nothing, the enemies and tokens with only one way, and the old way when it is off.

var tile: LocationView
var hero: HeroState
var loc: LocationState


func run() -> void:
	Engine.time_scale = 30
	await _start_paced()
	await _check_hand_preview()
	await _play_card(0)
	await _settle()
	hud.flights.finish_all()
	Engine.time_scale = 6
	hero = g.active_hero()
	tile = board.location_views[hero.location]
	loc = g.locations[hero.location]
	await _look_at(tile)
	await _check_lit()
	await _check_click()
	await _check_double()
	await _check_overlap()
	await _check_hover()
	await _check_henchman()
	await _check_last_symbol()
	await _check_crisis()
	await _check_hidden()
	await _check_flat()
	await _check_switch_off()
	await _check_walk()
	await _check_tilt()
	await _stop()
	print("THREAT_FIELDS_OK")
	quit()


func _look_at(view: LocationView) -> void:
	board._calm_target = view.position + Vector3(0, 0, 1.6)
	board._target_distance = 13.0
	for i in 300:
		await process_frame
		if board._focus.distance_to(board._calm_target) < 0.001 and absf(board._distance - 13.0) < 0.01:
			return
	assert(false, "The camera does not come to rest.")


func _threat(data: Dictionary, pool: Dictionary, tokens: Array = []) -> ThreatCard:
	await _settle()
	var card := ThreatCard.from_dict({"id": "test", "name": "Test", "art": "res://assets/textures/ultron/threat_1.webp"}.merged(data, true))
	loc.threat = card
	loc.hidden_threat = null
	loc.tokens.assign(tokens)
	g.turn.pool = pool
	hero.tokens.clear()
	g.process()
	board._clicks = ClickGuard.new()
	assert(not g.waiting)
	return card


func _at(field: int, off := Vector2.ZERO) -> Vector2:
	var place := tile._places[field] + off
	return _on_card(tile, place)


## A place on the threat card, from its middle.
func _on_card(view: LocationView, at: Vector2) -> Vector2:
	return board.camera.unproject_position(view.card_point(at, 0.09))


func _on_tile(view: LocationView, point: Vector3) -> Vector2:
	return board.camera.unproject_position(view.to_global(point))


func _lit(view := tile) -> Array:
	return range(view._fields.size()).filter(func(i: int) -> bool: return view._fields[i].visible)


## Runs `clicks` and tells how many actions they were. No choice opens and the camera stays.
func _acts(clicks: Callable) -> int:
	var before := g.journal.size()
	var eye := board._calm_target
	clicks.call()
	assert(not hud.dock._flyout.visible and board._calm_target == eye)
	return g.journal.size() - before


## What a hand card would give already lights up the fields before it is played.
func _check_hand_preview() -> void:
	hero = g.active_hero()
	tile = board.location_views[hero.location]
	loc = g.locations[hero.location]
	var card := ThreatCard.from_dict({"id": "test", "requirements": {Sym.MOVE: 1, Sym.HEROIC: 1, Sym.ATTACK: 1}, "art": "res://assets/textures/ultron/threat_1.webp"})
	loc.threat = card
	g.process()
	assert(g.phase == GameController.Phase.HERO_PLAY and _lit().is_empty())
	board.set_preview_actions([{"kind": "threat", "symbol": Sym.MOVE}, {"kind": "threat", "symbol": Sym.ATTACK}])
	assert(_lit() == [0, 2])
	board.set_preview_actions([])
	assert(_lit().is_empty())
	await process_frame


## All free fields with a fitting symbol at the hero's location, together with the civilians;
## nothing else, and never the whole card.
func _check_lit() -> void:
	var needs := {Sym.MOVE: 1, Sym.HEROIC: 2, Sym.ATTACK: 1}
	var card: ThreatCard = await _threat({"requirements": needs}, {Sym.HEROIC: 2}, [Sym.CIVILIAN, Sym.THUG])
	assert(_lit() == [1, 2] and not tile._threat_glow.visible and tile._glows[0].visible and not tile._glows[1].visible)
	for view in board.location_views:
		assert(view == tile or _lit(view).is_empty())
	card.contribute(Sym.HEROIC, 1)
	g.process()
	assert(_lit() == [2])
	card = await _threat({"requirements": needs}, {Sym.WILD: 1})
	assert(_lit() == [0, 1, 2, 3])
	board.select_move(true)
	assert(_lit().is_empty())
	board.select_move(false)
	assert(_lit() == [0, 1, 2, 3])
	await _threat({"requirements": needs}, {})
	assert(_lit().is_empty())


## The symbol goes to the field that was clicked, at once.
func _check_click() -> void:
	var card: ThreatCard = await _threat({"requirements": {Sym.MOVE: 1, Sym.HEROIC: 2, Sym.ATTACK: 1}}, {Sym.HEROIC: 3, Sym.MOVE: 1})
	assert(_acts(_click.bind(_at(2))) == 1)
	assert(card.covered() == [2] and g.remaining(Sym.HEROIC) == 2 and g.remaining(Sym.MOVE) == 1)
	assert(_lit() == [0, 1] and int(g.journal[-1].action.field) == 2)
	# While it is still on its way: the covered field, one without a symbol for it, the text
	# of the card. None of them does anything.
	board._clicks = ClickGuard.new()
	for spot: Vector2 in [_at(2), _at(3), _on_tile(tile, Vector3(0, 0.09, LocationView.THREAT_Z - 0.4))]:
		assert(_acts(_click.bind(spot)) == 0)
	# Two quick clicks on different fields both count.
	assert(_acts(func() -> void:
		_click(_at(0))
		_click(_at(1))) == 2)
	assert(card.covered() == [2, 0, 1] and g.remaining(Sym.HEROIC) == 1 and g.remaining(Sym.MOVE) == 0)
	await _settle()
	assert(tile._stamps[0].visible and tile._stamps[1].visible and tile._stamps[2].visible and not tile._stamps[3].visible)
	# A click beside the outline still means the field, but not one that is farther away.
	card = await _threat({"requirements": {Sym.HEROIC: 3}}, {Sym.HEROIC: 3})
	assert(_acts(_click.bind(_at(1, Vector2(0.0, 0.56)))) == 1 and card.covered() == [1])
	assert(_acts(_click.bind(_at(0, Vector2(0.0, -0.62)))) == 0)


## A double click is one symbol, on the field and just beside it.
func _check_double() -> void:
	for off: Vector2 in [Vector2.ZERO, Vector2(0.64, 0.0)]:
		for fresh: bool in [false, true]:
			var card: ThreatCard = await _threat({"requirements": {Sym.HEROIC: 3}}, {Sym.HEROIC: 3})
			assert(_acts(func() -> void:
				_click(_at(0, off))
				if fresh:
					board._clicks = ClickGuard.new()
				_click(_at(0, off))) == 1)
			assert(card.covered() == [0])


## Where the fields overlap, the click means what lies on top there.
func _check_overlap() -> void:
	var art := {"requirements": {Sym.HEROIC: 4}, "art": "res://assets/textures/magneto/threat_1.webp"}
	if not ResourceLoader.exists(art.art):
		art.art = g.db.villains.magneto.threats[0].art
	var card: ThreatCard = await _threat(art, {Sym.HEROIC: 4})
	assert(_lit() == [0, 1, 2, 3] and ThreatFields.overlap(tile._places, 1) > 0.0)
	var tip := _at(0, Vector2(0.52, -0.2))
	assert(Geometry2D.is_point_in_polygon(tile._places[0] + Vector2(0.52, -0.2) - tile._places[1], SymbolShape.outline(Sym.HEROIC)))
	assert(_acts(_click.bind(tip)) == 1 and card.covered() == [0])
	board._clicks = ClickGuard.new()
	assert(_acts(_click.bind(tip)) == 0)
	assert(_acts(_click.bind(_at(2, Vector2(0.15, 0.1)))) == 1 and card.covered() == [0, 2])
	# The new piece now lies over the edge of its neighbours.
	board._clicks = ClickGuard.new()
	assert(_acts(_click.bind(_at(2, Vector2(-0.38, -0.1)))) == 0)


## The field below the pointer shows its symbol, and the dock what it would cost.
func _check_hover() -> void:
	await _threat({"requirements": {Sym.MOVE: 1, Sym.HEROIC: 1, Sym.ATTACK: 1}}, {Sym.HEROIC: 1, Sym.MOVE: 1})
	var preview := func(field: int) -> float: return tile._fields[field].material_override.get_shader_parameter("preview")
	var point := func(at: Vector2) -> void:
		var motion := InputEventMouseMotion.new()
		motion.position = at
		root.push_input(motion, true)
	point.call(_at(1))
	assert(board._preview_symbols == [Sym.HEROIC] and preview.call(1) > 0.5 and preview.call(0) == 0.0)
	point.call(_at(0))
	assert(board._preview_symbols == [Sym.MOVE] and preview.call(0) > 0.5 and preview.call(1) == 0.0)
	for at: Vector2 in [_at(2), _on_tile(tile, Vector3(0, 0.09, LocationView.THREAT_Z - 0.4))]:
		point.call(at)
		assert(board._preview_symbols.is_empty() and [0, 1, 2].all(func(i: int) -> bool: return preview.call(i) == 0.0))


## A henchman is hit by a click on his card. Only fist or heroic actions are a real choice.
func _check_henchman() -> void:
	var thug := {"henchman": true, "health": 4, "heroic_cost": 2, "requirements": {}}
	var card: ThreatCard = await _threat(thug, {Sym.ATTACK: 3})
	assert(_lit() == [0] and not tile._threat_glow.visible and not tile.has_fields())
	var face := _on_tile(tile, Vector3(-1.2, 0.09, LocationView.THREAT_Z))
	assert(_acts(func() -> void:
		_click(face)
		_click(face)
		_click(_on_tile(tile, Vector3(1.0, 0.09, LocationView.THREAT_Z)))) == 1)
	assert(card.remaining_health() == 3)
	card = await _threat(thug, {Sym.ATTACK: 1, Sym.HEROIC: 2})
	_click(face)
	assert(hud.dock._flyout.visible and hud.dock._choices.get_child_count() == 2 and card.remaining_health() == 4)
	hud.dock.clear_choices()
	await _threat(thug, {Sym.HEROIC: 1})
	assert(_lit().is_empty())


## The last symbol beats the card: a click right after it is not for the card behind it.
func _check_last_symbol() -> void:
	await _threat({"requirements": {Sym.HEROIC: 1, Sym.MOVE: 1}}, {Sym.HEROIC: 4, Sym.MOVE: 1})
	assert(_acts(_click.bind(_at(1))) == 1)
	assert(_acts(_click.bind(_at(0))) == 1 and not loc.has_active_threat())
	board._clicks = ClickGuard.new()
	assert(_acts(_click.bind(_at(0))) == 0 and _lit().is_empty())
	await _settle()


## A crisis goes with a click when only one symbol can do it, and never two with a double click.
func _check_crisis() -> void:
	await _threat({"requirements": {Sym.HEROIC: 1}}, {Sym.HEROIC: 2})
	loc.threat = null
	g.villain.protected_by_location_crises = true
	g.crisis_tokens[loc] = 3
	g.process()
	var at := _on_tile(tile, tile._crisis.position)
	assert(tile._crisis_glow.visible)
	assert(_acts(func() -> void:
		_click(at)
		_click(at + Vector2(12, 0))) == 1)
	assert(int(g.crisis_tokens[loc]) == 2)
	g.turn.pool = {Sym.HEROIC: 1, Sym.ATTACK: 1}
	g.process()
	board._clicks = ClickGuard.new()
	await _settle()
	_click(at)
	assert(hud.dock._flyout.visible and int(g.crisis_tokens[loc]) == 2)
	hud.dock.clear_choices()
	g.crisis_tokens.erase(loc)
	g.villain.protected_by_location_crises = false
	g.process()


## A hidden threat is turned over; the same double click does not cover a field on it.
func _check_hidden() -> void:
	await _threat({}, {Sym.HEROIC: 3})
	loc.hidden_threat = ThreatCard.from_dict({"id": "test", "name": "Test", "text": "Text", "requirements": {Sym.HEROIC: 3},
		"art": "res://assets/textures/ultron/threat_1.webp"})
	loc.threat = null
	g.process()
	var at := _on_tile(tile, Vector3(0, 0.09, LocationView.THREAT_Z + 0.9))
	assert(_acts(func() -> void:
		_click(at)
		_click(at)) == 1)
	assert(loc.hidden_threat == null and loc.threat != null and loc.threat.covered().is_empty())
	await _settle()


## With flat pictures instead of pieces the printed fields are the target too.
func _check_flat() -> void:
	WipSettings.set_enabled(WipSettings.THREAT_STONES, false)
	var card: ThreatCard = await _threat({"requirements": {Sym.HEROIC: 3}}, {Sym.HEROIC: 3})
	assert(not tile.has_pieces() and _lit() == [0, 1, 2])
	assert(_acts(_click.bind(_at(2))) == 1 and card.covered() == [2] and _lit() == [0, 1])
	await _settle()
	WipSettings.set_enabled(WipSettings.THREAT_STONES, true)


## Off: the whole card lights up and the dock asks for the target.
func _check_switch_off() -> void:
	WipSettings.set_enabled(WipSettings.THREAT_FIELDS, false)
	var card: ThreatCard = await _threat({"requirements": {Sym.HEROIC: 3}}, {Sym.HEROIC: 3})
	assert(tile._threat_glow.visible and _lit().is_empty())
	_click(_at(2))
	assert(hud.dock._flyout.visible and hud.dock._choices.get_child_count() == 1 and card.covered().is_empty())
	hud.dock._choices.get_child(0).pressed.emit()
	assert(card.covered() == [0])
	await _settle()
	WipSettings.set_enabled(WipSettings.THREAT_FIELDS, true)
	assert(not tile._threat_glow.visible and _lit() == [1, 2])


## WIP "Bedrohungen schräg hingelegt": every card is turned a little and its fields, its edge
## and its pieces turn with it. Switched off it lies straight again at once.
func _check_tilt() -> void:
	var limit := deg_to_rad(LocationView.studio_profile.karte_schraeg)
	var card: ThreatCard = await _threat({"requirements": {Sym.HEROIC: 3}}, {Sym.HEROIC: 3})
	for view: LocationView in board.location_views:
		if is_instance_valid(view.threat_card):
			var turn := absf(view.threat_card.rotation.y)
			assert(turn > limit * 0.5 and turn < limit * 1.01)
	card.contribute(Sym.HEROIC, 0)
	g.process()
	for tilted: bool in [true, false]:
		WipSettings.set_enabled(WipSettings.THREAT_TILT, tilted)
		assert(is_zero_approx(tile.threat_card.rotation.y) != tilted)
		assert(tile.piece_at_rest(0).basis.is_equal_approx(tile.threat_card.global_basis))
		var half := LocationView.THREAT_SIZE * 0.5
		for corner: Vector2 in [half, -half, Vector2(half.x, -half.y), Vector2(-half.x, half.y)]:
			assert(tile.over_threat(tile.card_point(corner * 0.98, 0.09)))
			assert(not tile.over_threat(tile.card_point(corner * 1.03, 0.09)))
		for field: int in [1, 2]:
			assert(tile.free_field_at(tile.card_point(tile._places[field], 0.09)) == field)
		assert(tile.free_field_at(tile.card_point(tile._places[0], 0.09)) == -1)
	WipSettings.set_enabled(WipSettings.THREAT_TILT, true)


## Walking somewhere with a double click does not cover the field that lies there.
func _check_walk() -> void:
	await _threat({"requirements": {Sym.HEROIC: 3}}, {Sym.MOVE: 1, Sym.HEROIC: 3})
	board.reset_camera()
	for i in 200:
		await process_frame
	var goal: int = g.neighbors(hero.location)[0]
	var there: LocationView = board.location_views[goal]
	g.locations[goal].threat = ThreatCard.from_dict({"id": "test", "requirements": {Sym.HEROIC: 3}, "art": "res://assets/textures/ultron/threat_1.webp"})
	g.locations[goal].hidden_threat = null
	g.locations[goal].tokens.clear()
	g.process()
	var at := _on_card(there, there._places[1])
	board.select_move(true)
	_click(at)
	assert(hero.location == goal and _lit(there) == [0, 1, 2])
	_click(at)
	assert(g.locations[goal].threat.covered().is_empty())
	board._clicks = ClickGuard.new()
	_click(at)
	assert(g.locations[goal].threat.covered() == [1])
	await _settle()
