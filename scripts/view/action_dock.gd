class_name ActionDock
extends Control
## Aktionspalette. Die erlaubten Ziele kommen ausschließlich aus der Engine.

signal move_requested(on: bool, prefer_wild: bool)
## Place in the chrome of the HUD and of the first button in the dock.
const PLACE := Vector2(26,129)
const ROWS := Vector2(7,86)
## WIP "Aktionsknöpfe mit Gefühl": what the button or target below the pointer could do, for
## the table to light up; empty when nothing is pointed at.
signal aimed(actions: Array)

var game: GameController
var _moving := false
var _buttons := {}
var _choices: VBoxContainer
var _scroll: ScrollContainer
var _group := ""
var _state: Label
## The slashes beside the state, only with the old skin.
var _accent: TextureRect
var _rows: VBoxContainer
var _head: Control
var _flyout: ChoicePanel
var _old_title: Array[Control] = []
var _glass_title: Label
var _connector: TextureRect
var _icons := {}
## Symbol -> how many of them its button shows as spent.
var _spent := {}
var _preview_rows: Array[Control] = []
var _clicks := ClickGuard.new()
var feel: ActionFeel
var _change: PreviewFeel
var _aiming := false
var _pointer := Vector2.INF

class PreviewButton extends Button:
	func _make_custom_tooltip(for_text: String) -> Object:
		return TableStyle.readable_tooltip(for_text)


class ChoicePanel extends Control:
	## WIP: the glass behind the targets (DockGlass), hidden with the old skin.
	var pane := GlassPane.new()

	func _init() -> void:
		add_child(pane)

	func _draw() -> void:
		if pane.visible:
			return
		var skin := HudSkin.art("choices_panel")
		# Keep the title band and the lower corners intact for one or many targets.
		draw_texture_rect_region(skin,Rect2(0,0,256,32),Rect2(0,0,512,64))
		draw_texture_rect_region(skin,Rect2(0,32,256,size.y-47),Rect2(0,64,512,158))
		draw_texture_rect_region(skin,Rect2(0,size.y-15,256,15),Rect2(0,222,512,30))


func build(controller: GameController) -> void:
	game = controller
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_head = Control.new()
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_head)
	_rows = VBoxContainer.new()
	position = PLACE
	_rows.position = ROWS
	_rows.add_theme_constant_override("separation",5)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rows)
	_flyout = ChoicePanel.new()
	add_child(_flyout)
	_connector = HudSkin.picture(_flyout,HudSkin.art("connector"),Rect2(-16,37,19,34))
	_old_title = [HudSkin.picture(_flyout,HudSkin.art("target"),Rect2(12,5,21,21)),
		HudSkin.label(_flyout,"ZIEL WÄHLEN",Rect2(40,2,155,25),17)]
	_glass_title = DockGlass.Kit.lettering(_flyout, "ZIEL WÄHLEN", Vector2(17, 6), 18, DockGlass.Kit.PAPER, 1)
	_choices = VBoxContainer.new()
	_choices.position = Vector2(6,32)
	_choices.add_theme_constant_override("separation",1)
	if game.six:
		# Six co-located figures can offer more symbols than fit on screen.
		_scroll = ScrollContainer.new()
		_scroll.position = _choices.position
		_flyout.add_child(_scroll)
		preload("res://scripts/view/selection_layout.gd").style_scroll(_scroll)
		_scroll.add_child(_choices)
	else:
		_flyout.add_child(_choices)
	_flyout.hide()
	feel = ActionFeel.new(self)
	_change = PreviewFeel.new(self, _rows.position)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pointer = get_global_transform() * (make_input_local(event) as InputEventMouseMotion).position


