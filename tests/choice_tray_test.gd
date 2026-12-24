extends "res://tests/wip_scene.gd"
## WIP "Helden als Porträts" and "Symbole anklicken": a question about heroes, symbols or
## tokens is answered with pictures above the hand. Real clicks on a portrait, on the figure of
## the hero on the table, on a symbol and on "Fertig" give exactly that answer. Portrait and
## figure light up together, the hand makes room and comes back, and nothing is left afterwards.
## Switched off, the window with the list asks as before.
## godot --headless --path . --script res://tests/choice_tray_test.gd

const TEAM := ["captain_america", "spider_man_2099", "scarlet_witch", "hulk"]

var stage: ChoiceStage
var tray: ChoiceTray
var table: TablePick
var _chosen: Array = []


func run() -> void:
	root.size = Vector2i(1600, 900)
	WipSettings.use_defaults()
	await _open(TEAM)
	await _check_heroes()
	await _check_figure()
	await _check_harm()
	await _check_after_discard()
	await _check_symbols()
	await _check_free_table()
	await _check_elsewhere()
	await _check_switches()
	await _stop()
	await _open(["iron_man", "hawkeye", "nova"], true)
	_check_shared_hand()
	await _stop()
	print("CHOICE_TRAY_OK")
	quit(0)


func _open(team: Array, solo := false) -> void:
	Fixture.prepare(root)
	var session: ReleaseSessionService = root.get_node("ReleaseSession")
	session.restart_villain = "ultron"
	session.restart_ids = team.duplicate()
	session.restart_solo = solo
	main = load("res://scenes/main.tscn").instantiate()
	main.animate_turns = false
	main.setup_seed = 16
	root.add_child(main)
	hud = main.hud
	board = main.board
	g = main.game
	for frame in 3:
		await process_frame
	hud.banner.finish()
	stage = hud.choice_stage
	tray = stage.tray
	table = stage.table


func _ask(prompt: String, options: Array, kind: String, context := {}) -> void:
	g.pending = {}
	_chosen.clear()
	g.ask(prompt, options, func(value: Variant) -> void: _chosen.append(value), g.active_hero(), kind, context)
	g.changed.emit()


func _heroes(extra := "") -> Array:
	return g.heroes.map(func(h: HeroState) -> Dictionary: return {"label": h.name + extra, "value": h})


func _button(option: int) -> Button:
	return tray._answers.get(option)


func _middle(option: int) -> Vector2:
	return _button(option).get_global_rect().get_center()


func _text(option: int, node: String) -> String:
	var label: Label = _button(option).find_child(node, true, false)
	return label.text if label != null else ""


func _glows(option: int) -> bool:
	return (_button(option).get_node("Glow") as Control).modulate.a > 0.9


## Until the pictures lie still and clicks on the table count.
func _settled() -> void:
	await create_timer(0.55).timeout


func _check_gone() -> void:
	assert(not stage.open and not stage._line.visible and not tray.filled() and not table.open and not board.picks.is_valid())
	assert(not stage._tip.visible and hud.hand_view.low == 0.0)


## The question, the pictures and the hand lie below each other, all of it on the screen.
func _check_places(count: int) -> void:
	assert(tray._answers.size() == count and not hud._decision.visible)
	var screen := Rect2(Vector2.ZERO, stage.size)
	var line := Rect2(stage._line.position, stage._line.size * stage._line.scale)
	assert(screen.encloses(line) and line.end.y <= tray.position.y, str(line))
	var last := -INF
	for option: int in tray._answers:
		var box := _button(option).get_global_rect()
		assert(screen.encloses(box) and box.position.x > last and box.end.y <= hud.hand_view.top_edge(), "%s of %d" % [box, option])
		last = box.end.x
		var plate: Control = _button(option).get_node("Plate")
		assert(box.grow(1.0).encloses(plate.get_global_rect()), "the words are wider than the place: %s" % _text(option, "Title"))
		assert(_readable(_text(option, "Title") + " " + _text(option, "Note")))
	assert(absf(tray.position.x + tray.size.x * 0.5 - stage.size.x * 0.5) < 1.0)
	assert(hud.hand_view.top_edge() - tray.position.y - tray.size.y < 8.0, "far away from the hand")


