class_name Hud
extends CanvasLayer
## Storyline, Kartenhand und Tableau. Alle Entscheidungen laufen über das Spiel.

signal restart_requested
signal camera_reset
signal inspect_requested(index: int)

const RIGHT_W := 382
const TOP_H := 84
const HAND_H := 320
const LOG_W := 460
const MISSION_ICONS := {
	"civilian": LocationView.TOKENS[Sym.CIVILIAN], "thug": LocationView.TOKENS[Sym.THUG],
	"threat": preload("res://assets/textures/skull.svg")
}
const MISSION_COLORS := {
	"civilian": Color("#5fc6ff"), "thug": Color("#ff6767"), "threat": Color("#ffb44c")
}

var game: GameController
var hand_view: HandView
var _root: Control
var _log_panel: PanelContainer
var _log: RichTextLabel
var _log_button: Button
var _villain_info: RichTextLabel
var _health: HBoxContainer
var _hp_label: Label
var _missions_box: VBoxContainer
var _missions_title: Label
var _team: VBoxContainer
var _turn_info: RichTextLabel
var _prompt: Label
var _actions_box: VBoxContainer
var _storyline_box: HBoxContainer
var _story_number: Label
var _tooltip: PanelContainer
var _tooltip_text: RichTextLabel
var _overlay: PanelContainer
var _overlay_label: Label
var _hover_index := -1


func setup(p_game: GameController) -> void:
	game = p_game
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = TableStyle.theme()
	add_child(_root)
	_build_storyline()
	_build_help()
	_build_hand()
	_build_right_panel()
	_build_log()
	_build_tooltip()
	_build_overlay()


func screen_margins() -> Dictionary:
	return {"left": 0.0, "right": float(RIGHT_W), "top": float(TOP_H), "bottom": HandView.VISIBLE_HEIGHT+12.0}


func _build_storyline() -> void:
	var top := PanelContainer.new()
	var bg := TableStyle.panel(Color("#0c1a2a"), 6)
	bg.border_color = TableStyle.RULE
	bg.border_width_bottom = 2
	bg.content_margin_left = 22
	top.add_theme_stylebox_override("panel", bg)
	top.anchor_right = 1
	top.offset_right = -RIGHT_W
	top.offset_bottom = TOP_H
	_root.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	top.add_child(row)
	var brand := VBoxContainer.new()
	brand.alignment = BoxContainer.ALIGNMENT_CENTER
	brand.add_theme_constant_override("separation", -9)
	var logo := TableStyle.title(" MARVEL ", 25)
	logo.add_theme_stylebox_override("normal", TableStyle.panel(Color("#df2437")))
	brand.add_child(logo)
	brand.add_child(TableStyle.title("UNITED", 30))
	row.add_child(brand)
	row.add_child(VSeparator.new())
	var track := VBoxContainer.new()
	track.alignment = BoxContainer.ALIGNMENT_CENTER
	track.add_theme_constant_override("separation", 0)
	row.add_child(track)
	track.add_child(TableStyle.title("STORYLINE", 22))
	_story_number = TableStyle.title("", 15, TableStyle.MUTED)
	track.add_child(_story_number)
	var ss := ScrollContainer.new()
	ss.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ss.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ss)
	_storyline_box = HBoxContainer.new()
	_storyline_box.add_theme_constant_override("separation", 8)
	_storyline_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ss.add_child(_storyline_box)
	ss.get_h_scroll_bar().changed.connect(func(): ss.scroll_horizontal = int(ss.get_h_scroll_bar().max_value))


func _build_help() -> void:
	var help := VBoxContainer.new()
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.offset_left = 22
	help.offset_top = -138
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(help)
	for s in ["Ziehen   ·   Brett drehen", "Mausrad   ·   Zoom", "Rechtsklick   ·   Ortsansicht", "Alt + Ziehen   ·   Figuren drehen"]:
		var l := TableStyle.title(s,16,TableStyle.MUTED)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		help.add_child(l)
	var reset := Button.new()
	reset.text = "R    Gesamtansicht"
	reset.pressed.connect(func(): camera_reset.emit())
	reset.add_theme_font_size_override("font_size",15)
	help.add_child(reset)


