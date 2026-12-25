extends "res://tests/wip_scene.gd"
## WIP "Auswahl auf dem Tisch": a question whose answers lie on the table is answered there.
## Real clicks on arrows, cards, figures and threats give exactly that answer, a click beside
## them or right at the start gives none, and afterwards nothing is left of it. Switched off,
## the window with the list asks as before.
## godot --headless --path . --script res://tests/table_pick_test.gd

## Opponents and what stands for them on the table.
const CROWDS := {"ultron": "villain", "sinister_six": "six", "apocalypse": "rider", "scarlet_witch_quicksilver": "companion", "nimrod": "companion"}

var stage: ChoiceStage
var table: TablePick
var _chosen: Array = []


func run() -> void:
	root.size = Vector2i(1600, 900)
	WipSettings.use_defaults()
	await _open("ultron", 16)
	await _check_places()
	await _check_buttons()
	await _check_enemies()
	await _check_threats()
	await _check_elsewhere()
	await _check_camera()
	await _check_switch()
	await _stop()
	for villain: String in CROWDS:
		await _open(villain, 16)
		await _check_crowd(villain)
		await _stop()
	print("TABLE_PICK_OK")
	quit(0)


func _open(villain: String, match_seed: int) -> void:
	Fixture.prepare(root)
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.restart_villain = villain
	session.restart_ids = ["iron_man", "hawkeye", "nova"]
	main = load("res://scenes/main.tscn").instantiate()
	main.animate_turns = false
	main.setup_seed = match_seed
	root.add_child(main)
	hud = main.hud
	board = main.board
	g = main.game
	for frame in 3:
		await process_frame
	hud.banner.finish()
	stage = hud.choice_stage
	table = stage.table


func _ask(prompt: String, options: Array, context := {}, kind := "location") -> void:
	g.pending = {}
	_chosen.clear()
	g.ask(prompt, options, func(value: Variant) -> void: _chosen.append(value), g.active_hero(), kind, context)
	g.changed.emit()


func _places(indices: Array) -> Array:
	return indices.map(func(i: int) -> Dictionary: return {"label": g.locations[i].name, "value": i})


## Until clicks count.
func _ready_to_click() -> void:
	await create_timer(TablePick.SETTLE + 0.08).timeout


func _arrow(option: int) -> PickArrow:
	for arrow in table._arrows:
		if arrow.spot.option == option:
			return arrow
	return null


func _at_arrow(option: int) -> Vector2:
	return table.on_screen(_arrow(option)).get_center()


func _on_card(index: int, off := Vector3(-2.0, 0.1, 1.0)) -> Vector2:
	return board.camera.unproject_position(board.location_views[index].position + off)


## Nothing of the question is left on the table.
func _check_gone() -> void:
	assert(not stage.open and not stage._line.visible and not table.open and not board.picks.is_valid())
	assert(table._arrows.is_empty() and table._lifted.is_empty() and not stage._tip.visible)
	for tile: LocationView in board.location_views:
		assert(is_equal_approx(tile.position.y, board.location_position(tile.index).y), "a card is still lifted")
	for pawn: Puck in board.figures():
		assert(is_equal_approx(pawn.position.y, pawn.place().y), "a figure is still lifted")


