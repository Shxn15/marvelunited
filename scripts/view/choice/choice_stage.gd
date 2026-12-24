class_name ChoiceStage
extends Control
## WIP "Auswahl auf dem Tisch", "Helden als Porträts" and "Symbole anklicken" (WipSettings.
## TABLE_PICK, HERO_PICK, SYMBOL_PICK): no window for a question whose answers lie on the table
## (TablePick) or are pictures above the hand (ChoiceTray). What is asked stands in one line at
## the top, or right above the pictures; next to it the answers that choose nothing ("Fertig").
## Beside the arrow below the mouse stands what the click does.

## The answer below the mouse, or null; a threat among them can then be read large.
signal aimed(spot: ChoiceMap.Spot)

const UI := preload("res://scripts/view/match_ui.gd")
## The line starts here, under the top rail.
const TOP := HudState.TOP_H + 7.0
## Lower while the replay viewer has its bar there.
const VIEWER_TOP := 184.0
const WIDEST := 860.0
## Width of the large threat at the right edge (HUD), which the words beside the arrow leave free.
const READING := 355.0

const WAYS := [WipSettings.TABLE_PICK, WipSettings.HERO_PICK, WipSettings.SYMBOL_PICK]

## A question is on show and waits for a click.
var open := false
var table: TablePick
var tray := ChoiceTray.new()
var hand: HandView
var _game: GameController
var _request := {}
## Which of WAYS were switched on when it came, and whether nobody could answer it by hand.
var _ways := []
## Entries in the journal when the question came; the next one is its answer.
var _asked := 0
var _line: PanelContainer
var _tip: PanelContainer
var _tip_title: Label
var _tip_text: Label
## Where the words beside the arrow must end.
var _right_end := 0.0
var _motion: Tween


func build() -> void:
	name = "ChoiceStage"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20
	_tip = PanelContainer.new()
	_tip.name = "Hint"
	HudSkin.plate(_tip, Vector4(16, 8, 20, 10))
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.add_child(lines)
	_tip_title = _text(lines, "", 21, HudSkin.PAPER)
	_tip_text = _text(lines, "", 18, UI.GOLD)
	add_child(tray)
	tray.picked.connect(_answer)
	tray.aimed.connect(point)
	add_child(_tip)
	_tip.hide()
	resized.connect(_place)
	hide()


func attach(board: BoardView) -> void:
	table = TablePick.new(board)
	board.add_child(table)
	table.aimed.connect(_on_aimed)
	table.picked.connect(func(spot: ChoiceMap.Spot) -> void: _answer(spot.option))


## True while it asks in place of the option list. `taken`: another view has the question.
func present(game: GameController, taken := false) -> bool:
	var mute := game.locked()
	var ways := WAYS.map(WipSettings.enabled) + [mute]
	var asks := table != null and not game.waiting and not taken
	if asks and open and is_same(_request, game.pending) and ways == _ways:
		return true
	_leave(_given(game))
	var map := _read(game) if asks else null
	if map == null:
		return false
	_game = game
	_request = game.pending
	_ways = ways
	_asked = game.journal.size()
	open = true
	tray.fill(map, game, mute)
	hand.set_low(_hand_depth(map))
	_build_line(map, mute)
	show()
	# Without an answer on it the table stays as it is.
	if not map.spots.is_empty():
		table.ask(map, mute)
	_sound("dock_open")
	return true


## The question as something to click, as far as it is switched on.
func _read(game: GameController) -> ChoiceMap:
	var map := ChoiceMap.read(game)
	if map == null:
		return null
	var on_table := WipSettings.enabled(WipSettings.TABLE_PICK)
	if map.pictures.is_empty():
		return map if on_table else null
	if not on_table:
		map.spots.clear()
	return map if WipSettings.enabled(WipSettings.SYMBOL_PICK if map.pictures[0].hero == null else WipSettings.HERO_PICK) else null


func _hand_depth(map: ChoiceMap) -> float:
	if map.pictures.is_empty():
		return 0.0
	return (HandView.FAN_RISE if hand.comic else 0.0) + (ChoiceTray.HAND_FOR_SYMBOLS if map.pictures[0].hero == null else ChoiceTray.HAND_FOR_HEROES)


## The answer that came from somewhere else (a phone, the replay): its arrow stabs too.
func _given(game: GameController) -> int:
	if open and game == _game and game.journal.size() > _asked:
		return int(game.journal[_asked].get("choice", -1))
	return -1


func _leave(option: int) -> void:
	if not open:
		return
	open = false
	_request = {}
	table.end(option)
	tray.clear(option)
	hand.set_low(0.0)
	_tip.hide()
	_line.hide()


## The rules have the answer at once; the arrow that stabs the table is only a picture.
func _answer(option: int) -> void:
	if not open or _game.waiting or not is_same(_request, _game.pending):
		return
	_sound("dock_press")
	_leave(option)
	_game.resolve_choice(option)