func refresh() -> void:
	clear_choices()
	_change.forget(_preview_rows)
	_preview_rows.clear()
	for parent in [_head,_rows]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	_icons.clear()
	_spent.clear()
	_buttons.clear()
	var glass := DockGlass.on()
	position = DockGlass.AT if glass else PLACE
	_rows.position = DockGlass.ROWS if glass else ROWS
	_change.settle(_rows.position)
	_flyout.pane.visible = glass
	_glass_title.visible = glass
	for part in _old_title:
		part.visible = not glass
	var hero := game.active_hero()
	feel.begin("%d/%d" % [hero.index if hero != null else -1, game.storyline.size()])
	visible = not game.is_busy() and game.phase != GameController.Phase.VILLAIN and hero != null
	if not visible:
		return
	# Solo: before the card is chosen, S.H.I.E.L.D. acts, not one hero.
	var title := "S.H.I.E.L.D." if game.solo_mode() and game.phase == GameController.Phase.HERO_PLAY else hero.name.to_upper()
	var state := _caption("KARTE WÄHLEN")
	if glass:
		_state = DockGlass.head(_head, hero, title, state)
	else:
		HudSkin.picture(_head,HudSkin.art("hero_ribbon"),Rect2(0,0,252,78))
		_head.add_child(HudSkin.Portrait.new(hero.id,hero.warm_frame))
		HudSkin.label(_head,title,Rect2(87,9,150,33),24,HudSkin.PAPER,HudSkin.italic)
		_state = HudSkin.label(_head,state,Rect2(87,42,155 if game.others_decide() else 115,22),16,TableStyle.GOLD)
	if game.challenges.secret:
		var photos := int(game.challenges.exposure.get(hero, 0))
		var covered: bool = game.challenges.concealed.has(hero)
		var observed: bool = game.challenges.press.has(game.locations[hero.location])
		var side := Control.new()
		side.position.x = 34.0 if glass else 0.0
		_head.add_child(side)
		var badge := "journalist" if observed and photos < 3 else "exposure"
		var bg := HudSkin.picture(side,HudSkin.art("hero_ribbon"),Rect2(249,16,128,50))
		bg.modulate = Color("#ffc2aa") if observed else Color.WHITE
		HudSkin.picture(side,load("res://assets/textures/tokens/%s.svg" % badge),Rect2(252,22,34,36)).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var text := "VERDECKT" if covered else "ENTTARNT" if photos == 3 else "%d/3 FOTOS" % photos
		HudSkin.label(side,text,Rect2(290,27,84,24),16,TableStyle.GOLD if covered or observed else HudSkin.PAPER)
	if game.crisis_tokens.has(hero):
		HudSkin.picture(_head,preload("res://assets/textures/tokens/crisis.svg"),Rect2(228 if glass else 198,36 if glass else 42,20,20))
		HudSkin.label(_head,str(game.crisis_tokens[hero]),Rect2(250 if glass else 220,35 if glass else 41,20,22),16,TableStyle.GOLD)
	if game.phase != GameController.Phase.HERO_ACTIONS:
		return
	_state.text = _caption("AKTIONEN")
	_accent = HudSkin.mark(_head,Vector2(165,51),TableStyle.GOLD) if not glass else null
	var actions := game.get_actions()
	for sym in Sym.ALL:
		var used := int(game.turn.spent.get(sym,0))
		var total := used + game.remaining(sym)
		if total > 0:
			var matches := _matches(actions,sym)
			_add_button(sym, Sym.label(sym), used, total, not matches.is_empty())
			for action in matches:
				if action.kind in ["attack_thug","rescue"] and action.cost > 1:
					_buttons[sym].tooltip_text += "\n%s kostet %d Symbole." % [("Kampf" if action.kind == "attack_thug" else "Rettung"),action.cost]
	var card: HeroCard = game.turn.card
	if card.has_special() and not game.turn.get("entry", {}).get("facedown", false):
		var reason := game.special_unavailable_reason()
		var used := 1 if game.turn.special_used else 0
		_add_button("special", card.name, used, 1, reason.is_empty())
		_buttons.special.tooltip_text = card.special_text + ("\n" + reason if not reason.is_empty() else "")
		var explained := preload("res://scripts/view/glossary.gd").lines(card.special_text)
		if not explained.is_empty():
			_buttons.special.tooltip_text += "\n\n" + explained
	if not hero.equipment.is_empty():
		_equipment(hero, not _matches(actions, Equipment.KIND).is_empty())
	var plans := _matches(actions, BattlePlans.KIND)
	if not plans.is_empty():
		_add_button(BattlePlans.KIND, "Kampfplan", 0, plans.size(), true)
		_buttons[BattlePlans.KIND].tooltip_text = "\n".join(plans.map(func(a: Dictionary) -> String: return a.label))