func _check_places() -> void:
	var hero := g.active_hero()
	var other := (hero.location + 2) % 6
	var third := (hero.location + 3) % 6
	_ask("Wo einen Zivilisten hinzufügen?", _places([hero.location, other, third]), ChoiceSpots.help("+1 Zivilist"))
	assert(stage.open and stage.visible and not hud._decision.visible and table._arrows.size() == 3)
	assert((stage._line.find_child("Asked", true, false) as Label).text == "Wo einen Zivilisten hinzufügen?")
	assert(stage._line.find_child("Source", true, false) == null and _readable("Wo einen Zivilisten hinzufügen?"))
	# Only the arrows say where, not the outlines of a move as well.
	assert(board.location_views.all(func(tile: LocationView) -> bool: return not tile._outline.visible))
	# This click was still meant for what was there before.
	_click(_on_card(other))
	assert(_chosen.is_empty() and stage.open)
	await _ready_to_click()
	for option in 3:
		var box := table.on_screen(_arrow(option))
		var edge := board.camera.unproject_position(board.location_views[_arrow(option).spot.location].position + TablePick.EDGE)
		assert(_arrow(option).visible and box.size.y > 24.0 and box.size.y < 90.0, str(box))
		assert(absf(box.get_center().x - edge.x) < 2.0 and box.get_center().y < edge.y and box.end.y > edge.y - 40.0, "not above its card")
	# Below the mouse: the card comes up with everything on it, and the words stand there.
	var tile: LocationView = board.location_views[hero.location]
	var pawn: Puck = board.hero_pucks[hero.index]
	await _hover(_at_arrow(0))
	await create_timer(0.3).timeout
	assert(table._aim.option == 0 and tile._outline.visible)
	assert(tile.position.y > board.location_position(tile.index).y + 0.1 and pawn.position.y > pawn.place().y + 0.1)
	assert(stage._tip.visible and stage._tip_title.text == g.locations[tile.index].name and stage._tip_text.text == "+1 Zivilist")
	assert(Rect2(Vector2.ZERO, stage.size).encloses(stage._tip.get_rect()))
	# Another one, on the card itself: the first one goes down again.
	await _hover(_on_card(other))
	await create_timer(0.3).timeout
	assert(table._aim.option == 1 and not tile._outline.visible and is_equal_approx(pawn.position.y, pawn.place().y))
	# Beside everything, and on a location that is no answer.
	var fourth := (hero.location + 1) % 6
	for beside: Vector2 in [Vector2(120, 600), _on_card(fourth)]:
		await _hover(beside)
		await process_frame
		assert(table._aim == null and not stage._tip.visible)
		_click(beside)
		assert(_chosen.is_empty() and stage.open)
	# A drag turns the table and answers nothing.
	_drag(_on_card(other), Vector2(60, 0))
	assert(_chosen.is_empty() and stage.open)
	await _hover(_on_card(other))
	_click(_on_card(other))
	assert(_chosen == [other] and g.pending.is_empty())
	_check_gone()
	# Its arrow stabs the table, which blocks nothing; then only the table is left.
	assert(table._leaving.size() == 1 and table._leaving[0].spot.option == 1 and table._leaving[0].struck())
	await create_timer(0.7).timeout
	assert(table._leaving.is_empty() and table.get_child_count() == 0)
	board.reset_camera()
	await create_timer(0.8).timeout


func _drag(from: Vector2, by: Vector2) -> void:
	for step: Array in [[from, true], [from + by, true], [from + by, false]]:
		if step[0] != from:
			var motion := InputEventMouseMotion.new()
			motion.position = step[0]
			motion.relative = by
			root.push_input(motion, true)
			if step[1]:
				continue
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = step[1]
		button.position = step[0]
		root.push_input(button, true)


## Answers without a place stand beside the question; what comes first in the prompt is its name.
func _check_buttons() -> void:
	_ask("Energy Projection · Ziel wählen", _places([1, 4]) + [{"label": "Fertig", "value": -1}])
	var source: Label = stage._line.find_child("Source", true, false)
	assert(source != null and source.text == "Energy Projection" and (stage._line.find_child("Asked", true, false) as Label).text == "Ziel wählen")
	await _ready_to_click()
	assert(table._arrows.size() == 2 and _arrow(0).spot.deed == ChoiceSpots.MOVE)
	var button: Button = stage._line.find_child("Plain2", true, false)
	assert(button.text == "Fertig" and Rect2(Vector2.ZERO, stage.size).encloses(button.get_global_rect()))
	await _hover(button.get_global_rect().get_center())
	await process_frame
	assert(table._aim == null, "the button lies over the table")
	_click(button.get_global_rect().get_center())
	assert(_chosen == [-1])
	_check_gone()
	assert(table._leaving.is_empty())
	# Four of them would be a list again.
	_ask("Liste", _places([1, 4]) + range(4).map(func(i: int) -> Dictionary: return {"label": "Antwort %d" % i, "value": -2 - i}))
	assert(not stage.open and hud._decision.visible and hud._actions_box.get_child_count() == 6)
	g.resolve_choice(0)


