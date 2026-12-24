extends "res://tests/wip_scene.gd"
## WIP "Warnung als Sprechblase": ending the turn with symbols left shows them right above the
## button, which stays below the pointer; its next click ends the turn, a double click does not.
## A click elsewhere, a taken back or a new action take the bubble away, turning the table does
## not. Switched off, the window asks as before (wip_flow_test).
## godot --headless --path . --script res://tests/end_bubble_test.gd

var bubble: EndTurnBubble


func run() -> void:
	root.size = Vector2i(1600, 900)
	WipSettings.use_defaults()
	await _start()
	bubble = hud.end_bubble
	await _check_bubble()
	await _check_elsewhere()
	await _check_built_anew()
	await _check_actions()
	await _check_location()
	await _check_nothing_left()
	await _stop()
	print("END_BUBBLE_OK")
	quit(0)


## Plays a card and leaves the hero with exactly these tokens and symbols.
func _with(left: Dictionary, special := false) -> void:
	while g.phase != GameController.Phase.HERO_PLAY:
		if g.pending.is_empty():
			await process_frame
		else:
			g.resolve_choice(0)
	hud.banner.finish()
	await _play_card(0)
	hud.flights.finish_all()
	while not g.pending.is_empty():
		g.resolve_choice(0)
	for symbol: String in Sym.ALL:
		g.turn.pool[symbol] = 0
		g.active_hero().tokens[symbol] = int(left.get(symbol, 0))
	g.turn.special_used = not special
	var here: LocationState = g.locations[g.active_hero().location]
	here.tokens.assign([Sym.CIVILIAN, Sym.THUG])
	g.changed.emit()
	await process_frame
	await process_frame


func _view() -> Control:
	return hud._end_actions.get_node_or_null("EndTurnBubble")


func _press_end() -> void:
	_click(_end_button().get_global_rect().get_center())
	await process_frame
	await process_frame


## As if the player had read it.
func _read() -> void:
	bubble._since -= EndTurnBubble.SETTLE


func _check_bubble() -> void:
	var hero := g.active_hero()
	await _with({Sym.MOVE: 1, Sym.ATTACK: 2})
	var button := _end_button()
	var place := button.get_global_rect()
	assert(not bubble.is_open() and button.text == "ZUG BEENDEN")
	await _press_end()
	await create_timer(0.35).timeout
	assert(bubble.is_open() and g.active_hero() == hero and hud.get_node_or_null("EndTurnWarning") == null)
	assert(_end_button() == button and button.get_global_rect() == place, "the button moved away from the pointer")
	assert(button.text == "TROTZDEM BEENDEN" and _readable(button.text) and _readable("Noch übrig"))
	# Its pictures: what is left, and how often.
	var row: Node = _view().find_child("Symbols", true, false)
	assert(row.get_children().map(func(n: Node) -> String: return n.name) == [Sym.MOVE, Sym.ATTACK])
	assert(row.get_node(Sym.MOVE).get_node_or_null("Count") == null and (row.get_node(Sym.ATTACK).get_node("Count") as Label).text == "×2")
	var plate: Control = _view().get_node("Plate")
	var tab: Control = _view().get_node("Tab")
	assert(plate.get_global_rect().end.y < place.position.y and place.position.y - tab.get_global_rect().end.y < 14.0, "not right above the button")
	assert(absf(tab.get_global_rect().get_center().x - place.get_center().x) < 1.0 and plate.get_global_rect().end.x <= place.end.x + 1.0)
	assert(not plate.get_global_rect().intersects(_undo_button().get_global_rect()), "it covers the undo button")
	# The second click of a double click is no answer, the next one is.
	bubble._since = Time.get_ticks_msec()
	await _press_end()
	assert(bubble.is_open() and g.active_hero() == hero)
	_read()
	await _press_end()
	hud.banner.finish()
	assert(not bubble.is_open() and g.active_hero() != hero)


