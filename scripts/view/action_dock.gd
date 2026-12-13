class_name ActionDock
extends VBoxContainer
## Aktionspalette. Die erlaubten Ziele kommen ausschließlich aus der Engine.

signal move_requested(on: bool, prefer_wild: bool)

var game: GameController
var _moving := false
var _buttons := {}
var _choices: VBoxContainer
var _group := ""
var _state: Label
var _rows: VBoxContainer


func build(controller: GameController) -> void:
	game = controller
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 7)
	add_child(_rows)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 5)
	add_child(_choices)


func refresh() -> void:
	for node in _rows.get_children():
		_rows.remove_child(node)
		node.queue_free()
	clear_choices()
	_buttons.clear()
	var hero := game.active_hero()
	visible = not game.is_busy() and game.phase != GameController.Phase.VILLAIN and hero != null
	if not visible:
		return
	var current := HBoxContainer.new()
	current.add_theme_constant_override("separation",9)
	current.add_child(TableStyle.icon(TableStyle.portrait(hero.id),53))
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation",-4)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(TableStyle.title(hero.name.to_upper(),24))
	_state = TableStyle.title("KARTE WÄHLEN",16,TableStyle.GOLD)
	title.add_child(_state)
	current.add_child(title)
	if game.crisis_tokens.has(hero):
		current.add_child(TableStyle.icon(preload("res://assets/textures/tokens/crisis.svg"),32))
		current.add_child(TableStyle.title("×%d" % game.crisis_tokens[hero],20,TableStyle.GOLD))
	_rows.add_child(current)
	if game.phase != GameController.Phase.HERO_ACTIONS:
		return
	_state.text = "AKTIONEN"
	var actions := game.get_actions()
	for sym in Sym.ALL:
		var used := int(game.turn.spent.get(sym,0))
		var total := used + game.remaining(sym)
		if total > 0:
			_add_button(sym, Sym.label(sym), used, total, not _matches(actions,sym).is_empty())
	var card: HeroCard = game.turn.card
	if card.has_special():
		var reason := game.special_unavailable_reason()
		var used := 1 if game.turn.special_used else 0
		_add_button("special", card.name, used, 1, reason.is_empty())
		_buttons.special.tooltip_text = card.special_text + ("\n" + reason if not reason.is_empty() else "")


func _add_button(sym: String, title: String, used: int, total: int, legal: bool) -> void:
	var btn := Button.new()
	btn.name = sym
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(198,61)
	btn.disabled = used >= total or not legal
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if btn.disabled else Control.CURSOR_POINTING_HAND
	var tint: Color = ActionArt.COLORS[sym]
	for state in ["normal","hover","pressed","disabled"]:
		var bg := TableStyle.panel(Color("#0c1e32f7"), 0, 5)
		bg.border_color = TableStyle.RULE if state == "normal" else tint
		bg.set_border_width_all(1)
		bg.border_width_left = 4
		if state in ["hover","pressed"]:
			bg.bg_color = Color("#18364d").lerp(tint,0.12)
		btn.add_theme_stylebox_override(state,bg)
	var badge := Panel.new()
	badge.position = Vector2(8,4)
	badge.size = Vector2(54,53)
	badge.add_theme_stylebox_override("panel",TableStyle.panel(TableStyle.PAPER,0,4))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(badge)
	var icon := TableStyle.icon(ActionArt.ICONS[sym],54)
	badge.add_child(icon)
	var label := TableStyle.title(title.to_upper(),18,tint)
	label.position = Vector2(73,6)
	if label.get_minimum_size().x > 118:
		label.add_theme_font_size_override("font_size",15)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(label)
	var value := "%d / %d" % [used,total]
	var count := TableStyle.title(value if sym != "special" else ("BENUTZT" if used > 0 else "SPEZIAL"),18)
	count.position = Vector2(73,28)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(count)
	if sym != "special":
		for i in mini(5,total):
			var pip := ColorRect.new()
			pip.color = tint if i >= used else Color("#38526c")
			pip.size = Vector2(9,8)
			pip.position = Vector2(174-12*i,37)
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(pip)
	btn.tooltip_text = "%s · %d von %d verbraucht" % [title,used,total]
	if not legal and used < total:
		btn.tooltip_text += "\nAn diesem Ort gibt es kein passendes Ziel."
	if btn.disabled:
		btn.modulate = Color(0.65,0.7,0.76,0.68)
	btn.pressed.connect(_press.bind(sym))
	_rows.add_child(btn)
	_buttons[sym] = btn


func _matches(actions: Array, sym: String) -> Array:
	var result := []
	var added_move := false
	for action in actions:
		var key := ActionArt.action_symbol(action)
		if key != sym and not (sym == Sym.WILD and key in Sym.ACTIONS):
			continue
		if action.kind == "move":
			if added_move:
				continue
			added_move = true
		result.append(action)
	return result


func _press(sym: String) -> void:
	var toggle_off := sym == _group or (sym == Sym.MOVE and _moving)
	clear_choices()
	move_requested.emit(false,false)
	if toggle_off:
		return
	var available := _matches(game.get_actions(),sym)
	if sym == Sym.MOVE:
		move_requested.emit(true,false)
		available = available.filter(func(a): return a.kind != "move")
		if not available.is_empty():
			show_choices(available, sym)
	elif available.size() == 1 and sym != Sym.WILD:
		_choose(available.front())
	else:
		show_choices(available, sym)


func show_choices(actions: Array, group := "threat") -> void:
	clear_choices()
	_group = group
	for action in actions:
		var b := Button.new()
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.icon = ActionArt.ICONS[ActionArt.action_symbol(action)]
		b.add_theme_constant_override("icon_max_width",31)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		match action.kind:
			"move": b.text = "Ort wählen"
			"rescue": b.text = "Zivilist retten"
			"attack_thug": b.text = "Handlanger besiegen"
			"attack_villain": b.text = game.villain.name + " angreifen"
			"threat": b.text = game.locations[game.active_hero().location].threat.name
		b.tooltip_text = action.label
		b.pressed.connect(_choose.bind(action))
		_choices.add_child(b)


func _choose(action: Dictionary) -> void:
	var wild := _group == Sym.WILD
	clear_choices()
	if action.kind == "move":
		move_requested.emit(true,wild)
	else:
		action.use_wild = wild
		game.perform(action)


func clear_choices() -> void:
	_group = ""
	for node in _choices.get_children():
		_choices.remove_child(node)
		node.queue_free()


func set_moving(on: bool) -> void:
	_moving = on
	clear_choices()
	if _state and is_instance_valid(_state) and game.phase == GameController.Phase.HERO_ACTIONS:
		_state.text = "ZIEL WÄHLEN" if on else "AKTIONEN"
	if _buttons.has(Sym.MOVE):
		var btn: Button = _buttons[Sym.MOVE]
		btn.toggle_mode = true
		btn.set_pressed_no_signal(on)
