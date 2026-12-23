extends "res://tests/wip_scene.gd"
## "Zug beenden", "Rückgängig" and "Protokoll" answer to the pointer like the action buttons,
## the symbols of the hand preview change over from card to card, and the wheel over the log
## never reaches the camera.


func run() -> void:
	root.size = Vector2i(1600, 900)
	await _start()
	hud.banner.finish()
	await process_frame
	await _check_preview(true)
	WipSettings.set_enabled(WipSettings.ACTION_BUTTONS, false)
	await _check_preview(false)
	WipSettings.set_enabled(WipSettings.ACTION_BUTTONS, true)
	await _check_log()
	await _check_buttons()
	await _stop()
	print("TAP_FEEL_OK")
	quit()


func _layer() -> Control:
	return hud.dock._change._layer


func _names() -> Array:
	return hud.dock._preview_rows.map(func(row: Control) -> String: return row.name)


func _check_preview(on: bool) -> void:
	hud.dock.refresh()
	var hero := g.active_hero()
	var seen := []
	for i in hero.hand.size():
		hud._on_hand_hover(-1)
		assert(hud.dock._preview_rows.is_empty())
		hud._on_hand_hover(i)
		var preview := PlayPreview.preview(g, i)
		var before := seen
		seen = _names()
		for sym: String in Sym.ALL:
			assert(("Preview_" + sym in seen) == (int(preview.pool.get(sym, 0)) > 0))
		for row: Control in hud.dock._preview_rows:
			# A symbol of the card before stays, a new one pops up.
			assert(row.get_parent() == hud.dock._rows)
			assert(row.modulate.a == (1.0 if not on or row.name in before else 0.0), str(row.name))
		var gone := before.filter(func(key: String) -> bool: return not key in seen)
		var leaving := _layer().get_children().map(func(row: Node) -> String: return row.name)
		assert(gone.all(func(key: String) -> bool: return key in leaving) if on else leaving.is_empty())
		assert(leaving.size() == (gone.size() if on else 0))
		await create_timer(0.3).timeout
		await process_frame
	for row: Control in hud.dock._preview_rows:
		assert(is_equal_approx(row.modulate.a, 1.0) and row.offset_transform_scale.is_equal_approx(Vector2.ONE))
		assert(row.offset_transform_position.is_zero_approx())
	assert(_layer().get_child_count() == 0)
	hud._on_hand_hover(-1)
	await create_timer(0.3).timeout
	await process_frame
	assert(_layer().get_child_count() == 0)


func _wheel(pos: Vector2, down: bool) -> void:
	await _hover(pos)
	for i in 30:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		event.pressed = true
		event.position = pos
		root.push_input(event, true)
		var let_go: InputEventMouseButton = event.duplicate()
		let_go.pressed = false
		root.push_input(let_go, true)
	await process_frame


func _check_log() -> void:
	var button: Button = hud._summary
	await _hover(button.get_global_rect().get_center())
	await create_timer(0.3).timeout
	assert(button.offset_transform_position.is_equal_approx(Vector2(0, 3)))
	_click(button.get_global_rect().get_center())
	await create_timer(0.4).timeout
	assert(hud._log_panel.visible)
	# On the text and on the frame, at both ends.
	var far: float = board._target_distance
	for pos: Vector2 in [hud.log_view.get_global_rect().get_center(), hud._log_panel.global_position + Vector2(24, 20)]:
		for down: bool in [true, false]:
			await _wheel(pos, down)
			assert(is_equal_approx(board._target_distance, far))
	# Beside the open log the table still zooms.
	await _wheel(Vector2(hud._log_panel.global_position.x - 160, 420), false)
	assert(board._target_distance < far)
	_click(button.get_global_rect().get_center())
	await process_frame
	assert(not hud._log_panel.visible)


func _check_buttons() -> void:
	_play_card(0)
	await _settle()
	await process_frame
	var button := _end_button()
	assert(button.text == "ZUG BEENDEN")
	var place := button.get_global_rect()
	await _hover(place.get_center())
	await create_timer(0.3).timeout
	assert(button.offset_transform_position.is_equal_approx(Vector2(-9, 0)) and button.get_global_rect() == place)
	assert(_undo_button() == null or not _undo_button().offset_transform_enabled)
	await _hover(Vector2(800, 300))
	await create_timer(0.3).timeout
	assert(button.offset_transform_position.is_zero_approx())
	WipSettings.set_enabled(WipSettings.END_WARNING, false)
	var round_before := g.storyline.size()
	var hero := g.active_hero()
	# "Rückgängig" may have moved it meanwhile.
	_click(_end_button().get_global_rect().get_center())
	# The turn ends at once, the button is still on its way out.
	assert(g.active_hero() != hero or g.storyline.size() != round_before or g.phase != GameController.Phase.HERO_ACTIONS)
	assert(hud._root.has_node("Leaving"))
	await create_timer(0.6).timeout
	await process_frame
	assert(not hud._root.has_node("Leaving"))
	WipSettings.set_enabled(WipSettings.END_WARNING, true)
