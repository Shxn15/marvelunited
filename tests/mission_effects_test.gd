extends SceneTree
## Real playback with a known hero turn. Check the order of the cues as well
## as what is visible while the rule engine has already resolved the action.

var scene: Node
var game: GameController
var board: BoardView
var hud: Hud
var loc: LocationState
var tile: LocationView
var hits: Array[int] = []
var goals: Array[Node3D] = []
var rescues := 0
var seen := {}


func _initialize() -> void:
	run.call_deferred()


func _settle(target: LocationView) -> void:
	for frame in 900:
		await process_frame
		for fx in hud._root.get_children():
			if seen.has(fx.get_instance_id()):
				continue
			if fx is ComicImpact and fx.kind == ComicImpact.Kind.STRIKE:
				seen[fx.get_instance_id()] = true
				if fx.show_damage:
					assert(fx.origin.is_equal_approx(target.henchman_target()))
					assert(target.threat_card.visible and target._icon.visible and not target._check.visible)
					hits.append(int(target._life.text))
				else:
					assert(fx.radius < 1.82 and fx.radius > 1.40)
			if fx is MissionEffects:
				seen[fx.get_instance_id()] = true
				if fx.card:
					assert(fx.card.visible)
					goals.append(fx.card)
				else:
					assert(fx.flyer)
					rescues += 1
		if not game.waiting:
			break
	assert(not game.waiting and not scene.playback.running)
	await process_frame
	assert(not hud._root.get_children().any(func(n): return n is MissionEffects))


func _check_trace() -> void:
	var dash := board._core
	var card: Node3D = dash.cards.civilian
	var home := card.transform
	var fx := MissionEffects.attach(hud._root,board.camera)
	var tween := fx.complete(card)
	tween.pause()
	var points := PackedVector2Array()
	for p in fx._rim:
		points.append(Vector2(p.x,p.z))
	assert(points.size() == 10 and points[0] == points[-1])
	assert(points[0].x == 0.0 and points[0].y < 0.0)
	assert(fx._trace(points,0.25)[-1].is_equal_approx(Vector2(MissionDashboard.CARD_SIZE.x/2,0)))
	assert(fx._trace(points,0.5)[-1].is_equal_approx(-points[0]))
	assert(fx._trace(points,1.0)[-1].is_equal_approx(points[0]))
	for t in [0.20,MissionEffects.TRACE_END,0.62,MissionEffects.LIFT_START]:
		fx._finish_frame(t)
		assert(card.transform.is_equal_approx(home) and card.visible)
		await process_frame
	fx._finish_frame(0.94)
	assert(card.position.y > home.origin.y and card.visible and card.rotation.y < 0)
	fx._finish_frame(MissionEffects.GONE)
	assert(not card.visible and card.transform.is_equal_approx(home))
	tween.kill()
	fx.queue_free()
	dash.refresh(game)
	assert(card.visible)


func _henchmen() -> void:
	var hero := game.active_hero()
	var puck: Puck = board.hero_pucks[hero.index]
	var home := puck.global_position
	game.missions[2].progress = 3
	loc.threat = ThreatCard.from_dict(game.db.villains.ultron.threats[2])
	game.process()
	var life_size := tile._life.scale
	game.perform({"kind":"threat","symbol":Sym.ATTACK})
	assert(game.waiting and tile._life.text == "4" and loc.threat.remaining_health() == 3)
	await _settle(tile)
	assert(hits == [3] and tile._life.text == "3" and tile._life.scale.is_equal_approx(life_size))
	assert(puck.global_position.is_equal_approx(home))
	# A special with excess damage may only hit the actual remaining lives.
	HeroEffects._hit(game,loc.index,"henchman",5)
	game.process()
	assert(game.waiting and not loc.has_active_threat())
	assert(tile._life.text == "3" and tile.threat_card.visible and tile._icon.visible)
	await _settle(tile)
	assert(hits == [3,2,1,0] and tile._life.text == "0")
	assert(not tile.threat_card.visible and not tile._icon.visible and tile._check.visible)
	assert(puck.global_position.is_equal_approx(home))
	assert(goals == [board._core.cards.threat] and not board._core.cards.threat.visible)
	assert(game.missions_completed == 1 and game.villain_interval == 2)
	# Remote damage does not make the attacker travel to an adjacent location.
	var i: int = game.neighbors(loc.index)[0]
	game.locations[i].threat = ThreatCard.from_dict(game.db.villains.red_skull.threats[4])
	game.process()
	HeroEffects._hit(game,i,"henchman",2)
	game.process()
	assert(scene.playback.events.front().hero == -1)
	await _settle(board.location_views[i])
	assert(hits == [3,2,1,0,5,4] and puck.global_position.is_equal_approx(home))
	assert(board.location_views[i]._life.text == "4")