func _build_hand() -> void:
	hand_view = HandView.new()
	hand_view.anchor_right = 1
	hand_view.anchor_top = 1
	hand_view.anchor_bottom = 1
	hand_view.offset_right = -RIGHT_W
	hand_view.offset_top = -HAND_H
	_root.add_child(hand_view)


func _build_right_panel() -> void:
	var right := PanelContainer.new()
	var bg := TableStyle.panel(Color("#101e30"), 18)
	bg.border_color = TableStyle.RULE
	bg.border_width_left = 2
	right.add_theme_stylebox_override("panel", bg)
	right.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_left = -RIGHT_W
	_root.add_child(right)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation",12)
	right.add_child(outer)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",12)
	outer.add_child(header)
	header.add_child(_portrait(game.villain, 65))
	var name_label := TableStyle.title(game.villain.name.to_upper(),36)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)
	_log_button = Button.new()
	_log_button.text = "Protokoll"
	_log_button.toggle_mode = true
	_log_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_log_button.toggled.connect(func(on): _log_panel.visible = on)
	header.add_child(_log_button)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 10)
	scroll.add_child(rv)
	_hp_label = TableStyle.title("",18,Color("#ff8588"))
	rv.add_child(_hp_label)
	_health = HBoxContainer.new()
	rv.add_child(_health)
	_villain_info = _rich(rv)
	_rule(rv)
	_missions_title = TableStyle.title("",24)
	rv.add_child(_missions_title)
	_missions_box = VBoxContainer.new()
	_missions_box.add_theme_constant_override("separation", 12)
	rv.add_child(_missions_box)
	_rule(rv)
	rv.add_child(TableStyle.title("HELDEN",24))
	_team = VBoxContainer.new()
	_team.add_theme_constant_override("separation", 6)
	rv.add_child(_team)
	_turn_info = _rich(rv)
	_prompt = TableStyle.title("",21,TableStyle.GOLD)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_prompt)
	_actions_box = VBoxContainer.new()
	_actions_box.add_theme_constant_override("separation", 6)
	rv.add_child(_actions_box)


func _portrait(actor, width: int) -> TextureRect:
	var portrait := TableStyle.icon(TableStyle.PORTRAITS.get(actor.id),width)
	portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	portrait.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	portrait.tooltip_text = "Standort von %s ansehen" % actor.name
	portrait.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			inspect_requested.emit(actor.location)
	)
	return portrait


func _rule(parent: Control) -> void:
	var rule := ColorRect.new()
	rule.color = TableStyle.RULE
	rule.custom_minimum_size.y = 2
	parent.add_child(rule)


func _clear(box: Control) -> void:
	for node in box.get_children():
		box.remove_child(node)
		node.queue_free()


func _bar(box: HBoxContainer, current: int, total: int, tint: Color, h: int) -> void:
	_clear(box)
	box.add_theme_constant_override("separation", 3)
	for i in total:
		var pip := ColorRect.new()
		pip.custom_minimum_size.y = h
		pip.color = tint if i < current else Color("#30465e")
		pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(pip)


func _build_log() -> void:
	_log_panel = PanelContainer.new()
	var sb := _bg()
	sb.border_color = Color("#9fb4d8")
	_log_panel.add_theme_stylebox_override("panel", sb)
	_log_panel.anchor_left = 1
	_log_panel.anchor_right = 1
	_log_panel.anchor_top = 0
	_log_panel.anchor_bottom = 0.6
	_log_panel.offset_left = -RIGHT_W - LOG_W - 6
	_log_panel.offset_right = -RIGHT_W - 6
	_log_panel.offset_top = 6
	_log_panel.visible = false
	_root.add_child(_log_panel)
	var v := VBoxContainer.new()
	_log_panel.add_child(v)
	v.add_child(_title("Protokoll"))
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 14)
	_log.add_theme_font_size_override("bold_font_size", 16)
	v.add_child(_log)


func _build_tooltip() -> void:
	_tooltip = PanelContainer.new()
	var sb := _bg()
	sb.border_color = Color("#ffd54f")
	_tooltip.add_theme_stylebox_override("panel", sb)
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.visible = false
	_tooltip.custom_minimum_size = Vector2(330, 0)
	_root.add_child(_tooltip)
	_tooltip_text = RichTextLabel.new()
	_tooltip_text.bbcode_enabled = true
	_tooltip_text.fit_content = true
	_tooltip_text.custom_minimum_size = Vector2(314, 0)
	_tooltip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_text.add_theme_font_size_override("normal_font_size", 14)
	_tooltip_text.add_theme_font_size_override("bold_font_size", 17)
	_tooltip.add_child(_tooltip_text)