## Several answers at one location: the figure or the token itself, never the ground.
func _check_enemies() -> void:
	var hero := g.active_hero()
	var here: LocationState = g.locations[hero.location]
	g.villain.location = here.index
	g.villain_damageable = true
	here.tokens.assign([Sym.CIVILIAN, Sym.THUG])
	board.sync(false)
	board.settle_figures()
	var health := g.villain.health
	HeroEffects._attack(g, hero, here.index, 2)
	g.process()
	g.changed.emit()
	assert(stage.open and table._arrows.size() == 2, str(g.pending.get("options")))
	assert((stage._line.find_child("Asked", true, false) as Label).text == "Wen greifst du an? Noch 2")
	await _ready_to_click()
	assert(table._arrows.all(func(a: PickArrow) -> bool: return a.visible and a.spot.deed == ChoiceSpots.HARM))
	_click(_on_card(here.index, Vector3(-2.9, 0.1, 2.6)))
	assert(g.villain.health == health and here.count(Sym.THUG) == 1 and stage.open, "the ground is no answer")
	var body := board.camera.unproject_position(board.villain_puck.position + Vector3.UP * 0.8)
	await _hover(body)
	await process_frame
	assert(table._aim != null and table._aim.target == ChoiceSpots.VILLAIN and stage._tip_title.text == g.villain.name)
	_click(body)
	assert(g.villain.health == health - 1)
	# The second attack asks anew, with arrows of its own.
	assert(stage.open and table._arrows.size() == 2 and (stage._line.find_child("Asked", true, false) as Label).text == "Wen greifst du an?")
	await _ready_to_click()
	_click(_at_arrow(0))
	assert(here.count(Sym.THUG) == 0 and here.count(Sym.CIVILIAN) == 1 and g.pending.is_empty())
	_check_gone()
	await create_timer(0.7).timeout


## A threat is the card itself, and it can be read large while the mouse is on it.
func _check_threats() -> void:
	var options: Array = preload("res://scripts/core/expansion_location_effects.gd")._threats(g)
	assert(options.size() >= 2)
	_ask("Welche Bedrohung sofort beseitigen?", options, ChoiceSpots.help("Sofort beseitigen"))
	assert(stage.open and table._arrows.size() == options.size() and table._arrows.all(func(a: PickArrow) -> bool: return a.spot.target == ChoiceSpots.THREAT))
	await _ready_to_click()
	var index: int = options[1].value
	var card := _on_card(index, Vector3(-1.6, 0.1, LocationView.THREAT_Z + 1.0))
	await _hover(card)
	await create_timer(0.65).timeout
	assert(table._aim.option == 1 and stage._tip_text.text == "Sofort beseitigen")
	assert(hud._threat_preview.visible and hud._threat_preview.title.text == g.locations[index].threat.name)
	assert(not stage._tip.get_global_rect().intersects(hud._threat_preview.get_global_rect()), "one covers the other")
	await _hover(Vector2(120, 600))
	await process_frame
	assert(table._aim == null and not hud._threat_preview.visible)
	await _hover(card)
	_click(card)
	assert(_chosen == [index])
	_check_gone()
	assert(not hud._threat_preview.visible)
	await create_timer(0.7).timeout


## A phone answers, or a replay is on: the arrow of the answer stabs as well.
func _check_elsewhere() -> void:
	_ask("Wohin?", _places([0, 2, 4]))
	await _ready_to_click()
	g.resolve_choice(2)
	assert(_chosen == [4])
	_check_gone()
	assert(table._leaving.size() == 1 and table._leaving[0].spot.option == 2)
	await create_timer(0.7).timeout
	g.spectator = true
	_ask("Wohin?", _places([0, 2, 4]))
	assert(stage.open and table._arrows.size() == 3)
	await _ready_to_click()
	await _hover(_at_arrow(1))
	_click(_at_arrow(1))
	assert(table._aim == null and _chosen.is_empty() and stage.open, "who only watches answers nothing")
	g.spectator = false
	g.resolve_choice(0)
	_check_gone()
	await create_timer(0.7).timeout


## The arrows stay on their things while the table is turned, moved and seen from near by.
func _check_camera() -> void:
	_ask("Wohin?", _places([0, 1, 2, 3, 4, 5]))
	for look in 3:
		if look == 1:
			board._yaw += 0.5
			board._target_distance = 9.0
		elif look == 2:
			board.inspect_location(3)
		await create_timer(0.6).timeout
		for option in 6:
			var arrow := _arrow(option)
			var tip := board.camera.unproject_position(arrow.position)
			if not Rect2(Vector2(40, 90), Vector2(1500, 780)).has_point(tip):
				continue
			var box := table.on_screen(arrow)
			assert(absf(box.get_center().x - tip.x) < box.size.x * 0.2 and tip.y > box.get_center().y, "%d: %s %s" % [look, box, tip])
			assert(table.at(box.get_center()) == arrow.spot)
	g.resolve_choice(0)
	board.reset_camera()
	await create_timer(0.8).timeout


