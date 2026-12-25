extends Control
## The controller owns eligibility and both card indices. We keep the original
## choice alive until the prints land, including when a phone makes the pick.
const UI := preload("res://scripts/view/match_ui.gd")
const PAGE := 5
const CARD := Vector2(192, 272)
const STEP := 225.0
var _game: GameController
var _bar: StorylineBar
var _hand: HandView
var _shade := ColorRect.new()
var _stage := Control.new()
var _prompt := Control.new()
var _choices := Control.new()
var _request := {}
var _page := 0
var _cards := {}
var _source: Control
var _slot: CardView
var _motion: Tween
var _selected := -1
var _destination: StoryStrip


func build(game: GameController, bar: StorylineBar, hand: HandView) -> void:
	_game = game
	_bar = bar
	_hand = hand
	name = "StoryExchange"
	_game.confirm_story_swap = game.paced
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index = 100
	mouse_force_pass_scroll_events = false
	_shade.color = Color("#031124dc")
	for node in [_shade, _stage, _prompt, _choices]:
		node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_stage)
	_stage.size = Vector2(1600, 900)
	_stage.add_child(_prompt)
	_stage.add_child(_choices)
	resized.connect(_fit)
	_fit()
	hide()


func _fit() -> void:
	_stage.position = ((size - _stage.size) * 0.5).round()


func sync() -> void:
	# While the bot chooses, the button that takes over from it stays within reach.
	mouse_filter = MOUSE_FILTER_IGNORE if _game.others_decide() else MOUSE_FILTER_STOP
	var current := _game.pending
	if visible and is_same(current, _request) and not _game.waiting:
		return
	if visible:
		_close()
	if _game.waiting or not current.has("swap_hand"):
		return
	_request = current
	_page = 0
	_selected = -1
	_slot = _hand._cards[current.swap_hand]
	_slot.modulate.a = 0.0
	show()
	_fit()
	UI.title(_prompt, "KARTENTAUSCH    /    2 VON 2", Rect2(500, 101, 600, 31), 21, UI.SKY, true)
	HudSkin.mark(_prompt, Vector2(651, 113), UI.SKY)
	HudSkin.mark(_prompt, Vector2(929, 113), UI.SKY)
	UI.title(_prompt, "Welche Karte nimmst du zurück?", Rect2(230, 129, 1140, 58), 42, UI.ThemeArt.WHITE, true)
	UI.title(_prompt, "DEINE HANDKARTE", Rect2(530, 543, 540, 33), 20, UI.GOLD, true)
	_source = UI.print_card(_stage, _slot.card, Rect2(704, 591, CARD.x, CARD.y), UI.GOLD)
	_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_property(_shade, "modulate:a", 1.0, 0.23).from(0.0)
	_motion.tween_property(_prompt, "modulate:a", 1.0, 0.18).from(0.0)
	_motion.tween_property(_source, "position", _source.position, 0.26).from(_hand_origin())
	_motion.tween_property(_source, "rotation", 0.0, 0.26).from(_slot.rotation)
	_draw_page()


func _hand_origin() -> Vector2:
	return _hand.global_position + _slot.base_position - _stage.global_position


func _draw_page() -> void:
	UI.clear(_choices)
	_cards.clear()
	var first := _page * PAGE
	var count := mini(PAGE, _request.options.size() - first)
	for i in count:
		var index := first + i
		var number := int(_request.options[index].value) + 1
		var entry: Dictionary = _game.storyline[number - 1]
		var x := 800.0 + (i - (count - 1) * 0.5) * STEP - CARD.x * 0.5
		var tile := Control.new()
		tile.name = "StoryCard%d" % number
		tile.position = Vector2(x, 210)
		tile.size = CARD
		tile.pivot_offset = CARD * 0.5
		tile.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		tile.mouse_filter = MOUSE_FILTER_PASS
		tile.focus_mode = FOCUS_ALL
		_choices.add_child(tile)
		var print_node := UI.print_card(tile, entry.card, Rect2(Vector2.ZERO, CARD), UI.SKY)
		var caption := UI.title(tile, "STORYLINE   #%02d" % number, Rect2(0, 280, CARD.x, 33), 18, UI.SKY, true)
		_cards[index] = print_node
		var start := _bar.strip_numbered(number)
		var origin := start.get_global_rect().get_center() - _stage.global_position - CARD * 0.5 if start else Vector2(x, 52)
		var intro := tile.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		intro.tween_property(tile, "position", tile.position, 0.26).from(origin).set_delay(i * 0.035)
		intro.tween_property(tile, "scale", Vector2.ONE, 0.26).from(Vector2.ONE * 0.37).set_delay(i * 0.035)
		tile.modulate.a = 0
		intro.tween_property(tile, "modulate:a", 1.0, 0.16).set_delay(i * 0.035)
		tile.mouse_entered.connect(_highlight.bind(tile, print_node, caption, true))
		tile.mouse_exited.connect(_highlight.bind(tile, print_node, caption, false))
		tile.focus_entered.connect(_highlight.bind(tile, print_node, caption, true))
		tile.focus_exited.connect(_highlight.bind(tile, print_node, caption, false))
		tile.gui_input.connect(_pick.bind(tile, index))
	if _request.options.size() > PAGE:
		_nav(-1, 142, first == 0)
		_nav(1, 1388, first + count == _request.options.size())
		UI.title(_choices, "%d / %d" % [_page + 1, ceili(float(_request.options.size()) / PAGE)],
			Rect2(1200, 544, 100, 30), 20, UI.SKY, true)


