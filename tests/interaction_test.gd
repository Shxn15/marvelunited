extends SceneTree
## Simuliert Mausereignisse über den Viewport, einschließlich GUI-Priorität.
## godot --headless --script res://tests/interaction_test.gd

var main: Node
var b: BoardView
var hud: Hud
var g: GameController
var last_pos := Vector2.ZERO


func _initialize() -> void:
	run.call_deferred()


func _motion(pos: Vector2, held := false) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.relative = pos - last_pos
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	last_pos = pos
	root.push_input(mm,true)


func _button(pos: Vector2, held: bool) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = held
	mb.position = pos
	mb.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(mb,true)


func _click(pos: Vector2) -> void:
	_motion(pos)
	_button(pos,true)
	_button(pos,false)


func _screen(world: Vector3) -> Vector2:
	var pixel := b.camera.unproject_position(world)
	assert(b.world_point(pixel,world.y).distance_to(world) < 0.0002)
	return pixel


func _place() -> void:
	b._place_pucks(false)
	b._process(0.5)


func _check_top_bar() -> void:
	var bar := hud.story_bar
	var history_size := g.storyline.size()
	var distance := b._target_distance
	for i in 7:
		g.storyline.append(g.storyline.back())
	hud._refresh_villain()
	assert(bar.cards.get_child_count() == 6 and bar.cards.get_child(0).number == 3)
	_click(bar._prev.get_global_rect().get_center())
	assert(bar.cards.get_child(0).number == 2)
	var wheel := InputEventMouseButton.new()
	wheel.position = bar.cards.get_global_rect().get_center()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	_motion(wheel.position)
	root.push_input(wheel,true)
	wheel.pressed = false
	root.push_input(wheel,true)
	assert(bar.cards.get_child(0).number == 1 and b._target_distance == distance)
	_click(bar._next.get_global_rect().get_center())
	assert(bar.cards.get_child(0).number == 2)
	g.storyline.resize(history_size)
	hud._refresh_villain()
	_click(bar.log_button.get_global_rect().get_center())
	assert(hud._log_panel.visible)
	_click(bar.log_button.get_global_rect().get_center())
	assert(not hud._log_panel.visible)
	_click(bar.settings.get_global_rect().get_center())
	assert(is_instance_valid(hud.pause_menu) and hud.pause_menu.visible)
	hud.pause_menu.queue_free()


