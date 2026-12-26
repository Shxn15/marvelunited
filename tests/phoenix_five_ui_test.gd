extends SceneTree
## Phoenix Five in the real scene: the campaign card and screen, blocked heroes, the
## start of a match, the stacked dashboard, a trained pair on the mission card, the
## printed Phoenix Force card and the way back to the campaign after a win.
const COLOSSUS := "colossus_phoenix"
var scene: Node
var g: GameController


func _initialize() -> void:
	_run.call_deferred()


func _settle() -> void:
	for frame in 900:
		await process_frame
		if scene.hud.banner.visible:
			scene.hud.banner.finish()
		if g.waiting:
			scene.playback.skipping = true
		elif not g.pending.is_empty():
			g.resolve_choice(0)
		elif not scene.playback.running and not g.flow_open:
			return
	assert(false, "Wiedergabe hängt")


func _run() -> void:
	Engine.time_scale = 6.0
	root.size = Vector2i(1600, 900)
	var session := root.get_node("ReleaseSession") as ReleaseSessionService
	session.next_phoenix = {"defeated": ["namor_phoenix", "emma_frost_phoenix"], "team": ["storm", "hulk"]}
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	scene.setup_seed = 88
	var menu: Node = scene._selection
	var main_menu: Control = menu.get_node("MainMenu")
	main_menu._campaigns()
	await process_frame
	var campaigns: Control = main_menu.get_node("CampaignScreen")
	assert(campaigns._row.get_child_count() == 6)
	campaigns.find_child("CyclopsPhoenixStart", true, false).pressed.emit()
	await process_frame
	var screen: Control = menu.get_node("PhoenixMenu")
	assert(screen.candidates == [COLOSSUS, "cyclops_phoenix", "magik_phoenix"] and screen.team == ["storm", "hulk"])
	assert(not screen.begin.disabled)
	# The hero selection leaves out the heroes who are still on the other side.
	screen.find_child("Team", true, false).pressed.emit()
	await process_frame
	assert(menu._mode == "phoenix")
	for id in ["colossus", "cyclops", "cyclops_first_class"]:
		assert(not menu.list_of("hero").has(id) and not menu.screen.band.ids.has(id), id)
		menu._toggle(id)
		menu.pick(id)
		assert(not menu._selected.has(id), id)
	assert(preload("res://scripts/view/menu/menu_flow.gd").return_team(menu))
	await process_frame
	screen = menu.get_node("PhoenixMenu")
	screen.select(COLOSSUS)
	screen.begin.pressed.emit()
	for frame in 20:
		await process_frame
		if scene.game != null:
			break
	g = scene.game
	assert(g.villain.id == COLOSSUS and g.villain.max_health == 6 and PhoenixCampaign.battle(g) == 3)
	await _settle()
	var dash: MissionDashboard = scene.board._core
	assert(dash.get_script() == load("res://scripts/view/phoenix/dashboard.gd"))
	assert(dash.health.text == "6" and dash.cards.has("train_hope") and dash.slots.train_hope.size() == 3)
	for loc: LocationState in g.locations:
		if loc.threat.art.is_empty() and loc.has_active_threat():
			assert(is_instance_valid(scene.board.location_views[loc.index].threat_card))
	# One trained pair, played back on the board.
	g.phase = GameController.Phase.HERO_ACTIONS
	g.turn = {"pool": {Sym.MOVE: 1, Sym.ATTACK: 1, Sym.HEROIC: 0, Sym.WILD: 0}, "spent": {}, "pool_spent": {},
		"card": g.active_hero().hand[0], "special_used": true}
	g.changed.emit()
	await process_frame
	var offers := g.get_actions().filter(func(a: Dictionary) -> bool: return a.kind == "train_hope")
	assert(offers.size() == 1)
	g.perform(offers[0])
	await _settle()
	var pair: MeshInstance3D = dash.slots.train_hope[0]
	assert(pair.material_override.albedo_color == Color.WHITE)
	assert(pair.get_meta("partner").material_override.albedo_color == Color.WHITE)
	assert(dash.slots.train_hope[1].get_meta("partner").material_override.albedo_color == MissionDashboard.PRINT)
	# After a win the campaign goes on; the end screen offers the next battle.
	# The progress is only read here, never written over a player's own.
	for connection: Dictionary in g.game_ended.get_connections():
		g.game_ended.disconnect(connection.callable)
	g._win("Test")
	var next := PhoenixCampaign.checkpoint(g)
	assert(next.defeated == ["namor_phoenix", "emma_frost_phoenix", COLOSSUS])
	scene.hud._overlay.present(g)
	for frame in 3:
		await process_frame
	assert("NÄCHSTER KAMPF" in scene.hud._overlay.next_button.text)
	scene.queue_free()
	await process_frame
	print("PHOENIX_FIVE_UI_OK")
	quit()
