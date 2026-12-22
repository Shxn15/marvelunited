extends SceneTree
## Die normale Szene mit laufenden Tweens statt eines ungebremsten Bot-Spiels.
var scene: Node
var g: GameController
var b: BoardView
var events: Array[Dictionary] = []


func _initialize() -> void:
	run.call_deferred()


## Pulse -> whether the holo table gave this answer since the last check.
var answers := {}


func _answered(kind: int) -> bool:
	var seen: bool = answers.get(kind, false)
	answers.clear()
	return seen


func _finish_animation() -> void:
	for frame in 360:
		for pulse: Vector4 in b._table._pulses:
			answers[int(pulse.w)] = true
		if not g.waiting:
			break
		assert(g.get_actions().is_empty())
		await process_frame
	assert(not g.waiting and not scene.playback.running)
	assert(scene.playback.events.is_empty())


func run() -> void:
	# One animation after the other, the rules wait for each: the behaviour without WIP
	# "Aktionen ohne Wartezeit" (that one is in action_flow_test.gd).
	WipSettings.use_defaults()
	WipSettings.set_enabled(WipSettings.ACTION_FLOW, false)
	preload("res://tests/base_match.gd").prepare(root)
	Engine.time_scale = 15
	scene = load("res://scenes/main.tscn").instantiate()
	scene.setup_seed = 16
	root.add_child(scene)
	g = scene.game
	b = scene.board
	assert(g.waiting and scene.playback.events.front().kind == "reveal")
	# The opening Master Plan already lights the table red on the first frame.
	b._process(0.0)
	assert(b._table.surface.get_shader_parameter("alarm") == 1.0)
	assert(b._table.buildings.get_shader_parameter("alarm") == 1.0)
	var start := g.villain.location
	g.presentation.connect(func(e): events.append(e))
	scene.hud.banner.finish()
	await _finish_animation()
	var kinds := events.map(func(e): return e.kind)
	assert(kinds.front() == "move" and kinds.count("bam") == 1)
	assert(_answered(BoardView.HoloTable.Pulse.WAVE), "the BAM! runs over the table")
	assert(kinds.count("drop") == 6 and kinds.find("bam") < kinds.rfind("drop"))
	assert(g.villain.location == (start+2)%6 and g.phase == GameController.Phase.HERO_PLAY)
	b._process(0.8)
	assert(b._table.surface.get_shader_parameter("alarm") == 0.0)
	assert(b._table.labels.size() == g.locations.size())
	assert(b.villain_puck.position.distance_to(b.location_position(g.villain.location)) < 1)
	for loc in g.locations:
		var v: LocationView = b.location_views[loc.index]
		assert(v.threat_card.visible and v._icon.visible)
		assert(v._icon.position.x < 0 and v._icon.position.z > 0)
		assert(v._tokens.filter(func(t): return t.visible).size() == loc.tokens.size())
		for t in v._tokens:
			assert(is_equal_approx(t.position.y,0.086))
	var dash := b._core
	assert(dash.insert.get_surface_override_material(0).albedo_texture == load(g.villain.dashboard))
	assert(dash.slots.thug.size() == 9 and dash.slots.civilian.size() == 9 and dash.slots.threat.size() == 4)
	var xf := dash.global_transform
	b.inspect_location(BoardView.DASHBOARD)
	b._process(0.5)
	assert(dash.visible and b.zoom_amount() > 0.6)
	b.reset_camera()
	b._process(0.5)
	assert(dash.global_transform == xf)
	scene.hud.banner.finish()

	var h := g.active_hero()
	var loc: LocationState = g.locations[h.location]
	var view: LocationView = b.location_views[h.location]
	g.perform({"kind":"play","index":1})
	g.perform({"kind":"attack_thug"})
	assert(events.back().slot == 1 and events.back().token == Sym.THUG)
	assert(dash.slots.thug[0].material_override.albedo_color == MissionDashboard.PRINT)
	# Die zweite Aktion darf die laufende Animation nicht überholen.
	g.perform({"kind":"rescue"})
	assert(g.missions[0].progress == 0)
	await _finish_animation()
	assert(dash.slots.thug[0].material_override.albedo_color == Color.WHITE)
	b._table.advance(5.0, b.location_views)
	answers.clear()
	g.perform({"kind":"rescue"})
	await _finish_animation()
	assert(_answered(BoardView.HoloTable.Pulse.BEAT), "a rescue lets the sector beat")
	assert(events.back().slot == 0 and events.back().token == Sym.CIVILIAN)
	assert(dash.slots.civilian[0].material_override.albedo_color == Color.WHITE)

	# Den letzten Marker jeder Mission regulär über die Spielsteuerung auslösen.
	# Die Belohnungen richten sich nach dem Abschlusszeitpunkt, nicht nach der Spalte.
	h.tokens.heroic = 4
	h.tokens.attack = 2
	g.missions[2].progress = 3
	for step in 3:
		g.perform({"kind":"threat","symbol":Sym.HEROIC})
		if step < 2:
			assert(not view._stamps[step].visible)
			b._table.advance(5.0, b.location_views)
			answers.clear()
			await _finish_animation()
			assert(_answered(BoardView.HoloTable.Pulse.BEAT) or b._table._pulses.any(
				func(p: Vector4) -> bool: return p.w == BoardView.HoloTable.Pulse.BEAT))
			assert(view._stamps[step].visible and view._icon.visible)
	assert(events.back().token == "threat" and events.back().slot == -1)
	assert(dash.cards.threat.visible and view._icon.visible and view.threat_card.visible)
	b._process(0.0)
	assert(b._table.labels[loc.index].text.ends_with("BEDROHT"))
	await _finish_animation()
	assert(not view._icon.visible and not view.threat_card.visible)
	b._process(0.0)
	assert(b._table.labels[loc.index].text.ends_with("GESICHERT"))
	assert((int(b._table.surface.get_shader_parameter("threats")) & (1 << loc.index)) == 0)
	assert(not dash.cards.threat.visible and g.villain_interval == 2 and not g.can_damage_villain())
	g.missions[1].progress = 8
	g.perform({"kind":"attack_thug"})
	await _finish_animation()
	assert(not dash.cards.thug.visible and g.can_damage_villain())
	var n := events.size()
	loc.tokens = [Sym.THUG,Sym.CIVILIAN]
	g.perform({"kind":"attack_thug"})
	# The strike still plays, but a full mission gets no second transfer.
	assert(events.size() == n + 1 and events.back().kind == "thug_hit")
	assert(g.missions[1].progress == 9)
	await _finish_animation()
	var hands := g.heroes.map(func(hero): return hero.hand.size())
	g.missions[0].progress = 8
	g.perform({"kind":"rescue"})
	await _finish_animation()
	assert(not dash.cards.civilian.visible and g.missions_completed == 3)
	for hero in g.heroes:
		assert(hero.hand.size() == hands[hero.index]+1)
	g.damage_villain(g.villain.health)
	g.process()
	assert(g.game_over and not scene.hud._overlay.visible)
	await _finish_animation()
	assert(g.won and scene.hud._overlay.visible)
	scene.queue_free()
	await process_frame
	print("PLAYBACK_TEST_OK · Schurkenzug, sechs Landungen, drei Markerarten und Missionsabschlüsse")
	quit()
