extends "res://tests/wip_scene.gd"
## WIP "Aktionsknöpfe mit Gefühl": a button of the dock comes out below the pointer, gives way
## and springs back to rest; the table shows what it could do; the list of targets unfolds.
## The places to click never move, a click counts at once, and switched off all is as before.


func run() -> void:
	root.size = Vector2i(1600, 900)
	await _start()
	_check_knob()
	await _check_button()
	await _check_choices()
	await _check_off()
	await _stop()
	print("ACTION_FEEL_OK")
	quit()


## The movement alone, on the clock of the test: it swings, but always comes to rest.
func _check_knob() -> void:
	var values := ActionFeel.studio_profile
	for frame: float in [1.0 / 144.0, 1.0 / 60.0, 1.0 / 15.0, 0.5]:
		var knob := ActionFeel.Knob.new()
		knob.hovered = true
		knob.held = true
		knob.flash = 1.0
		for i in ceili(1.5 / frame) + 20:
			knob.step(frame, 24.0)
			assert(absf(knob.out) < 30.0 and absf(knob.squash) < 2.0)
		assert(absf(knob.out - values.knopf_anheben) < 0.1 and absf(knob.squash - 1.0) < 0.01 and knob.flash == 0.0)
		knob.latched = true
		knob.held = false
		for i in ceili(1.5 / frame) + 20:
			knob.step(frame, 24.0)
		assert(absf(knob.out - values.knopf_ausfahren) < 0.1 and absf(knob.squash) < 0.01)
		knob.latched = false
		knob.hovered = false
		for i in ceili(1.5 / frame) + 20:
			knob.step(frame, 24.0)
		assert(absf(knob.out) < 0.1)


## Two enemies here, one symbol of each kind and three attacks.
func _prepare() -> void:
	var hero := g.active_hero()
	if g.phase == GameController.Phase.HERO_PLAY:
		_play_card(0)
	hero.tokens = {}
	for sym: String in g.turn.pool:
		g.turn.pool[sym] = 0
		g.turn.spent[sym] = 0
	g.turn.pool[Sym.ATTACK] = 3
	g.turn.pool[Sym.HEROIC] = 1
	for loc in g.locations:
		loc.tokens.clear()
		loc.threat = null
	g.villain.location = hero.location
	g.villain_damageable = true
	g.locations[hero.location].tokens = [Sym.THUG, Sym.THUG, Sym.CIVILIAN]
	g.process()
	_motion(Vector2(1000, 20))
	await _wait(0.1)


func _motion(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion, true)