## The equipment in front of the hero: how many cards are still face up.
func _equipment(hero: HeroState, legal: bool) -> void:
	var all := hero.equipment.size()
	_add_button(Equipment.KIND, "Ausrüstung", all - Equipment.faceup(hero).size(), all, legal)
	var lines := PackedStringArray()
	for card: EquipmentCard in hero.equipment:
		lines.append("%s · %s" % [card.name, card.text if card.faceup else card.back_text])
	_buttons[Equipment.KIND].tooltip_text = "\n\n".join(lines)


## The line below the name of the hero: what is to be done here, or who does it instead.
func _caption(own: String) -> String:
	var away := game.away_player()
	return "BOT SPIELT" if game.bot_decides() else own if away.is_empty() else away.to_upper() + " SPIELT"


func _add_button(sym: String, title: String, used: int, total: int, legal: bool) -> void:
	var btn := PreviewButton.new()
	btn.name = sym
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(236,50)
	HudSkin.button(btn,"action",18)
	btn.disabled = used >= total or not legal
	btn.toggle_mode = true
	var highlight := sym + "_highlight" if sym in [Sym.MOVE,Sym.HEROIC] else "action_selected"
	for key in ["pressed","hover_pressed"]:
		btn.add_theme_stylebox_override(key,HudSkin.panel(highlight))
	if btn.disabled:
		btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var count: Label = null
	if DockGlass.on():
		var spent := used >= total
		var parts := DockGlass.row(btn, sym, title, total-used, "" if not btn.disabled else "check" if spent else "lock",
			"GERADE NICHT" if btn.disabled and not spent and sym == Equipment.KIND else "KEIN ZIEL HIER" if btn.disabled and not spent and sym != "special" else "")
		_icons[sym] = parts.icon
		count = parts.count
	else:
		count = _old_look(btn, sym, title, total-used, used >= total)
	var icon: TextureRect = _icons[sym]
	_spent[sym] = used
	btn.tooltip_text = "%s · %d von %d verbraucht" % [title,used,total]
	var meaning := preload("res://scripts/view/glossary.gd").explain(title)
	if not meaning.is_empty():
		btn.tooltip_text += "\n" + meaning
	if not legal and used < total:
		btn.tooltip_text += "\nAn diesem Ort gibt es kein passendes Ziel."
		if WipSettings.enabled(WipSettings.TARGET_HINTS) and sym in Sym.ALL and sym != Sym.MOVE:
			var reachable := TargetHints.describe(game, TargetHints.reachable(game), sym)
			if not reachable.is_empty():
				btn.tooltip_text += "\nErreichbar:\n" + "\n".join(reachable)
	if game.locked():
		# Only to read: the explanation still opens.
		btn.button_mask = 0
		btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
	if feel.active:
		feel.add(sym, btn, icon, total-used, count)
	if feel.active and not game.locked():
		btn.mouse_entered.connect(func() -> void: _aim(_targets_of(sym)))
		btn.mouse_exited.connect(func() -> void: _aim(_targets_of(_group)))
	btn.pressed.connect(_press.bind(sym))
	_rows.add_child(btn)
	_buttons[sym] = btn


func _old_look(btn: Button, sym: String, title: String, left: int, spent: bool) -> Label:
	var wedge := "muted" if btn.disabled else sym
	HudSkin.picture(btn,HudSkin.art("wedge_"+wedge),Rect2(0,0,70,50))
	var icon := HudSkin.picture(btn,HudSkin.art(sym+"_sticker"),Rect2(3,1,49,49))
	icon.pivot_offset = icon.size*0.5
	_icons[sym] = icon
	var fg := Color("#adc2db") if btn.disabled else HudSkin.PAPER
	HudSkin.label(btn,title.to_upper(),Rect2(69,8,109,32),20,fg,HudSkin.italic)
	if btn.disabled:
		icon.modulate.a = 0.56
		HudSkin.picture(btn,HudSkin.art("check" if spent else "lock"),Rect2(197,12,24,24))
	if not btn.disabled:
		var count := HudSkin.label(btn,"×%d" % left,Rect2(184,5,44,37),23,HudSkin.PAPER,HudSkin.count_font)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return count
	return null