func _build_overlay() -> void:
	_overlay = PanelContainer.new()
	var osb := _bg()
	osb.border_color = Color("#ffd54f")
	osb.set_border_width_all(3)
	_overlay.add_theme_stylebox_override("panel", osb)
	_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_overlay.custom_minimum_size = Vector2(520, 220)
	_overlay.offset_left = -260
	_overlay.offset_right = 260
	_overlay.offset_top = -110
	_overlay.offset_bottom = 110
	_overlay.visible = false
	_root.add_child(_overlay)
	var ov := VBoxContainer.new()
	ov.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay.add_child(ov)
	_overlay_label = Label.new()
	_overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_label.add_theme_font_size_override("font_size", 26)
	ov.add_child(_overlay_label)
	var again := Button.new()
	again.text = "Neues Spiel"
	again.pressed.connect(func(): restart_requested.emit())
	ov.add_child(again)


func _bg() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.13, 0.94)
	sb.set_content_margin_all(8)
	sb.border_color = Color("#2c3650")
	sb.set_border_width_all(1)
	return sb


func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color("#9fb4d8"))
	return l


func _rich(parent: Control) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.add_theme_font_size_override("normal_font_size", 14)
	r.add_theme_font_size_override("bold_font_size", 18)
	parent.add_child(r)
	return r


# ------------------------------------------------------------------ Aktualisieren

func refresh() -> void:
	if game == null:
		return
	_log.text = "\n".join(game.log_lines)
	_refresh_villain()
	_refresh_missions()
	_refresh_turn()
	_refresh_actions_and_hand()
	_refresh_storyline()
	if _hover_index >= 0:
		show_location(_hover_index)
	_overlay.visible = game.game_over
	if game.game_over:
		_overlay_label.text = ("SIEG!\n" if game.won else "NIEDERLAGE\n") + game.game_over_reason


func _refresh_villain() -> void:
	var v := game.villain
	_hp_label.text = "LEBEN   %d / %d" % [v.health, v.max_health]
	_bar(_health, v.health, v.max_health, Color("#f74c58"), 10)
	var s := ""
	if game.can_damage_villain():
		s += "[color=#81e6a3]Verwundbar[/color]"
	elif game.villain_damageable:
		s += "Durch eine Bedrohung geschützt"
	else:
		s += "Nach zwei Missionen angreifbar"
	if v.plot_max > 0:
		s += "\n[color=#ff8d8a]%s  %d / %d[/color]      Masterplan  %d Karten" % [v.plot_name, v.plot_value, v.plot_max, v.deck.size()]
	s += "\nNächster Schurkenzug   %d / %d Heldenkarten" % [game.hero_cards_since_villain, game.villain_interval]
	s += "\n\n[color=#ffd269][b]BAM![/b][/color]   %s\n[color=#ff9584][b]ÜBERLAUF[/b][/color]   %s" % [v.bam_text,v.overflow_text]
	_villain_info.tooltip_text = "%s\n%s" % [v.bam_text,v.overflow_text]
	if game.phase == GameController.Phase.HERO_ACTIONS or not game.pending.is_empty():
		s = "%s   %d/%d      Masterplan   %d      Heldenkarten   %d/%d" % [
			v.plot_name,v.plot_value,v.plot_max,v.deck.size(),game.hero_cards_since_villain,game.villain_interval]
		if game.can_damage_villain():
			s += "\n[color=#81e6a3]Verwundbar[/color]"
		elif game.villain_damageable:
			s += "\nDurch eine Bedrohung geschützt"
	_villain_info.text = s


func _refresh_missions() -> void:
	_missions_title.text = "MISSIONEN    %d / %d" % [game.missions_completed, game.missions.size()]
	_clear(_missions_box)
	for m in game.missions:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_missions_box.add_child(row)
		var icon := TableStyle.icon(MISSION_ICONS.get(m.counter), 33)
		if m.counter == "threat":
			icon.modulate = MISSION_COLORS.threat
		row.add_child(icon)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(vb)
		var label := Label.new()
		label.text = m.name
		vb.add_child(label)
		var bar := HBoxContainer.new()
		vb.add_child(bar)
		var tint: Color = MISSION_COLORS.get(m.counter, TableStyle.MUTED)
		_bar(bar, m.progress, m.slots, tint, 6)
		row.add_child(TableStyle.title("%d / %d" % [m.progress,m.slots],19,Color("#78f6b6") if m.complete else tint))