func _build_line(map: ChoiceMap, mute: bool) -> void:
	if _line != null:
		_line.hide()
		_line.queue_free()
	_line = PanelContainer.new()
	_line.name = "Question"
	HudSkin.plate(_line, Vector4(14, 6, 22, 9))
	add_child(_line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.add_child(row)
	var chooser: Variant = _request.get("chooser")
	if chooser is HeroState:
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(39, 39)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var face := HudSkin.Portrait.new(chooser.id, chooser.warm_frame)
		face.scale = Vector2.ONE * 0.5
		slot.add_child(face)
		row.add_child(slot)
	var words := str(_request.prompt).split(" · ", true, 1)
	if words.size() > 1:
		_text(row, words[0], 21, UI.GOLD).name = "Source"
	_text(row, str(_request.get("question", words[-1])), 25, HudSkin.PAPER).name = "Asked"
	for option: int in map.plain:
		var button := Button.new()
		button.name = "Plain%d" % option
		button.text = _request.options[option].label
		button.tooltip_text = _request.options[option].get("details", "")
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 39)
		HudSkin.button(button, "btn_paper", 17, HudSkin.INK)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var style := button.get_theme_stylebox(state)
			style.content_margin_left = 18
			style.content_margin_right = 20
		button.pressed.connect(_answer.bind(option))
		if mute:
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(button)
	_place()
	if _motion != null:
		_motion.kill()
	_motion = _line.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_property(_line, "offset_transform_position:y", 0.0, 0.2).from(-26.0 if map.pictures.is_empty() else 26.0)
	_motion.tween_property(_line, "modulate:a", 1.0, 0.16).from(0.0)
	_line.offset_transform_enabled = true


## In the middle above the table or above the pictures, smaller when the question is very long.
func _place() -> void:
	if _line == null:
		return
	_line.reset_size()
	var fit := minf(1.0, WIDEST / maxf(1.0, _line.size.x))
	_line.scale = Vector2.ONE * fit
	var top := TOP
	if tray.filled():
		tray.position = Vector2((size.x - tray.size.x) * 0.5, hand.top_edge() - tray.size.y - 5.0).round()
		top = tray.position.y - _line.size.y * fit - 5.0
	elif _game != null and _game.spectator:
		top = VIEWER_TOP
	elif WipSettings.enabled(WipSettings.TURN_PLATE):
		top += TurnIndicator.PLATE_SPACE
	_line.position = Vector2(roundf((size.x - _line.size.x * fit) * 0.5), top)


## A picture is below the mouse, or the bot shows its answer: the figure it means lights up too.
func point(option: int) -> void:
	if open:
		table.pointed = option
		tray.light(option)
		var plain := _line.find_child("Plain%d" % option, true, false) as Button
		if plain != null:
			HudSkin.light(plain)


func _on_aimed(spot: ChoiceMap.Spot) -> void:
	# A picture says it all.
	_tip.visible = spot != null and (table.pointed < 0 or not tray.filled())
	if not table.mute:
		aimed.emit(spot)
	if table.pointed < 0:
		tray.light(spot.option if spot != null else -1)
	if not _tip.visible:
		return
	_right_end = size.x - (READING if spot.target == ChoiceSpots.THREAT else 12.0)
	_tip_title.text = spot.title
	_tip_text.text = spot.effect
	_tip_text.visible = not spot.effect.is_empty()
	_tip_text.add_theme_color_override("font_color", PickArrow.TINTS[spot.deed].lightened(0.25))
	_tip.reset_size()
	_place_tip()
	_sound("dock_tick")


func _process(_delta: float) -> void:
	if _tip.visible:
		_place_tip()


## Beside the arrow and not lower than its tip, so that it hides nothing of the location. On
## the other side where the picture ends, and past the arrows that stand there.
func _place_tip() -> void:
	var box := table.aim_box()
	var at := Vector2(box.end.x + 8.0, box.end.y - _tip.size.y)
	var place := _past_arrows(Rect2(at, _tip.size), 1.0)
	if place.end.x > _right_end:
		place = _past_arrows(Rect2(Vector2(box.position.x - 8.0 - _tip.size.x, at.y), _tip.size), -1.0)
	_tip.position = place.position.clamp(Vector2(12, TOP), size - _tip.size - Vector2(12, 12)).round()


func _past_arrows(place: Rect2, way: float) -> Rect2:
	var others := table.other_boxes()
	for again in others.size():
		for box in others:
			# A little more than the arrow, which floats up and down.
			if place.intersects(box.grow(5.0)):
				place.position.x = box.end.x + 8.0 if way > 0.0 else box.position.x - 8.0 - place.size.x
	return place


func _text(parent: Control, text: String, fs: int, color: Color) -> Label:
	var label := TableStyle.title(text, fs, color)
	label.add_theme_font_override("font", HudSkin.heading)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _sound(key: String) -> void:
	var session := ReleaseSessionService.lookup(self)
	if session != null and not table.mute:
		session.sound(key, {"dock_tick": -14.0, "dock_press": -4.0}.get(key, -12.0), 1.0)
