extends SceneTree
## Drive the real selection, HUD, presentation queue and hand, including fast-forward.
var scene
var g: GameController


func _initialize() -> void:
	_run.call_deferred()


func _settle(skip := true) -> void:
	for frame in 1300:
		await process_frame
		if scene.hud.banner.visible:
			scene.hud.banner.finish()
		if g.waiting:
			if skip:
				scene.playback.skipping = true
		elif not g.pending.is_empty():
			g.resolve_choice(0)
		elif not g.flow_open:
			assert(not scene.playback.running)
			return
	assert(false, "Wiedergabe hängt")


func _start(id: String) -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	scene.setup_seed = 88
	var menu = scene._selection
	assert(not menu._foe_ids.has("sinister_six"))
	for member in menu._db.villains.sinister_six.members:
		assert(menu._foe_ids.has(member.id))
	menu._set_count(2)
	menu._selected.assign(["iron_man","black_widow"])
	menu._show_foe_page()
	var button: Button = menu._foe_page.get_node("SinisterSix")
	button.pressed.emit()
	assert(menu._villain == "sinister_six" and not menu._play.disabled)
	if id != "sinister_six":
		menu._choose_villain(id)
	menu._launch()
	for frame in 10:
		await process_frame
		if scene.game != null:
			break
	g = scene.game
	assert(g.villain.id == id)
	await _settle()


func _run() -> void:
	Engine.time_scale = 6.0
	root.size = Vector2i(1600, 900)
	await _start("sinister_six")
	var ui = scene.hud.six_view
	var dash = scene.board._core
	assert(ui.rows.size() == 6 and scene.board.six_pucks.size() == 6)
	assert(dash.sectors.size() == 6 and dash.slots.size() == 6)
	assert(dash.get_node("DieCut").mesh.get_surface_count() == 2)
	ui.inspect.button_pressed = true
	await process_frame
	assert(ui.reader.visible and ui.reader.model.sectors.size() == 6 and ui.reader.model.cards.is_empty())
	assert(ui.reader.get_global_rect().position.x > 0 and ui.reader.get_global_rect().end.y < 900)
	ui.rows.sandman.row.pressed.emit()
	assert(ui.reader.index == 3)
	ui.reader._cycle(1)
	assert(ui.reader.index == 4)
	ui.reader.focus_sector(-2)
	assert(ui.reader.index == -2)
	ui.help.button_pressed = true
	assert(not ui.reader.visible)
	await process_frame
	assert(ui.detail.visible and ui.detail.get_global_rect().end.x <= 1600)
	assert(ui.description.get_minimum_size().y <= 343)
	ui.help.button_pressed = false
	for member in g.six.members.values():
		ui.rows[member.id].row.mouse_entered.emit()
		await process_frame
		assert(ui.detail.visible and ui.face.texture != null and ui.current == member.id)
		assert(ui.description.get_minimum_size().y <= 94)
		ui.rows[member.id].row.mouse_exited.emit()
		assert(not ui.detail.visible)
	await _hand()
	var many := []
	for i in 18:
		many.append({"kind":"weak_spot","id":"mysterio","symbol":Sym.HEROIC,"label":"Test"})
	scene.hud.dock.show_choices(many,Sym.WILD)
	await process_frame
	await process_frame
	assert(scene.hud.dock._scroll.get_v_scroll_bar().visible)
	scene.hud.dock.clear_choices()
	g.villain.deck.cards.push_front(MasterPlanCard.from_dict(g.db.villains.sinister_six.master_plan[0]))
	var old := {}
	for member in g.six.members.values():
		old[member.id] = member.location
	g._add_steps([g._villain_turn, g._start_hero_turn])
	g.process()
	await _settle()
	for member in g.six.members.values():
		assert(member.location == (old[member.id]+1)%6)
	assert(not g.game_over and g.six.acting.is_empty())
	if g.phase == GameController.Phase.HERO_PLAY:
		g.perform({"kind":"play","index":0})
		await _settle()
	var m: SixEncounter.Member = g.six.members.doctor_octopus
	g.active_hero().location = m.location
	g.turn.pool[Sym.WILD] = 12
	g.turn.special_used = true
	g.changed.emit()
	for symbol in m.symbols:
		var action := g.get_actions().filter(func(a): return a.get("id") == m.id and a.symbol == symbol)
		assert(action.size() == 1 and action[0].kind == "weak_spot")
		g.perform(action[0])
		await _settle(false)
	assert(m.vulnerable() and not dash.cards[m.id].visible)
	for i in m.health:
		g.perform({"kind":"six_attack","symbol":Sym.ATTACK,"id":m.id})
		await _settle(i == 0)
	assert(m.health == 0 and g.villain.health == 5)
	assert(scene.board.six_pucks[m.id].global_position.distance_to(dash.target(m.id)) < 0.1)
	assert(ui.rows[m.id].status.text == "BESIEGT")
	await _close()
	await _start("doctor_octopus")
	assert(not g.six and scene.hud.six_view == null)
	var n := g.locations.size()
	g._add_steps([g.add_crisis.bind(g.locations[0],3)])
	g.process()
	await _settle()
	assert(g.locations.size() == n-1 and scene.board.location_views.size() == n-1)
	await _hand()
	await _close()
	await _start("mysterio")
	assert(g.locations.any(func(l): return l.hidden_threat != null))
	await _close()
	print("SINISTER_SIX_UI_OK")
	quit()


func _hand() -> void:
	var cv: CardView = scene.hud.hand_view._cards[0]
	cv.mouse_entered.emit()
	await process_frame
	assert(cv._shine.visible and cv._shine.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(cv._shine.material.shader.resource_path.ends_with("hand_foil.gdshader"))
	cv.mouse_exited.emit()
	assert(not cv._shine.visible and not cv.hovering)


func _close() -> void:
	scene.queue_free()
	await process_frame
	await process_frame
