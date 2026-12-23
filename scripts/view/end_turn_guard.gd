extends RefCounted
## WIP end-of-turn warning (WipSettings.END_WARNING): ending the turn with symbols
## that still have a target, or an unused special, asks first:
## "Noch X Symbole übrig – trotzdem beenden?"


## Opens the question and returns true when something is left; the turn then ends
## only on "ZUG BEENDEN" (with `go` instead of the action itself, if given). Returns false when nothing is left (end at once).
static func ask(parent: Node, game: GameController, action: Dictionary, go := Callable()) -> bool:
	var left := TargetHints.unused(game)
	if left.is_empty() or parent.has_node("EndTurnWarning"):
		return not left.is_empty()
	var dialog := ConfirmationDialog.new()
	dialog.name = "EndTurnWarning"
	dialog.title = "Zug beenden?"
	dialog.exclusive = true
	HudSkin.dialog(dialog)
	dialog.dialog_text = message(game, left)
	dialog.get_label().custom_minimum_size.x = 420
	dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog.get_ok_button().text = "ZUG BEENDEN"
	_skin(dialog.get_ok_button(), "btn_primary", HudSkin.PAPER)
	var stay := dialog.get_cancel_button()
	stay.text = "WEITERSPIELEN"
	_skin(stay, "btn_paper", HudSkin.INK)
	parent.add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		dialog.queue_free()
		if go.is_valid():
			go.call()
		else:
			game.perform(action))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	return true


static func message(game: GameController, left: Dictionary) -> String:
	var count := 0
	var parts := PackedStringArray()
	for sym in Sym.ALL:
		if left.has(sym):
			count += int(left[sym])
			parts.append("%s %d" % [Sym.label(sym), int(left[sym])])
	if left.has("special"):
		parts.append("Spezial: %s" % game.turn.card.name)
	var head := "Noch %d %s übrig – trotzdem beenden?" % [count, "Symbol" if count == 1 else "Symbole"]
	if count == 0:
		head = "Das Spezial ist noch ungenutzt – trotzdem beenden?"
	return head + "\n" + ", ".join(parts)


## Dialogs reset their buttons' minimum size, so the padding makes them large enough.
static func _skin(button: Button, key: String, color: Color) -> void:
	HudSkin.button(button, key, 17, color)
	for state in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
		var style := button.get_theme_stylebox(state)
		style.content_margin_left = 34
		style.content_margin_right = 34
		style.content_margin_top = 8
		style.content_margin_bottom = 9