func _check_elsewhere() -> void:
	await _with({Sym.WILD: 1}, false)
	var hero := g.active_hero()
	var place := _end_button().get_global_rect()
	await _press_end()
	assert(bubble.is_open())
	# Turning the table to have a look is no answer.
	var beside := Vector2(330, 640)
	var turned := board._yaw
	_drag(beside, Vector2(80, 0))
	await process_frame
	assert(bubble.is_open() and not is_equal_approx(board._yaw, turned))
	_click(beside)
	await process_frame
	await process_frame
	assert(not bubble.is_open() and _view() == null and g.active_hero() == hero)
	assert(_end_button().text == "ZUG BEENDEN" and _end_button().get_global_rect() == place)
	board.reset_camera()
	# The first click asks again, and the decks may fold meanwhile.
	await _press_end()
	assert(bubble.is_open())
	hud.hero_decks.toggle.pressed.emit()
	await process_frame
	await process_frame
	var lower := _end_button().get_global_rect()
	assert(not is_equal_approx(lower.position.y, place.position.y))
	bubble.close()
	await process_frame
	await process_frame
	assert(_end_button().get_global_rect() == lower, "the button jumps when the bubble goes")
	hud.hero_decks.toggle.pressed.emit()
	await process_frame
	await process_frame
	assert(_end_button().get_global_rect() == place)


func _drag(from: Vector2, by: Vector2) -> void:
	for at: Vector2 in [from, from + by]:
		if at != from:
			var motion := InputEventMouseMotion.new()
			motion.position = at
			motion.relative = by
			root.push_input(motion, true)
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = at == from
		button.position = at
		root.push_input(button, true)


## The buttons are built anew whenever the HUD is: the question stays and still counts.
func _check_built_anew() -> void:
	var hero := g.active_hero()
	await _press_end()
	var button := _end_button()
	hud.refresh()
	await process_frame
	assert(_end_button() != button and bubble.is_open() and _view() != null and _end_button().text == "TROTZDEM BEENDEN")
	assert(hud._end_actions.get_children().filter(func(n: Node) -> bool: return n is EndTurnBubble.Bubble).size() == 1)
	_read()
	await _press_end()
	hud.banner.finish()
	assert(g.active_hero() != hero and not bubble.is_open())


func _check_actions() -> void:
	await _with({Sym.MOVE: 2})
	var hero := g.active_hero()
	var origin := hero.location
	await _press_end()
	assert(bubble.is_open())
	g.perform(g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == "move").front())
	await process_frame
	assert(not bubble.is_open() and _view() == null and hero.location != origin and _end_button().text == "ZUG BEENDEN")
	# "Rückgängig" is above the bubble: one click takes the move back.
	await _press_end()
	assert(bubble.is_open())
	_click(_undo_button().get_global_rect().get_center())
	await process_frame
	await process_frame
	assert(hero.location == origin and not bubble.is_open() and g.active_hero() == hero)
	_read()
	await _press_end()
	assert(bubble.is_open() and g.active_hero() == hero, "a new question, not the answer to the old one")
	bubble.close()


## The button with the action of the location asks for itself.
func _check_location() -> void:
	var hero := g.active_hero()
	for loc: LocationState in g.locations:
		hero.location = loc.index
		loc.tokens.assign([Sym.CIVILIAN])
		loc.threat = null
		loc.hidden_threat = null
		if g.get_actions().any(func(a: Dictionary) -> bool: return a.kind == "end_turn" and a.use_location):
			break
	g.changed.emit()
	await process_frame
	await process_frame
	var local := _local_button()
	assert(local != null, "no location with an action at the end of the turn")
	var place := local.get_global_rect()
	_click(place.get_center())
	await process_frame
	await process_frame
	assert(bubble.is_open() and _view().get_index() == local.get_index() - 1 and local.get_global_rect() == place)
	assert(local.text.ends_with("\n+ TROTZDEM BEENDEN") and _end_button().text == "ZUG BEENDEN")
	# The other one below it is another question.
	_read()
	await _press_end()
	assert(bubble.is_open() and g.active_hero() == hero and _end_button().text == "TROTZDEM BEENDEN")
	assert(_local_button().text.ends_with("\n+ ZUG BEENDEN") and _view().get_index() == _end_button().get_index() - 1)
	bubble.close()


func _local_button() -> Button:
	for node: Node in hud._end_actions.get_children():
		if node is Button and (node as Button).text.contains("\n"):
			return node
	return null


func _check_nothing_left() -> void:
	var hero := g.active_hero()
	for symbol: String in Sym.ALL:
		hero.tokens[symbol] = 0
	g.changed.emit()
	await process_frame
	await process_frame
	await _press_end()
	hud.banner.finish()
	assert(not bubble.is_open() and g.active_hero() != hero)
	# Without the warning no question either.
	await _with({Sym.MOVE: 1})
	hero = g.active_hero()
	WipSettings.set_enabled(WipSettings.END_WARNING, false)
	await _press_end()
	assert(not bubble.is_open() and g.active_hero() != hero)
	WipSettings.use_defaults()
	await process_frame
