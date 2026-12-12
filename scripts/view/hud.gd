class_name Hud
extends CanvasLayer
## 2D-Oberflaeche:
##   oben           Storyline
##   rechts         Schurken-Tableau, Missionen, Zug-Info, Aktionen (+ Protokoll-Button oben rechts)
##   unten          Kartenhand als Faecher
##   Maus ueber Ort Tooltip mit Details
## Wird komplett im Code aufgebaut, damit neue Bereiche leicht ergaenzt werden koennen.

signal restart_requested

const RIGHT_W := 440
const TOP_H := 110
const HAND_H := 320
const LOG_W := 460

var game: GameController
var hand_view: HandView
var _root: Control
var _log_panel: PanelContainer
var _log: RichTextLabel
var _log_button: Button
var _villain_title: Label
var _villain_info: RichTextLabel
var _missions_info: RichTextLabel
var _turn_info: RichTextLabel
var _prompt: Label
var _actions_box: VBoxContainer
var _storyline_box: HBoxContainer
var _tooltip: PanelContainer
var _tooltip_text: RichTextLabel
var _overlay: PanelContainer
var _overlay_label: Label
var _hover_index := -1


func setup(p_game: GameController) -> void:
	game = p_game
	_build()


## Von der HUD verdeckte Raender (fuer die Kamera-Zentrierung des Bretts).
func screen_margins() -> Dictionary:
	return {"left": 0.0, "right": float(RIGHT_W), "top": float(TOP_H), "bottom": 175.0}


# ------------------------------------------------------------------ Aufbau

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_storyline()
	_build_hand()
	_build_right_panel()
	_build_log()
	_build_tooltip()
	_build_overlay()


func _build_storyline() -> void:
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _bg())
	top.anchor_left = 0
	top.anchor_right = 1
	top.offset_right = -RIGHT_W
	top.offset_bottom = TOP_H
	_root.add_child(top)
	var bv := VBoxContainer.new()
	top.add_child(bv)
	bv.add_child(_title("Storyline (neueste rechts)"))
	var ss := ScrollContainer.new()
	ss.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ss.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bv.add_child(ss)
	_storyline_box = HBoxContainer.new()
	_storyline_box.add_theme_constant_override("separation", 6)
	ss.add_child(_storyline_box)
	ss.get_h_scroll_bar().changed.connect(func(): ss.scroll_horizontal = int(ss.get_h_scroll_bar().max_value))


func _build_hand() -> void:
	hand_view = HandView.new()
	hand_view.anchor_left = 0
	hand_view.anchor_right = 1
	hand_view.anchor_top = 1
	hand_view.anchor_bottom = 1
	hand_view.offset_right = -RIGHT_W
	hand_view.offset_top = -HAND_H
	_root.add_child(hand_view)


func _build_right_panel() -> void:
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", _bg())
	right.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_left = -RIGHT_W
	_root.add_child(right)
	var outer := VBoxContainer.new()
	right.add_child(outer)

	# Kopfzeile: Schurkenname + kleiner Protokoll-Button oben rechts
	var header := HBoxContainer.new()
	outer.add_child(header)
	_villain_title = Label.new()
	_villain_title.add_theme_font_size_override("font_size", 20)
	_villain_title.add_theme_color_override("font_color", Color("#ff6b6b"))
	_villain_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_villain_title)
	_log_button = Button.new()
	_log_button.text = "Protokoll"
	_log_button.toggle_mode = true
	_log_button.tooltip_text = "Protokoll ein-/ausblenden"
	_log_button.add_theme_font_size_override("font_size", 13)
	_log_button.toggled.connect(func(on): _log_panel.visible = on)
	header.add_child(_log_button)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 6)
	scroll.add_child(rv)
	_villain_info = _rich(rv)
	rv.add_child(HSeparator.new())
	_missions_info = _rich(rv)
	rv.add_child(HSeparator.new())
	_turn_info = _rich(rv)
	_prompt = Label.new()
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.add_theme_color_override("font_color", Color("#ffd54f"))
	_prompt.add_theme_font_size_override("font_size", 16)
	rv.add_child(_prompt)
	_actions_box = VBoxContainer.new()
	rv.add_child(_actions_box)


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
	_log.add_theme_font_size_override("normal_font_size", 13)
	_log.add_theme_font_size_override("bold_font_size", 13)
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
	_tooltip_text.add_theme_font_size_override("normal_font_size", 13)
	_tooltip_text.add_theme_font_size_override("bold_font_size", 14)
	_tooltip.add_child(_tooltip_text)


func _build_overlay() -> void:
	_overlay = PanelContainer.new()
	var osb := _bg()
	osb.border_color = Color("#ffd54f")
	osb.set_border_width_all(3)
	_overlay.add_theme_stylebox_override("panel", osb)
	_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_overlay.custom_minimum_size = Vector2(520, 220)
	_overlay.position = Vector2(-260, -110)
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
	r.add_theme_font_size_override("bold_font_size", 15)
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
	_villain_title.text = v.name
	var s := ""
	if game.can_damage_villain():
		s += "Lebenspunkte: [b]%d/%d[/b]  [color=#81c784](verwundbar)[/color]\n" % [v.health, v.max_health]
	elif game.villain_damageable:
		s += "Lebenspunkte: %d/%d  [color=#ffab40](geschuetzt durch Bedrohung)[/color]\n" % [v.health, v.max_health]
	else:
		s += "Lebenspunkte: %d/%d  [color=#aaaaaa](erst nach 2 Missionen angreifbar)[/color]\n" % [v.health, v.max_health]
	if v.plot_max > 0:
		s += "%s: [b]%d/%d[/b]\n" % [v.plot_name, v.plot_value, v.plot_max]
	s += "Masterplan-Deck: %d Karten | Zug nach je %d Heldenkarten (%d/%d)\n" % [v.deck.size(), game.villain_interval, game.hero_cards_since_villain, game.villain_interval]
	s += "[color=#ffd54f]BAM![/color] %s\n" % v.bam_text
	s += "[color=#ffab40]Ueberlauf:[/color] %s" % v.overflow_text
	_villain_info.text = s