func _check_heroes() -> void:
	g.heroes[2].hand.clear()
	g.heroes[1].hand.resize(1)
	var card: CardView = hud.hand_view._cards[1]
	await create_timer(0.4).timeout
	var rest := card.position.y
	_ask("Goddess of Weather · Welchen Helden versetzen?", _heroes() + [{"label": "Fertig", "value": null}], "hero", ChoiceSpots.move())
	await _settled()
	_check_places(4)
	assert(_text(0, "Title") == "Captain America" and _text(1, "Cards") == "1 Karte" and _text(2, "Cards") == "keine Karten")
	assert(_text(0, "Cards") == "%d Karten" % g.heroes[0].hand.size() and _text(0, "Note").is_empty())
	# The hand has gone down for it, but not away.
	assert(absf(card.position.y - rest - ChoiceTray.HAND_FOR_HEROES) < 0.5, "%s after %s" % [card.position.y, rest])
	# A portrait below the mouse lights up its figure on the table, without words there.
	assert(table._arrows.size() == 4 and table._arrows.all(func(a: PickArrow) -> bool: return a.visible and a.spot.deed == ChoiceSpots.MOVE))
	await _hover(_middle(1))
	await create_timer(0.2).timeout
	assert(table._aim != null and table._aim.option == 1 and _glows(1) and not _glows(0) and not stage._tip.visible)
	await _hover(_middle(3))
	await create_timer(0.2).timeout
	assert(table._aim.option == 3 and _glows(3) and not _glows(1))
	await _hover(Vector2(120, 600))
	await create_timer(0.2).timeout
	assert(table._aim == null and not _glows(3))
	_click(_middle(2))
	assert(_chosen == [g.heroes[2]] and g.pending.is_empty())
	_check_gone()
	assert(table._leaving.size() == 1, "the arrow of the answer stabs the table")
	await create_timer(0.6).timeout
	assert(tray.get_child_count() == 0 and absf(card.position.y - rest) < 0.5)


## The figure on the table is the same answer.
func _check_figure() -> void:
	_ask("Welcher Held zieht 1 Karte?", _heroes(), "hero")
	await _settled()
	var pawn: Puck = board.hero_pucks[3]
	var body := board.camera.unproject_position(pawn.position + Vector3.UP * 0.7)
	await _hover(body)
	await create_timer(0.2).timeout
	assert(table._aim.option == 3 and _glows(3) and stage._tip.visible and stage._tip_title.text == "Hulk")
	_click(body)
	assert(_chosen == [g.heroes[3]])
	_check_gone()
	await create_timer(0.7).timeout
	_ask("Mit wem Aktionsmarker tauschen?", _heroes() + [{"label": "Nicht tauschen", "value": null}], "hero")
	await _settled()
	_click((stage._line.find_child("Plain4", true, false) as Button).get_global_rect().get_center())
	assert(_chosen == [null])
	_check_gone()


func _check_harm() -> void:
	_ask("Kraven · Helden mit Krisen wählen", _heroes(" · 2 Schaden"), "hero", ChoiceSpots.harm().merged({"question": "Wer erleidet Schaden für seine Krisen?"}))
	await _settled()
	_check_places(4)
	assert(_text(0, "Note") == "2 Schaden" and table._arrows[0].spot.deed == ChoiceSpots.HARM)
	assert((stage._line.find_child("Asked", true, false) as Label).text == "Wer erleidet Schaden für seine Krisen?")
	assert((_button(0).get_child(1) as HudSkin.Portrait).frame == HudSkin.art("portrait_frame_ruby"))
	_click(_middle(0))
	assert(_chosen == [g.heroes[0]])
	# A crisis token keeps its own stage.
	_ask("Wer erhält einen Krisenmarker?", _heroes(), "hero", ChoiceSpots.harm().merged({"crisis": 1}))
	assert(hud.crisis_stage.open and not stage.open and not tray.filled())
	g.resolve_choice(0)
	await create_timer(0.6).timeout


## The hand stands high while a card is discarded; the pictures of the next question lie where
## it goes from there.
func _check_after_discard() -> void:
	g.pending = {}
	HeroDamage._discard_for_damage(g, g.heroes[0])
	g.changed.emit()
	assert(hud.hand_view.danger and not stage.open)
	await _settled()
	_ask("Wer erleidet 1 Schaden?", _heroes(), "hero", ChoiceSpots.harm())
	assert(not hud.hand_view.danger)
	_check_places(4)
	g.resolve_choice(0)
	await create_timer(0.6).timeout