## WIP hand preview: the symbols a hovered hand card would give (own and shared) as
## read-only rows below the hero ribbon; symbols without a target are locked.
func show_preview(preview: Dictionary) -> void:
	if feel.active:
		_change.leave(_preview_rows)
	for row in _preview_rows:
		if is_instance_valid(row) and row.get_parent() == _rows:
			_rows.remove_child(row)
			row.queue_free()
	_preview_rows.clear()
	var choosing := visible and game.phase == GameController.Phase.HERO_PLAY
	if is_instance_valid(_state) and choosing and not game.others_decide():
		_state.text = "KARTE WÄHLEN" if preview.is_empty() else "VORSCHAU"
	if preview.is_empty() or not choosing:
		return
	var usable := PlayPreview.usable_symbols(preview.actions)
	for sym in Sym.ALL:
		var total := int(preview.pool.get(sym, 0))
		if total > 0:
			_preview_row(sym, Sym.label(sym), total, preview.shared.count(sym), sym in usable)
	var card: HeroCard = preview.card
	if card.has_special() and not preview.facedown:
		_preview_row("special", card.name, 1, 0, "special" in usable)
	if preview.ignore_one:
		var note := HudSkin.label(_rows, "ULTRON VIRUS · 1 SYMBOL ENTFÄLLT", Rect2(0,0,236,24), 16, TableStyle.GOLD)
		note.name = "Preview_note"
		note.custom_minimum_size = Vector2(236,24)
		_preview_rows.append(note)
	if feel.active:
		for i in _preview_rows.size():
			_change.enter(_preview_rows[i], i)


func _preview_row(sym: String, title: String, total: int, shared: int, legal: bool) -> void:
	var btn := PreviewButton.new()
	btn.name = "Preview_" + sym
	btn.set_meta("total", total)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.custom_minimum_size = Vector2(236,50)
	btn.disabled = not legal
	if DockGlass.on():
		var parts := DockGlass.row(btn, sym, title, total, "" if legal else "lock", "%d GETEILT" % shared if shared > 0 else "")
		if parts.count != null:
			parts.count.name = "Count"
	else:
		HudSkin.button(btn,"action",18)
		HudSkin.picture(btn,HudSkin.art("wedge_"+(sym if legal else "muted")),Rect2(0,0,70,50))
		var icon := HudSkin.picture(btn,HudSkin.art(sym+"_sticker"),Rect2(3,1,49,49))
		var fg := HudSkin.PAPER if legal else Color("#adc2db")
		HudSkin.label(btn,title.to_upper(),Rect2(69,4,109,26) if shared > 0 else Rect2(69,8,109,32),20,fg,HudSkin.italic)
		if shared > 0:
			HudSkin.label(btn,"%d GETEILT" % shared,Rect2(70,29,110,16),13,TableStyle.GOLD)
		if legal:
			var count := HudSkin.label(btn,"×%d" % total,Rect2(184,5,44,37),23,HudSkin.PAPER,HudSkin.count_font)
			count.name = "Count"
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			icon.modulate.a = 0.56
			HudSkin.picture(btn,HudSkin.art("lock"),Rect2(197,12,24,24))
	_rows.add_child(btn)
	_preview_rows.append(btn)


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
	if game.flowing and _clicks.repeats(sym):
		_buttons[sym].set_pressed_no_signal(sym == _group or (sym == Sym.MOVE and _moving))
		return
	var toggle_off := sym == _group or (sym == Sym.MOVE and _moving)
	clear_choices()
	move_requested.emit(false,false)
	if toggle_off:
		return
	feel.echo(_icons.get(sym))
	var available := _matches(game.get_actions(),sym)
	if sym == Sym.MOVE and available.size() == 1 and available[0].kind == "escape":
		_choose(available[0])
	elif sym == Sym.MOVE:
		move_requested.emit(true,false)
		available = available.filter(func(a): return a.kind != "move")
		if not available.is_empty():
			show_choices(available, sym)
	elif available.size() == 1 and available[0].kind not in ["power_up","weak_spot","reveal_threat"] and sym != Sym.WILD and available[0].get("cost",1) == 1:
		_choose(available.front())
	else:
		show_choices(available, sym)