func _nav(step: int, x: int, disabled: bool) -> void:
	var button := TextureButton.new()
	var prefix := "history_prev_" if step < 0 else "history_next_"
	button.texture_normal = HudSkin.art(prefix + "normal")
	button.texture_hover = HudSkin.art(prefix + "hover")
	button.texture_pressed = HudSkin.art(prefix + "pressed")
	button.texture_disabled = HudSkin.art(prefix + "disabled")
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.position = Vector2(x, 303)
	button.size = Vector2(70, 96)
	button.disabled = disabled
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(_turn_page.bind(step))
	_choices.add_child(button)


func _highlight(tile: Control, front: Control, label: Label, active: bool) -> void:
	if _selected != -1:
		return
	var old: Tween = tile.get_meta("hover_motion") if tile.has_meta("hover_motion") else null
	if old:
		old.kill()
	var tween := tile.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tile.set_meta("hover_motion", tween)
	tween.tween_property(front, "position:y", -10 if active else 0, 0.16)
	tween.tween_property(front, "scale", Vector2.ONE * (1.055 if active else 1.0), 0.16)
	label.add_theme_color_override("font_color", UI.GOLD if active else UI.SKY)


## Turns to the page with this answer.
func _find(index: int) -> void:
	if not _cards.has(index):
		_page = floori(float(index) / PAGE)
		_draw_page()


## The bot shows which card it is about to take.
func point(index: int) -> void:
	_find(index)
	(_cards[index] as Control).get_parent().emit_signal("mouse_entered")


func _turn_page(step: int) -> void:
	var next := _page + step
	if _selected == -1 and next >= 0 and next * PAGE < _request.options.size():
		_page = next
		_draw_page()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_turn_page(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			accept_event()


func _pick(event: InputEvent, tile: Control, index: int) -> void:
	if _game.refuses():
		return
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) \
			or event.is_action_pressed("ui_accept"):
		tile.accept_event()
		choose(index)


## The two cards are changing places.
func moving() -> bool:
	return visible and _selected != -1


func choose(index: int) -> void:
	if _selected != -1 or not is_same(_game.pending, _request) or index < 0 or index >= _request.options.size():
		return
	_find(index)
	_selected = index
	_motion.kill()
	var number := int(_request.options[index].value) + 1
	_destination = _bar.reveal_number(number)
	var dest := _destination.get_global_rect()
	_destination.modulate.a = 0
	var out: Control = _cards[index]
	var parent := out.get_parent()
	if parent.has_meta("hover_motion"):
		parent.get_meta("hover_motion").kill()
	var rect := out.get_global_rect()
	out.reparent(_stage, false)
	out.scale = rect.size / CARD
	out.position = rect.get_center() - _stage.global_position - CARD * 0.5
	var session := ReleaseSessionService.lookup(self)
	if session:
		session.sound("whoosh", -8.0)
	var time := 0.38 if WipSettings.play_mode() == WipSettings.PLAY_FAST else 0.57
	_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_motion.tween_property(_choices, "modulate:a", 0.0, 0.14)
	_motion.tween_property(_prompt, "modulate:a", 0.0, 0.14)
	_motion.tween_property(_shade, "modulate:a", 0.0, time * 0.65).set_delay(time * 0.35)
	# Opposite arcs, shared clock. Both land before the controller starts the next turn.
	var goal := dest.get_center() - _stage.global_position - CARD * 0.5
	_motion.tween_method(_arc.bind(_source, _source.position, goal, -1.0), 0.0, 1.0, time)
	_motion.tween_property(_source, "scale", Vector2.ONE * dest.size.y / CARD.y, time)
	_motion.tween_method(_arc.bind(out, out.position, _hand_origin(), 1.0), 0.0, 1.0, time)
	_motion.tween_property(out, "scale", Vector2.ONE, time)
	_motion.chain().tween_callback(_land.bind(index, number))


func _arc(t: float, node: Control, start: Vector2, end: Vector2, side: float) -> void:
	node.position = start.lerp(end, t) + Vector2.RIGHT * side * 115 * sin(t * PI)
	node.rotation = side * 0.14 * sin(t * PI)


func _land(index: int, number: int) -> void:
	if not is_same(_game.pending, _request):
		_close()
		return
	_close()
	_game.unlocked(_game.resolve_choice.bind(index))
	_bar.reveal_number(number)


func _close() -> void:
	hide()
	if _motion:
		_motion.kill()
	if is_instance_valid(_slot):
		_slot.modulate.a = 1
	if is_instance_valid(_destination):
		_destination.modulate.a = 1
	for child in _stage.get_children():
		if child != _prompt and child != _choices:
			child.hide()
			child.queue_free()
	UI.clear(_choices)
	UI.clear(_prompt)
	_choices.modulate.a = 1
	_cards.clear()
	_request = {}
