class_name EndTurnBubble
extends RefCounted
## WIP "Warnung als Sprechblase" (WipSettings.END_BUBBLE): ending the turn with symbols that
## still have a target, or an unused special, first shows them as pictures right above the
## button. The same button then ends the turn. A click anywhere else takes the question away,
## and so does every action. The bubble is a row of its own in the column of the end buttons:
## it covers none of them, and the button below the pointer stays where it is.

## So long a second click belongs to the first one (milliseconds).
const SETTLE := 350
const ENDS := "ZUG BEENDEN"
const ENDS_ANYWAY := "TROTZDEM BEENDEN"

## Dev Tools: the second click only closes the bubble.
var only_shown := false
var _view: Bubble
var _button: Button
var _text := ""
## With the location's action or without it; the entries in the journal when it was asked.
var _local := false
var _journal := -1
var _since := 0


func is_open() -> bool:
	return is_instance_valid(_view) and not _view.is_queued_for_deletion()


## A click on `button`: true while the turn does not end yet.
func asks(button: Button, action: Dictionary, game: GameController) -> bool:
	if is_open() and button == _button:
		if Time.get_ticks_msec() - _since < SETTLE:
			return true
		close()
		return only_shown
	close()
	var left := TargetHints.unused(game)
	if left.is_empty():
		return false
	_local = action.get("use_location", false)
	_journal = game.journal.size()
	_since = Time.get_ticks_msec()
	_show(button, left)
	TapFeel.arrive(_view, Vector2(0, 16), 0.9, 0.0)
	var session := ReleaseSessionService.lookup(button)
	if session != null:
		session.sound("dock_open", -9.0, 1.1)
	return true


## The buttons were built anew: the question stays, unless something has happened since.
func resume(button: Button, action: Dictionary, game: GameController) -> void:
	if _journal != game.journal.size() or _local != action.get("use_location", false):
		return
	var left := TargetHints.unused(game)
	if not left.is_empty():
		_show(button, left)


func close() -> void:
	_journal = -1
	if is_instance_valid(_button):
		_button.text = _text
		_button.add_theme_font_size_override("font_size", _button.get_meta("font_size"))
	if is_open():
		if _view.get_parent() != null:
			_view.get_parent().remove_child(_view)
		_view.queue_free()
	_view = null
	_button = null


func _show(button: Button, left: Dictionary) -> void:
	_view = Bubble.new(left, button)
	_view.left_alone.connect(_leave.bind(_view))
	_button = button
	_text = button.text
	button.set_meta("font_size", button.get_theme_font_size("font_size"))
	button.text = _text.replace(ENDS, ENDS_ANYWAY)
	if not _local:
		button.add_theme_font_size_override("font_size", 16)
	var column := button.get_parent()
	column.add_child(_view)
	column.move_child(_view, button.get_index())


## A click elsewhere. It may have been on the other end button, which asks for itself by now.
func _leave(view: Bubble) -> void:
	if view == _view:
		close()


## "Noch übrig" with a picture for each symbol and how often it is left.
class Bubble extends Control:
	## A click beside the button.
	signal left_alone
	const ICON := 40.0
	const TAB := Vector2(96, 15)
	## A press that moves farther turns the table and is no click.
	const DRAG := 12.0
	var _button: Button
	var _plate := PanelContainer.new()
	var _pressed_at := Vector2.INF

	func _init(left: Dictionary, button: Button) -> void:
		name = "EndTurnBubble"
		_button = button
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_plate.name = "Plate"
		HudSkin.plate(_plate, Vector4(16, 5, 18, 9))
		add_child(_plate)
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 1)
		lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_plate.add_child(lines)
		_text(lines, "Noch übrig", 18, HudSkin.PAPER)
		var row := HBoxContainer.new()
		row.name = "Symbols"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 9)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.add_child(row)
		for symbol: String in Sym.ALL + ["special"]:
			if left.has(symbol):
				_symbol(row, symbol, int(left[symbol]))

	func _ready() -> void:
		var needs := _plate.get_combined_minimum_size()
		# As wide as the buttons; a longer row reaches out to the left.
		var width := _button.custom_minimum_size.x
		_plate.size = Vector2(maxf(width, needs.x), needs.y)
		_plate.position.x = width - _plate.size.x
		custom_minimum_size = Vector2(width, needs.y + TAB.y - 7.0)
		HudSkin.picture(self, HudSkin.art("latest_tab"), Rect2(Vector2((width - TAB.x) * 0.5, needs.y - 3.0), TAB)).name = "Tab"

	func _symbol(row: Control, symbol: String, count: int) -> void:
		var slot := HBoxContainer.new()
		slot.name = symbol
		slot.add_theme_constant_override("separation", 1)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(slot)
		var icon := HudSkin.picture(slot, HudSkin.art(symbol + "_sticker"), Rect2(0, 0, ICON, ICON))
		icon.custom_minimum_size = Vector2(ICON, ICON)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if count > 1:
			var number := _text(slot, "×%d" % count, 21, HudSkin.PAPER)
			number.name = "Count"
			number.add_theme_font_override("font", HudSkin.count_font)

	func _text(parent: Control, text: String, fs: int, color: Color) -> Label:
		var label := TableStyle.title(text, fs, color)
		label.add_theme_font_override("font", HudSkin.heading)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(label)
		return label

	## Only when the click is over: a button above the bubble moves once it is gone.
	func _input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or click.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			return
		if click.pressed:
			_pressed_at = click.position
			return
		var at := _pressed_at
		_pressed_at = Vector2.INF
		if at.is_finite() and at.distance_to(click.position) < DRAG and not _button.get_global_rect().has_point(at):
			(func() -> void: left_alone.emit()).call_deferred()