func show_choices(actions: Array, group := "threat") -> void:
	clear_choices()
	if actions.is_empty():
		return
	_group = group
	var row := 0
	if _buttons.has(group):
		var source: Button = _buttons[group]
		row = source.get_index()
		source.set_pressed_no_signal(true)
	var anchor := roundi(_rows.position.y) + 55*row
	var row_count := mini(11,actions.size()) if _scroll else actions.size()
	var height := 38 + 44*row_count
	if _scroll:
		_scroll.size = Vector2(260,44*row_count)
		_scroll.scroll_vertical = 0
	var top := mini(anchor-29,755-height)
	_flyout.position = Vector2(284 if DockGlass.on() else 262,maxi(0,top))
	_flyout.size = Vector2(256,height)
	_connector.position.y = anchor + 8 - _flyout.position.y
	_connector.visible = _buttons.has(group) and not DockGlass.on()
	if DockGlass.on():
		DockGlass.panel(_flyout.pane, _glass_title, _flyout.size, group)
	_flyout.pivot_offset = Vector2(0, _connector.position.y)
	for action in actions:
		var b := PreviewButton.new()
		b.custom_minimum_size = Vector2(244,43)
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if game.effects.is_extra_action(action.kind):
			b.text = str(action.get("name", "")) if action.has("name") and action.kind != "attack_companion" else game.effects.action_button(action.kind)
		match action.kind:
			"move": b.text = "Ort wählen"
			"escape": b.text = "Entkommen"
			"weak_spot": b.text = "Schwachstelle · " + game.six.members[action.id].name
			"six_attack": b.text = action.label
			"reveal_threat": b.text = "Gefahr aufdecken"
			"power_up": b.text = "Power-up laden"
			"remote_action": b.text = "Fernaktion · Ziel wählen"
			"rescue": b.text = "Zivilist retten"
			"heroic_hit": b.text = "Heldentat gegen " + game.villain.name
			"journalist": b.text = "Journalist versetzen"
			"free_hostage": b.text = "Entführten retten"
			"attack_thug": b.text = Sym.label(_attack_piece(action)) + " besiegen"
			"attack_villain": b.text = game.villain.name + " angreifen"
			"attack_companion": b.text = str(action.name) + " angreifen"
			"threat": b.text = game.locations[game.active_hero().location].threat.name
			"clear_crisis": b.text = "Krise entfernen"
		if action.kind in ["attack_thug","rescue","free_hostage","threat"] and action.get("cost",1) > 1:
			b.text += "  (%d)" % action.cost
		if DockGlass.on():
			DockGlass.choice(b, group)
		else:
			HudSkin.button(b,"choice",TableStyle.fit(b.text,HudSkin.heading,19,164),HudSkin.INK)
			HudSkin.picture(b,HudSkin.art("go"),Rect2(215,12,12,19))
		_target_icon(b,action,group)
		b.tooltip_text = action.label
		if feel.active:
			feel.add_choice(b)
			b.mouse_entered.connect(func() -> void: _aim([action]))
			b.mouse_exited.connect(func() -> void: _aim(_targets_of(_group)))
		b.pressed.connect(_choose.bind(action))
		_choices.add_child(b)
	if feel.active:
		feel.unfold(_flyout, _connector, _choices.get_children())
		_aim(_targets_of(group))
	else:
		_flyout.offset_transform_enabled = false
		preload("res://scripts/view/match_ui.gd").reveal(_flyout, 0.13)


func _attack_piece(action: Dictionary) -> String:
	var tile: LocationState = game.locations[game.active_hero().location]
	return Sym.DOOMBOT if tile.matches(int(action.get("slot", -1)), Sym.DOOMBOT) else Sym.THUG