func run() -> void:
	preload("res://tests/base_match.gd").prepare(root)
	main = load("res://scenes/main.tscn").instantiate()
	main.animate_turns = false
	main.setup_seed = 16  # Doppel-Joker auf der Hand, kein Virus am Startort.
	root.add_child(main)
	b = main.board
	hud = main.hud
	g = main.game
	await process_frame
	await process_frame
	assert(hud.banner.visible and hud.banner._actor == "ultron")
	_click(Vector2(830,430))
	assert(hud.banner._actor == "iron_man")
	_click(Vector2(830,430))
	assert(not hud.banner.visible)
	_check_top_bar()
	await process_frame
	var hero := g.active_hero()
	var pawn: Puck = b.hero_pucks[hero.index]
	var origin := hero.location
	var lv: LocationView = b.location_views[origin]
	var loc: LocationState = g.locations[origin]
	# Klick auf Doppel-Joker, danach beide Markertypen am selben Ort.
	loc.tokens = [Sym.CIVILIAN,Sym.THUG,Sym.CIVILIAN]
	assert(hero.hand[1].symbols == [Sym.WILD,Sym.WILD])
	_click(hud.hand_view._cards[1].get_global_rect().position + Vector2(70,50))
	assert(g.phase == GameController.Phase.HERO_ACTIONS)
	assert(hud.dock.visible and not hud._right.visible and hud.dock._buttons.has(Sym.WILD))
	var played: StoryStrip = hud.story_bar.cards.get_child(1)
	assert(played._face is Texture2D and played.card.symbols == [Sym.WILD,Sym.WILD])
	assert(played.actor_id == hero.id and played._latest)
	assert(lv._glows[0].visible and lv._glows[1].visible)
	var initial: Transform3D = lv.global_transform
	var base: Transform3D = pawn.global_transform
	b._yaw = 0.75
	b._pitch = 55
	b._target_distance = 15
	b._process(0.5)
	assert(lv.global_transform == initial and pawn.global_transform == base)
	for index in [2,1]:
		var token: MeshInstance3D = lv._tokens[index]
		_click(_screen(token.global_position + Vector3.UP*0.045))
		assert(loc.tokens.size() == index)
	assert(loc.tokens == [Sym.CIVILIAN])
	assert(g.turn.spent.wild == 2 and not lv._glows[0].visible)
	_click(_screen(lv._tokens[0].global_position))
	assert(loc.tokens.size() == 1)
	assert(g.missions[0].progress == 1 and g.missions[1].progress == 1)

	# Dieselben Spielregeln für Ziehen und Icon-Auswahl, inklusive Mehrfachbewegung.
	hero.tokens.move = 3
	g.process()
	b.reset_camera()
	_place()
	await process_frame
	await process_frame
	var start := _screen(pawn.position + Vector3.UP*0.77)
	var target := (origin+2)%6
	var dest := _screen(b.location_position(target))
	_motion(start)
	_button(start,true)
	_motion(dest,true)
	assert(b.moving and b._grab == pawn)
	assert(b.location_views.filter(func(v): return v._outline.visible).size() == 5)
	_button(dest,false)
	assert(hero.location == target and g.remaining(Sym.MOVE) == 1)
	assert(not b.moving and b._grab == null)
	_place()
	await process_frame
	await process_frame
	# Ungültiges Ziel, danach Abbruch über einem UI-Element.
	for invalid in [_screen(b.location_position(origin)), Vector2(537,45)]:
		start = _screen(pawn.position + Vector3.UP*0.77)
		_motion(start)
		_button(start,true)
		_motion(start + Vector2(18,0),true)
		_motion(invalid,true)
		assert(b.moving)
		_button(invalid,false)
		await process_frame
		assert(hero.location == target and g.remaining(Sym.MOVE) == 1)
		assert(not b.moving and b._grab == null)
	_click(hud.dock._buttons.move.get_global_rect().get_center())
	assert(b.moving and b.location_views.filter(func(v): return v._outline.visible).size() == 2)
	_click(_screen(b.location_position((origin+1)%6)))
	assert(hero.location == (origin+1)%6 and g.remaining(Sym.MOVE) == 0)
	assert(not b.moving and g.turn.spent.move == 3)

	# Beide Symbole mit genau einem Ziel über die linke Leiste bedienen.
	var here: LocationState = g.locations[hero.location]
	here.tokens = [Sym.THUG,Sym.CIVILIAN]
	here.threat = null
	hero.tokens.attack = 1
	hero.tokens.heroic = 1
	g.process()
	for sym in [Sym.ATTACK,Sym.HEROIC]:
		await process_frame
		await process_frame
		_click(hud.dock._buttons[sym].get_global_rect().get_center())
		assert(g.remaining(sym) == 0)
	assert(here.tokens.is_empty())

	# Ein ausdrücklich ausgewählter Joker soll auch dann bezahlt werden,
	# wenn noch ein normales Angriffssymbol vorhanden ist.
	here.tokens = [Sym.THUG]
	hero.tokens.attack = 1
	hero.tokens.wild = 1
	g.process()
	await process_frame
	await process_frame
	_click(hud.dock._buttons.wild.get_global_rect().get_center())
	await process_frame
	await process_frame
	var choices := hud.dock._choices.get_children().filter(func(btn): return btn.text == "Handlanger besiegen")
	assert(choices.size() == 1 and hud.dock._flyout.visible)
	assert(choices.front().get_global_rect().position.x > hud.dock._buttons.wild.get_global_rect().end.x)
	_click(choices.front().get_global_rect().get_center())
	assert(here.tokens.is_empty() and hero.tokens.attack == 1 and hero.tokens.wild == 0)
	assert(not hud.dock._flyout.visible)
	await process_frame
	await process_frame
	_click(hud._end_actions.get_child(-1).get_global_rect().get_center())
	assert(g.active_hero().id == "black_widow" and hud.banner._actor == "black_widow")
	main.queue_free()
	await process_frame
	print("INTERACTION_TEST_OK")
	quit()