func _refresh_missions() -> void:
	var s := "[b]Missionen[/b] (%d erfuellt)\n" % game.missions_completed
	for m in game.missions:
		var mark := "[color=#81c784]ERFUELLT[/color]" if m["complete"] else "%d/%d" % [m["progress"], m["slots"]]
		s += "- %s: %s\n" % [m["name"], mark]
	_missions_info.text = s.strip_edges()


func _refresh_turn() -> void:
	var h := game.active_hero()
	if h == null:
		_turn_info.text = ""
		return
	var s := "[b]Am Zug: [color=#%s]%s[/color][/b]  (Ort: %s)\n" % [h.color.to_html(false), h.name, game.locations[h.location].name]
	if game.phase == GameController.Phase.HERO_ACTIONS:
		s += "Verfuegbare Symbole: %s\n" % Sym.dict_text(game.turn.get("pool", {}))
	if h.total_tokens() > 0:
		s += "Aktionsmarker: %s\n" % Sym.dict_text(h.tokens)
	for other in game.heroes:
		s += "[color=#%s]%s[/color]: %d Handkarten, %d im Deck%s%s\n" % [
			other.color.to_html(false), other.name, other.hand.size(), other.deck.size(),
			" [color=#ff6666]K.O.[/color]" if other.ko else "",
			" [color=#80deea]unverwundbar[/color]" if other.invulnerable else ""]
	_turn_info.text = s.strip_edges()


func _refresh_actions_and_hand() -> void:
	for c in _actions_box.get_children():
		c.queue_free()
	_prompt.text = ""
	var h := game.active_hero()

	# Offene Entscheidung (z.B. Karte abwerfen, Ort waehlen)
	if not game.pending.is_empty():
		_prompt.text = game.pending["prompt"]
		var chooser = game.pending.get("chooser", null)
		if game.pending["kind"] == "discard" and chooser != null:
			_prompt.text += "\n(Karte unten in der Hand anklicken)"
			hand_view.show_hand(chooser.hand, chooser.color,
				"%s muss eine Karte abwerfen" % chooser.name, "Klicken zum Abwerfen", _discard_index)
			return
		for o_i in game.pending["options"].size():
			var b := Button.new()
			b.text = game.pending["options"][o_i]["label"]
			b.pressed.connect(game.resolve_choice.bind(o_i))
			_actions_box.add_child(b)
		_show_hand_readonly(h)
		return

	if game.game_over or h == null:
		hand_view.show_hand([], Color.WHITE, "", "", Callable())
		return

	var actions := game.get_actions()
	if game.phase == GameController.Phase.HERO_PLAY:
		_prompt.text = "Spiele eine Karte aus deiner Hand (unten anklicken)."
		hand_view.show_hand(h.hand, h.color, "Hand von %s - Karte ausspielen" % h.name, "Klicken zum Ausspielen", _play_index)
		return
	if game.phase == GameController.Phase.HERO_ACTIONS:
		_prompt.text = "Symbole einsetzen (Bewegung auch per Klick auf einen Ort)."
	for a in actions:
		var b := Button.new()
		b.text = _wrap(a["label"], 52)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(game.perform.bind(a))
		if a["kind"] == "end_turn":
			b.add_theme_color_override("font_color", Color("#9fb4d8"))
		_actions_box.add_child(b)
	_show_hand_readonly(h)


func _show_hand_readonly(h: HeroState) -> void:
	if h == null:
		return
	hand_view.show_hand(h.hand, h.color, "Hand von %s" % h.name, "", Callable())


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
	for c in _storyline_box.get_children():
		c.queue_free()
	for e in game.storyline:
		var panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 11)
		if e["type"] == "villain":
			sb.bg_color = Color("#5a1f24")
			l.text = e["card"].describe()
		else:
			sb.bg_color = e["hero"].color.darkened(0.55)
			l.text = "%s\n%s\n%s" % [e["hero"].name, e["card"].name, Sym.list_text(e["card"].symbols)]
		panel.add_theme_stylebox_override("panel", sb)
		panel.custom_minimum_size = Vector2(135, 70)
		panel.add_child(l)
		_storyline_box.add_child(panel)


# ------------------------------------------------------------------ Orts-Tooltip

func show_location(i: int) -> void:
	_hover_index = i
	if i < 0 or game == null or i >= game.locations.size():
		hide_location(i)
		return
	var loc: LocationState = game.locations[i]
	var s := "[b]%s[/b]  (%d/%d Plaetze)\n" % [loc.name, loc.tokens.size(), loc.slots]
	s += "Zivilisten: %d | Handlanger: %d\n" % [loc.count(Sym.CIVILIAN), loc.count(Sym.THUG)]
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
		s += "[color=#888888]Verdeckter Zugende-Effekt: %s[/color]" % loc.end_of_turn_text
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