func _rescues() -> void:
	var dash := board._core
	var homes := tile._tokens.map(func(slot): return slot.position)
	loc.tokens = [Sym.CIVILIAN,Sym.THUG,Sym.CIVILIAN]
	game.missions[0].progress = 7
	game.process()
	game.perform({"kind":"rescue","slot":0})
	assert(dash.slots.civilian[7].material_override.albedo_color == MissionDashboard.PRINT)
	await _settle(tile)
	assert(tile._tokens.map(func(slot): return slot.position) == homes)
	assert(loc.tokens == [Sym.THUG,Sym.CIVILIAN] and rescues == 1)
	assert(dash.slots.civilian[7].material_override.albedo_color == Color.WHITE)
	game.rescue_civilian(loc.index)
	game.process()
	assert(dash.cards.civilian.visible)
	await _settle(tile)
	assert(goals.back() == dash.cards.civilian and not dash.cards.civilian.visible)
	assert(game.missions_completed == 2 and game.can_damage_villain() and rescues == 2)
	loc.tokens = [Sym.CIVILIAN,Sym.THUG]
	game.process()
	game.perform({"kind":"rescue","slot":0})
	assert(game.waiting and scene.playback.events.front().kind == "rescue")
	await _settle(tile)
	assert(rescues == 3 and goals.size() == 2 and game.missions[0].progress == 9)
	assert(not dash.cards.civilian.visible and tile._tokens.map(func(slot): return slot.position) == homes)
	game.missions[1].progress = 8
	game.perform({"kind":"attack_thug","slot":0})
	await _settle(tile)
	assert(goals == [dash.cards.threat,dash.cards.civilian,dash.cards.thug])
	assert(game.missions_completed == 3 and not dash.cards.thug.visible)


func run() -> void:
	Engine.time_scale = 3
	preload("res://tests/base_match.gd").prepare(root)
	root.get_node("ReleaseSession").restart_training = true
	scene = load("res://scenes/main.tscn").instantiate()
	scene.setup_seed = 16
	root.add_child(scene)
	game = scene.game
	board = scene.board
	hud = scene.hud
	hud.banner.finish()
	game.comic_animations = true
	game.perform({"kind":"play","index":0})
	game.turn.pool = {Sym.ATTACK:5,Sym.HEROIC:5}
	loc = game.locations[game.active_hero().location]
	tile = board.location_views[loc.index]
	board._place_pucks(false)
	board.reset_camera()
	board._process(0.5)
	var view := board.camera.global_transform
	await _check_trace()
	await _henchmen()
	await _rescues()
	assert(board.camera.global_transform.is_equal_approx(view))
	# Classic mode and restored games must not replay any comic cues.
	game.comic_animations = false
	loc.threat = ThreatCard.from_dict(game.db.villains.ultron.threats[2])
	loc.tokens = [Sym.CIVILIAN]
	game.process()
	game.perform({"kind":"threat","symbol":Sym.ATTACK})
	# Classic hits queue the punch sound. Wait for playback before the next input.
	assert(game.waiting and scene.playback.events.size() == 1)
	assert(scene.playback.events.front().kind == "punch")
	await _settle(tile)
	assert(not hud._root.get_children().any(func(n): return n is ComicImpact or n is MissionEffects))
	game.perform({"kind":"rescue"})
	assert(not game.waiting and scene.playback.events.is_empty())
	assert(loc.threat.remaining_health() == 3 and loc.tokens.is_empty())
	await create_timer(0.8).timeout
	assert(not hud._root.get_children().any(func(n): return n is ComicImpact or n is MissionEffects))
	scene.queue_free()
	await process_frame
	print("MISSION_EFFECTS_OK · 3 Missionen, Treffer bis 0 LP, Fernangriff, Rettungen und klassischer Modus")
	quit()