func _check_switch() -> void:
	WipSettings.set_enabled(WipSettings.TABLE_PICK, false)
	_ask("Wohin?", _places([0, 2, 4]))
	assert(not stage.open and hud._decision.visible and hud._actions_box.get_child_count() == 3 and not board.picks.is_valid())
	assert(board.location_views[2]._outline.visible, "outlines as before")
	# Switched on while it waits, and off again.
	WipSettings.set_enabled(WipSettings.TABLE_PICK, true)
	hud.refresh()
	assert(stage.open and not hud._decision.visible and not board.location_views[2]._outline.visible)
	WipSettings.set_enabled(WipSettings.TABLE_PICK, false)
	hud.refresh()
	_check_gone()
	assert(hud._decision.visible and board.location_views[2]._outline.visible)
	_click(_on_card(2))
	assert(_chosen == [2])
	WipSettings.use_defaults()
	await process_frame


## Two arrows never cover each other, and the words beside one cover no other.
func _check_room(arrow: PickArrow, villain: String) -> void:
	table._point_at(arrow.spot)
	stage._place_tip()
	var box := table.on_screen(arrow)
	for other in table._arrows:
		if other == arrow:
			continue
		var there := table.on_screen(other)
		var off := (there.get_center() - box.get_center()).abs()
		assert(maxf(off.x, off.y) > box.size.x * 0.6, "%s: %s on %s" % [villain, arrow.spot.title, other.spot.title])
		assert(not stage._tip.get_rect().intersects(there), "%s: the words for %s cover %s" % [villain, arrow.spot.title, other.spot.title])
	table._point_at(null)


## Every enemy at every other location at once (a remote attack): each has an arrow over it,
## and each arrow is an answer of its own, however close they stand.
func _check_crowd(villain: String) -> void:
	while not g.pending.is_empty():
		g.resolve_choice(0)
	var plain := g.active_hero().hand.find_custom(func(c: HeroCard) -> bool: return not c.has_special())
	g.perform({"kind": "play", "index": maxi(0, plain)})
	while not g.pending.is_empty():
		g.resolve_choice(0)
	assert(g.phase == GameController.Phase.HERO_ACTIONS, "%s: %d" % [villain, g.phase])
	g.active_hero().tokens[Sym.ATTACK] = 9
	g.turn["astral_projection"] = true
	g.villain_damageable = true
	for member: SixEncounter.Member in (g.six.members.values() if g.six else []):
		member.covered.fill(true)
	for loc: LocationState in g.locations:
		loc.tokens.assign([Sym.CIVILIAN, Sym.THUG, Sym.THUG])
	board.sync(false)
	board.settle_figures()
	g.changed.emit()
	var kinds := {}
	var answers := 0
	while answers < 12:
		var reach := g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == "remote_action" and a.symbol == Sym.ATTACK)
		if reach.is_empty():
			break
		g.perform(reach[0])
		assert(stage.open and table._arrows.size() == g.pending.options.size(), villain)
		table._process(1.0)
		for arrow in table._arrows:
			assert(arrow.visible, "%s: no arrow at %s" % [villain, arrow.spot.target])
			assert(table.at(table.on_screen(arrow).get_center()) == arrow.spot, "%s: %s behind another" % [villain, arrow.spot.title])
			kinds[arrow.spot.target.get_slice("/", 0)] = true
			_check_room(arrow, villain)
		await process_frame
		hud.banner.finish()
		# The figures first, they are fewer.
		var figures := table._arrows.filter(func(a: PickArrow) -> bool: return a.spot.is_figure())
		var arrow: PickArrow = (figures if not figures.is_empty() else table._arrows).back()
		var answer := arrow.spot.option
		var turns := g.journal.size()
		# As if time had passed: neither right after the question nor a double click.
		table._age = 1.0
		board._clicks._spot_free_at = 0
		_click(table.on_screen(arrow).get_center())
		assert(g.journal.size() == turns + 1 and g.journal[turns].choice == answer, villain)
		answers += 1
		while not g.pending.is_empty():
			g.resolve_choice(0)
		if g.game_over:
			break
	assert(answers >= 3 and kinds.has(CROWDS[villain]) and kinds.has(Sym.THUG), "%s: %d answers, %s" % [villain, answers, kinds.keys()])