func _check_symbols() -> void:
	var options := [{"label": "1 Karte ziehen", "value": "", "picture": ChoiceSpots.CARD}]
	for symbol: String in Sym.ALL:
		options.append({"label": Sym.label(symbol) + "-Marker nehmen", "value": symbol})
	_ask("Baxter Building · Karte oder Marker?", options, "option")
	await _settled()
	_check_places(5)
	assert(_text(1, "Title") == "Bewegung" and _text(1, "Note").is_empty() and _text(0, "Title") == "1 Karte ziehen")
	# All tiles are alike, and the hand still shows its symbols.
	var sizes := tray._answers.values().map(func(b: Button) -> Vector2: return (b.get_node("Plate") as Control).size)
	assert(sizes.count(sizes[0]) == 5 and hud.hand_view.low == ChoiceTray.HAND_FOR_SYMBOLS)
	await _hover(_middle(2))
	await create_timer(0.2).timeout
	assert(_glows(2))
	_click(_middle(2))
	assert(_chosen == [Sym.ATTACK])
	_check_gone()
	_ask("Marker verschieben · noch 2 möglich", [{"label": "Markierten Zivilisten verschieben", "value": "marked"},
		{"label": "Zivilist verschieben", "value": Sym.CIVILIAN}, {"label": "Doombot verschieben", "value": Sym.DOOMBOT}, {"label": "Fertig", "value": ""}], "token")
	await _settled()
	_check_places(3)
	assert(_text(0, "Title") == "Markiert" and _text(2, "Title") == "Doombot")
	_click((stage._line.find_child("Plain3", true, false) as Button).get_global_rect().get_center())
	assert(_chosen == [""])
	_check_gone()


## A question about symbols leaves the table alone: it can be turned, and nothing on it answers.
func _check_free_table() -> void:
	_ask("Welchen Aktionsmarker erhalten?", [{"label": "Bewegung", "value": Sym.MOVE}, {"label": "Angriff", "value": Sym.ATTACK}], "token")
	await _settled()
	assert(stage.open and not table.open and not board.picks.is_valid())
	var spot := board.camera.unproject_position(board.location_views[1].position + Vector3(-1.6, 0.1, 1.0))
	await _hover(spot)
	_click(spot)
	assert(_chosen.is_empty() and stage.open and not stage._tip.visible)
	var turned := board._yaw
	for step: Array in [[spot, true], [spot + Vector2(90, 0), false]]:
		if not step[1]:
			var motion := InputEventMouseMotion.new()
			motion.position = step[0]
			motion.relative = Vector2(90, 0)
			root.push_input(motion, true)
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = step[1]
		button.position = step[0]
		root.push_input(button, true)
	assert(not is_equal_approx(board._yaw, turned) and _chosen.is_empty() and stage.open)
	g.resolve_choice(0)
	_check_gone()
	board.reset_camera()
	await create_timer(0.8).timeout


func _check_elsewhere() -> void:
	# A phone answers: the picture of the answer lights up once more, then all is gone.
	_ask("Welcher Held zieht 1 Karte?", _heroes(), "hero")
	await _settled()
	var third := _button(2)
	g.resolve_choice(2)
	assert(_chosen == [g.heroes[2]] and third.visible and third.modulate.r > 1.0)
	_check_gone()
	await create_timer(0.6).timeout
	assert(tray.get_child_count() == 0)
	# Who only watches a replay sees the pictures and cannot click them.
	g.spectator = true
	_ask("Welcher Held zieht 1 Karte?", _heroes(), "hero")
	await _settled()
	_click(_middle(1))
	assert(_chosen.is_empty() and stage.open)
	g.spectator = false
	g.resolve_choice(0)
	await create_timer(0.6).timeout


func _check_switches() -> void:
	WipSettings.set_enabled(WipSettings.HERO_PICK, false)
	_ask("Welcher Held zieht 1 Karte?", _heroes(), "hero")
	assert(not stage.open and hud._decision.visible and hud._actions_box.get_child_count() == 4 and not board.picks.is_valid())
	# Switched on while the question waits, first without the table, then with it.
	WipSettings.set_enabled(WipSettings.TABLE_PICK, false)
	WipSettings.set_enabled(WipSettings.HERO_PICK, true)
	hud.refresh()
	assert(stage.open and tray.filled() and not table.open and not hud._decision.visible)
	WipSettings.set_enabled(WipSettings.TABLE_PICK, true)
	hud.refresh()
	assert(stage.open and tray.filled() and table._arrows.size() == 4)
	g.resolve_choice(1)
	assert(_chosen == [g.heroes[1]])
	WipSettings.set_enabled(WipSettings.SYMBOL_PICK, false)
	_ask("Welchen Aktionsmarker erhalten?", [{"label": "Bewegung", "value": Sym.MOVE}, {"label": "Angriff", "value": Sym.ATTACK}], "token")
	assert(not stage.open and hud._decision.visible)
	WipSettings.use_defaults()
	hud.refresh()
	assert(stage.open and tray.filled() and not hud._decision.visible)
	g.resolve_choice(0)
	_check_gone()
	await process_frame


## In the solo mode all heroes hold the same cards; their number tells nothing.
func _check_shared_hand() -> void:
	assert(g.solo_mode())
	_ask("Wer erleidet 1 Schaden?", _heroes(), "hero", ChoiceSpots.harm())
	assert(tray._answers.size() == 3 and _text(0, "Cards").is_empty() and _text(0, "Title") == "Iron Man")
	g.resolve_choice(0)