func _target_icon(btn: Button, action: Dictionary, group: String) -> void:
	var icon: Texture2D = ActionArt.ICONS[ActionArt.action_symbol(action)]
	# For direct board choices and wildcards, keep the payment symbol visible.
	if group in Sym.ACTIONS:
		match action.kind:
			"attack_thug": icon = LocationView.TOKENS[_attack_piece(action)]
			"rescue", "free_hostage": icon = LocationView.TOKENS[Sym.CIVILIAN]
			"clear_crisis": icon = preload("res://assets/textures/tokens/crisis.svg")
			"journalist": icon = preload("res://assets/textures/tokens/journalist.svg")
			"threat","attack_villain","heroic_hit","six_attack","weak_spot","attack_companion":
				var portrait := HudSkin.Portrait.new(action.get("art",action.get("id",game.villain.id)),true)
				portrait.position = Vector2(8,4)
				portrait.scale = Vector2.ONE * 0.445
				btn.add_child(portrait)
				return
	HudSkin.picture(btn,icon,Rect2(9,6,31,31))


func _choose(action: Dictionary) -> void:
	var wild := _group == Sym.WILD
	clear_choices()
	if action.kind == "move":
		move_requested.emit(true,wild)
	else:
		action.use_wild = wild
		game.perform(action)


## The symbol that has just paid for an action, as long as its button still shows it: picture
## and middle on the screen. Empty after a move or when nothing was paid.
func paid() -> Dictionary:
	if not is_visible_in_tree() or not game.turn.has("spent"):
		return {}
	for sym: String in [Sym.ATTACK, Sym.HEROIC, Sym.WILD]:
		if _icons.has(sym) and int(game.turn.spent.get(sym, 0)) > int(_spent[sym]):
			return {"symbol": sym, "texture": _icons[sym].texture, "at": _icons[sym].get_global_rect().get_center()}
	return {}


## Everything this symbol pays for, each move target included.
func _targets_of(sym: String) -> Array:
	if not _buttons.has(sym) or game.phase != GameController.Phase.HERO_ACTIONS or game.is_busy():
		return []
	return game.get_actions().filter(func(action: Dictionary) -> bool:
		var key := ActionArt.action_symbol(action)
		return key == sym or (sym == Sym.WILD and key in Sym.ACTIONS))


## The bot shows what it is about to do: the symbol slides out as when it is open, and the
## target lights up on the table.
func point(action: Dictionary) -> void:
	clear_choices()
	var sym := ActionArt.action_symbol(action)
	if sym in Sym.ACTIONS and (not _buttons.has(sym) or _buttons[sym].disabled):
		sym = Sym.WILD
	if _buttons.has(sym):
		_group = sym
		_buttons[sym].set_pressed_no_signal(true)
	_aim([action])


func _aim(actions: Array) -> void:
	if _aiming or not actions.is_empty():
		_aiming = not actions.is_empty()
		aimed.emit(actions)


func clear_choices() -> void:
	_aim([])
	_flyout.hide()
	for sym in _buttons:
		_buttons[sym].set_pressed_no_signal(sym == Sym.MOVE and _moving)
	_group = ""
	for node in _choices.get_children():
		_choices.remove_child(node)
		node.queue_free()


func set_moving(on: bool) -> void:
	_moving = on
	clear_choices()
	if _state and is_instance_valid(_state) and game.phase == GameController.Phase.HERO_ACTIONS:
		_state.text = "ZIEL WÄHLEN" if on else _caption("AKTIONEN")
		if is_instance_valid(_accent):
			_accent.visible = not on


var _preview: Array = []
var _preview_time := 0.0

func set_preview(symbols: Array) -> void:
	_preview = symbols.duplicate()

func _process(delta: float) -> void:
	_preview_time += delta
	feel.step(delta, _buttons, Sym.MOVE if _moving else _group, _pointer)
	for sym in _buttons:
		var button: Button = _buttons[sym]
		if not is_instance_valid(button) or button.disabled:
			continue
		var active: bool = sym in _preview or (sym == Sym.WILD and not _preview.is_empty())
		var badge: TextureRect = _icons[sym]
		if badge:
			if active:
				badge.scale = Vector2.ONE * (1.07 + 0.035 * sin(_preview_time * 8.0))
			elif badge.scale != Vector2.ONE:
				badge.scale = Vector2.ONE