func _press(pos: Vector2, down: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = down
	button.position = pos
	root.push_input(button, true)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await process_frame


func _middle(node: Control) -> Vector2:
	return node.get_global_rect().get_center()


func _check_button() -> void:
	await _prepare()
	var dock := hud.dock
	var heroic: Button = dock._buttons[Sym.HEROIC]
	var place := heroic.get_global_rect()
	assert(dock.feel.active and not heroic.disabled and board.preview_actions.is_empty())
	_motion(place.get_center())
	await _wait(0.7)
	var knob: ActionFeel.Knob = dock.feel._knobs[Sym.HEROIC]
	assert(knob.hovered and absf(heroic.offset_transform_position.x - ActionFeel.studio_profile.knopf_anheben) < 0.5)
	# Only the picture moves; the table shows the targets of this symbol and no others.
	assert(heroic.offset_transform_visual_only and heroic.get_global_rect().is_equal_approx(place))
	assert(not board.preview_actions.is_empty())
	assert(board.preview_actions.all(func(a: Dictionary) -> bool: return ActionArt.action_symbol(a) == Sym.HEROIC))
	_press(place.get_center(), true)
	await _wait(0.12)
	assert(knob.held and heroic.offset_transform_scale.x < 0.97)
	_press(place.get_center(), false)
	assert(not knob.held and dock._flyout.visible or g.remaining(Sym.HEROIC) == 0)
	dock.clear_choices()
	_motion(Vector2(1000, 20))
	await _wait(0.8)
	assert(board.preview_actions.is_empty())
	if dock._buttons.has(Sym.HEROIC):
		assert(absf(dock._buttons[Sym.HEROIC].offset_transform_position.x) < 0.5)


func _check_choices() -> void:
	await _prepare()
	var dock := hud.dock
	var attack: Button = dock._buttons[Sym.ATTACK]
	_click(_middle(attack))
	assert(dock._flyout.visible and dock._group == Sym.ATTACK)
	var choices := dock._choices.get_children()
	assert(choices.size() >= 2)
	# The list can be used from its first frame on: its place is final while it still unfolds.
	await process_frame
	await process_frame
	var first: Button = choices[0]
	var place := first.get_global_rect()
	assert(place.position.x > attack.get_global_rect().end.x)
	await _wait(0.8)
	assert(first.get_global_rect().is_equal_approx(place))
	assert(dock._flyout.modulate.a == 1.0 and dock._flyout.offset_transform_scale.is_equal_approx(Vector2.ONE))
	for choice: Button in choices:
		assert(choice.modulate.a == 1.0 and absf(choice.offset_transform_position.x) < 0.01)
	assert(absf(attack.offset_transform_position.x - ActionFeel.studio_profile.knopf_ausfahren) < 0.5)
	# Pointing at one target leaves only this one on the table.
	_motion(place.get_center())
	await process_frame
	assert(board.preview_actions.size() == 1)
	# The figure or marker meant by a target lights up, and only while it is pointed at.
	var foe := choices.filter(func(b: Button) -> bool: return g.villain.name in b.text).front() as Button
	assert(foe != null and not board.villain_puck.is_lit())
	_motion(_middle(foe))
	await process_frame
	assert(board.villain_puck.is_lit())
	_motion(place.get_center())
	await process_frame
	assert(not board.villain_puck.is_lit())
	var before := g.remaining(Sym.ATTACK)
	_click(place.get_center())
	assert(g.remaining(Sym.ATTACK) == before - 1 and not dock._flyout.visible and board.preview_actions.is_empty())
	# The number on the new button jumps; the chosen target leaves and is freed.
	assert(first.get_parent() == dock.feel._echoes and first.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	_motion(Vector2(1000, 20))
	await _wait(0.2)
	assert(dock.feel._counts[Sym.ATTACK] == before - 1)
	await _wait(0.8)
	assert(not is_instance_valid(first) and dock.feel._echoes.get_child_count() == 0)
	# An action rebuilds the buttons; the one below the resting pointer stays out.
	_motion(_middle(dock._buttons[Sym.ATTACK]))
	await _wait(0.6)
	var old: Button = dock._buttons[Sym.ATTACK]
	g.process()
	await _wait(0.3)
	var rebuilt: Button = dock._buttons[Sym.ATTACK]
	assert(rebuilt != old and rebuilt.offset_transform_position.x > ActionFeel.studio_profile.knopf_anheben - 0.5)
	assert(dock.feel._knobs.values().filter(func(knob: ActionFeel.Knob) -> bool: return knob.hovered).size() == 1)
	_motion(Vector2(1000, 20))
	await _wait(0.6)
	assert(absf(rebuilt.offset_transform_position.x) < 0.5)
	# A used up button does not come out; pushed all the same, it shakes and does nothing.
	g.turn.pool[Sym.HEROIC] = 0
	g.turn.spent[Sym.HEROIC] = 1
	g.process()
	await _wait(0.2)
	var locked: Button = dock._buttons[Sym.HEROIC]
	var knob: ActionFeel.Knob = dock.feel._knobs[Sym.HEROIC]
	assert(locked.disabled)
	_click(_middle(locked))
	assert(knob.refuse > 0.0 and not knob.hovered and not dock._flyout.visible)
	_motion(Vector2(1000, 20))


func _check_off() -> void:
	WipSettings.set_enabled(WipSettings.ACTION_BUTTONS, false)
	await _prepare()
	var dock := hud.dock
	var attack: Button = dock._buttons[Sym.ATTACK]
	assert(not dock.feel.active)
	_motion(_middle(attack))
	await _wait(0.2)
	assert(not attack.offset_transform_enabled and attack.modulate == Color.WHITE and board.preview_actions.is_empty())
	_click(_middle(attack))
	assert(dock._flyout.visible and not dock._flyout.offset_transform_enabled and dock.feel._echoes.get_child_count() == 0)
	await _wait(0.3)
	assert(dock._flyout.scale == Vector2.ONE and board.preview_actions.is_empty())
	dock.clear_choices()
	WipSettings.set_enabled(WipSettings.ACTION_BUTTONS, true)
	await process_frame