func _refresh_turn() -> void:
	var h := game.active_hero()
	_clear(_team)
	for other in game.heroes:
		var active: bool = other == h and not game.game_over
		var panel := PanelContainer.new()
		var bg := TableStyle.panel(Color("#203a54") if active else Color("#14283d"), 7, 5)
		bg.border_width_left = 4
		bg.border_color = TableStyle.GOLD if active else TableStyle.RULE
		panel.add_theme_stylebox_override("panel", bg)
		_team.add_child(panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		panel.add_child(row)
		row.add_child(_portrait(other,51))
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation",0)
		row.add_child(vb)
		var state := "    AM ZUG" if active else ""
		if other.ko:
			state = "    K.O."
		elif other.invulnerable:
			state += "    GESCHÜTZT"
		vb.add_child(TableStyle.title(other.name.to_upper()+state,19, TableStyle.GOLD if active else other.color))
		var loc: LocationState = game.locations[other.location]
		vb.add_child(TableStyle.title("%02d   %s" % [loc.index+1, loc.name],15, TableStyle.MUTED))
		row.add_child(TableStyle.title("Hand  %d\nDeck  %d" % [other.hand.size(),other.deck.size()],15))
	_turn_info.text = ""
	if h != null and game.phase == GameController.Phase.HERO_ACTIONS:
		_turn_info.text = "Symbole   %s" % Sym.dict_text(game.turn.get("pool", {}))
	if h != null and h.total_tokens() > 0:
		_turn_info.text += "\nAktionsmarker   %s" % Sym.dict_text(h.tokens)
	for target in game.crisis_tokens:
		_turn_info.text += "\nKrise bei %s   ×%d" % [target.name, game.crisis_tokens[target]]
	_turn_info.visible = not _turn_info.text.is_empty()


func _refresh_actions_and_hand() -> void:
	_clear(_actions_box)
	_prompt.text = ""
	var h := game.active_hero()

	# Offene Entscheidung (z.B. Karte abwerfen, Ort waehlen)
	if not game.pending.is_empty():
		_prompt.text = game.pending["prompt"]
		var chooser = game.pending.get("chooser", null)
		if game.pending["kind"] in ["discard", "hand"] and chooser != null:
			_prompt.text += "\n(Karte unten in der Hand anklicken)"
			hand_view.show_hand(chooser.hand, chooser.color,
				"Abwerfen" if game.pending.kind == "discard" else "Auswählen", _discard_index)
			return
		for o_i in game.pending["options"].size():
			var b := Button.new()
			var option: Dictionary = game.pending.options[o_i]
			b.text = _wrap(option.label, 35)
			b.tooltip_text = option.get("details", "")
			b.pressed.connect(game.resolve_choice.bind(o_i))
			_actions_box.add_child(b)
		_show_hand_readonly(h)
		return

	if game.game_over or h == null:
		hand_view.show_hand([], Color.WHITE, "", Callable())
		return

	var actions := game.get_actions()
	if game.phase == GameController.Phase.HERO_PLAY:
		_prompt.text = "Spiele eine Karte aus deiner Hand."
		hand_view.show_hand(h.hand, h.color, "Ausspielen", _play_index)
		return
	if game.phase == GameController.Phase.HERO_ACTIONS:
		_prompt.text = "Wähle deine nächste Aktion."
	for a in actions:
		var b := Button.new()
		b.text = _wrap(a["label"], 35)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(game.perform.bind(a))
		if a["kind"] == "end_turn":
			b.add_theme_color_override("font_color", Color("#70f4ce") if a.get("use_location",false) else TableStyle.MUTED)
		_actions_box.add_child(b)
	_show_hand_readonly(h)


func _show_hand_readonly(h: HeroState) -> void:
	if h == null:
		return
	hand_view.show_hand(h.hand, h.color, "", Callable())


func _play_index(i: int) -> void:
	for a in game.get_actions():
		if a["kind"] == "play" and int(a["index"]) == i:
			game.perform(a)
			return


func _discard_index(i: int) -> void:
	var opts: Array = game.pending.get("options", [])
	for o_i in opts.size():
		if int(opts[o_i].get("card_index", -1)) == i:
			game.resolve_choice(o_i)
			return


func _refresh_storyline() -> void:
	_clear(_storyline_box)
	_story_number.text = "%02d KARTEN" % game.storyline.size() if game.storyline.size() != 1 else "01 KARTE"
	for i in game.storyline.size():
		var entry: Dictionary = game.storyline[i]
		var enemy: bool = entry.type == "villain"
		var actor = game.villain if enemy else entry.hero
		var text: String = ("Bewegung %d" % entry.card.move) if enemy else Sym.list_text(entry.card.symbols)
		if enemy and entry.card.bam:
			text += "    BAM!"
		var panel := PanelContainer.new()
		var bg := TableStyle.panel(Color("#3a1c2a") if enemy else Color("#142f47"), 5, 4)
		bg.border_width_left = 4
		bg.border_color = actor.color
		panel.add_theme_stylebox_override("panel", bg)
		_storyline_box.add_child(panel)
		var row := HBoxContainer.new()
		panel.add_child(row)
		row.add_child(TableStyle.icon(TableStyle.PORTRAITS.get(actor.id), 44))
		var captions := VBoxContainer.new()
		captions.add_theme_constant_override("separation",-2)
		captions.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(captions)
		captions.add_child(TableStyle.title("%02d    %s" % [i+1,entry.card.name.to_upper()],18))
		captions.add_child(TableStyle.title(text,15, Color("#ff9393") if enemy else actor.color))
		panel.tooltip_text = actor.name + "\n" + entry.card.describe()


# ------------------------------------------------------------------ Orts-Tooltip

func show_location(i: int) -> void:
	_hover_index = i
	if i < 0 or game == null or i >= game.locations.size():
		hide_location(i)
		return
	var loc: LocationState = game.locations[i]
	var s := "[b]%s[/b]  (%d/%d Plätze)\n" % [loc.name, loc.tokens.size(), loc.slots]
	s += "[color=#65cfff]Zivilisten  %d[/color]    [color=#ff7d79]Handlanger  %d[/color]\n" % [loc.count(Sym.CIVILIAN), loc.count(Sym.THUG)]
	var here: PackedStringArray = []
	for h in game.heroes:
		if h.location == i:
			here.append(h.name)
	if game.villain.location == i:
		here.append(game.villain.name)
	if not here.is_empty():
		s += "Anwesend: %s\n" % ", ".join(here)
	if loc.has_active_threat():
		var t := loc.threat
		s += "[color=#ffab40][b]%s: %s[/b][/color] (%s)\n" % ["Scherge" if t.henchman else "Bedrohung", t.name, t.progress_text()]
		s += "%s: %s\n" % [t.trigger_text(), t.text]
		s += "[color=#b2c4d8]Nach Beseitigung der Bedrohung zum Zugende: %s[/color]" % loc.end_of_turn_text
	else:
		s += "[color=#81c784]Zugende-Effekt: %s[/color]" % loc.end_of_turn_text
	_tooltip_text.text = s
	_tooltip.visible = true
	_tooltip.reset_size()


func hide_location(i: int) -> void:
	if i == _hover_index or i < 0:
		_hover_index = -1
		_tooltip.visible = false


func _process(_delta: float) -> void:
	if _tooltip != null and _tooltip.visible:
		var vp := _root.get_viewport_rect().size
		var pos := _root.get_viewport().get_mouse_position() + Vector2(18, 18)
		pos.x = minf(pos.x, vp.x - _tooltip.size.x - 4)
		pos.y = minf(pos.y, vp.y - _tooltip.size.y - 4)
		_tooltip.position = pos


static func _wrap(text: String, width: int) -> String:
	var words := text.split(" ")
	var lines: PackedStringArray = []
	var line := ""
	for w in words:
		if line.length() + w.length() + 1 > width and line != "":
			lines.append(line)
			line = w
		else:
			line = w if line == "" else line + " " + w
	if line != "":
		lines.append(line)
	return "\n".join(lines)
