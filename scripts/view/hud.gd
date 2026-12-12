class_name Hud
extends CanvasLayer
## 2D-Oberflaeche: Schurken-Tableau, Missionen, Hand, Aktionen, Storyline, Protokoll.
## Wird komplett im Code aufgebaut, damit neue Bereiche leicht ergaenzt werden koennen.

signal restart_requested

const LEFT_W := 340
const RIGHT_W := 440
const BOTTOM_H := 150

var game: GameController
var _root: Control
var _log: RichTextLabel
var _info: RichTextLabel
var _villain_info: RichTextLabel
var _missions_info: RichTextLabel
var _turn_info: RichTextLabel
var _prompt: Label
var _actions_box: VBoxContainer
var _hand_title: Label
var _hand_box: VBoxContainer
var _storyline_box: HBoxContainer
var _overlay: PanelContainer
var _overlay_label: Label
var _hover_index := -1


func setup(p_game: GameController) -> void:
	game = p_game
	_build()


# ------------------------------------------------------------------ Aufbau

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Linke Spalte: Protokoll + Ortsinfo
	var left := _panel(Control.PRESET_LEFT_WIDE, LEFT_W)
	left.offset_bottom = -BOTTOM_H
	var lv := VBoxContainer.new()
	left.add_child(lv)
	lv.add_child(_title("Protokoll"))
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 13)
	_log.add_theme_font_size_override("bold_font_size", 13)
	lv.add_child(_log)
	lv.add_child(HSeparator.new())
	lv.add_child(_title("Ort (Maus darueber)"))
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.custom_minimum_size = Vector2(0, 190)
	_info.add_theme_font_size_override("normal_font_size", 13)
	_info.add_theme_font_size_override("bold_font_size", 14)
	lv.add_child(_info)
	var legend := RichTextLabel.new()
	legend.bbcode_enabled = true
	legend.fit_content = true
	legend.add_theme_font_size_override("normal_font_size", 12)
	legend.text = "[color=#e8f1ff]O Zivilist[/color]   [color=#b48ad0]O Handlanger[/color]   [color=#5aa9ff]Blau = Held[/color]   [color=#ff6b6b]Rot = Schurke[/color]"
	lv.add_child(legend)

	# Rechte Spalte: Schurke, Missionen, Zug, Aktionen, Hand
	var right := _panel(Control.PRESET_RIGHT_WIDE, RIGHT_W)
	right.offset_bottom = -BOTTOM_H
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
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
	rv.add_child(HSeparator.new())
	_hand_title = _title("Hand")
	rv.add_child(_hand_title)
	_hand_box = VBoxContainer.new()
	rv.add_child(_hand_box)

	# Unten: Storyline
	var bottom := PanelContainer.new()
	bottom.add_theme_stylebox_override("panel", _bg())
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -BOTTOM_H
	_root.add_child(bottom)
	var bv := VBoxContainer.new()
	bottom.add_child(bv)
	bv.add_child(_title("Storyline (neueste rechts)"))
	var ss := ScrollContainer.new()
	ss.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ss.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bv.add_child(ss)
	_storyline_box = HBoxContainer.new()
	_storyline_box.add_theme_constant_override("separation", 6)
	ss.add_child(_storyline_box)
	ss.get_h_scroll_bar().changed.connect(func(): ss.scroll_horizontal = int(ss.get_h_scroll_bar().max_value))

	# Spielende-Overlay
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


func _panel(preset: int, width: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _bg())
	p.set_anchors_preset(preset)
	if preset == Control.PRESET_LEFT_WIDE:
		p.offset_right = width
	else:
		p.offset_left = -width
	_root.add_child(p)
	return p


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
	l.add_theme_font_size_override("font_size", 16)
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
	show_location(_hover_index)
	_overlay.visible = game.game_over
	if game.game_over:
		_overlay_label.text = ("SIEG!\n" if game.won else "NIEDERLAGE\n") + game.game_over_reason


func _refresh_villain() -> void:
	var v := game.villain
	var s := "[b][color=#ff6b6b]%s[/color][/b]\n" % v.name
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
	match game.phase:
		GameController.Phase.HERO_PLAY:
			s += "Schritt: Karte spielen\n"
		GameController.Phase.HERO_ACTIONS:
			var pool: Dictionary = game.turn.get("pool", {})
			s += "Verfuegbare Symbole: %s\n" % Sym.dict_text(pool)
		_:
			s += "\n"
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
	for c in _hand_box.get_children():
		c.queue_free()
	_prompt.text = ""
	var h := game.active_hero()

	# Offene Entscheidung (z.B. Karte abwerfen, Ort waehlen)
	if not game.pending.is_empty():
		_prompt.text = game.pending["prompt"]
		var chooser = game.pending.get("chooser", null)
		if game.pending["kind"] == "discard" and chooser != null:
			_hand_title.text = "Hand von %s - Karte zum Abwerfen waehlen" % chooser.name
			for o_i in game.pending["options"].size():
				var card: HeroCard = chooser.hand[game.pending["options"][o_i]["card_index"]]
				_hand_box.add_child(_card_button(card, "Abwerfen", game.resolve_choice.bind(o_i)))
			return
		for o_i in game.pending["options"].size():
			var b := Button.new()
			b.text = game.pending["options"][o_i]["label"]
			b.pressed.connect(game.resolve_choice.bind(o_i))
			_actions_box.add_child(b)
		_show_hand(h, false)
		return

	var actions := game.get_actions()
	if game.phase == GameController.Phase.HERO_PLAY:
		_prompt.text = "Spiele eine Karte aus deiner Hand."
		_hand_title.text = "Hand von %s" % h.name
		for a in actions:
			if a["kind"] == "play":
				_hand_box.add_child(_card_button(h.hand[a["index"]], "Spielen", game.perform.bind(a)))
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
	_show_hand(h, false)


func _show_hand(h: HeroState, playable: bool) -> void:
	if h == null:
		return
	_hand_title.text = "Hand von %s" % h.name
	for c in h.hand:
		var btn := _card_button(c, "Spielen", Callable())
		btn.disabled = not playable
		_hand_box.add_child(btn)


func _card_button(card: HeroCard, verb: String, cb: Callable) -> Button:
	var b := Button.new()
	var text := "%s: %s\nSymbole: %s" % [verb, card.name, Sym.list_text(card.symbols)]
	if card.has_special():
		text += "\nSpezial: " + _wrap(card.special_text, 44)
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 54)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _refresh_storyline() -> void:
	for c in _storyline_box.get_children():
		c.queue_free()
	for e in game.storyline:
		var panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 12)
		if e["type"] == "villain":
			sb.bg_color = Color("#5a1f24")
			l.text = e["card"].describe()
		else:
			sb.bg_color = e["hero"].color.darkened(0.55)
			l.text = "%s\n%s\n%s" % [e["hero"].name, e["card"].name, Sym.list_text(e["card"].symbols)]
		panel.add_theme_stylebox_override("panel", sb)
		panel.custom_minimum_size = Vector2(150, 92)
		panel.add_child(l)
		_storyline_box.add_child(panel)


func show_location(i: int) -> void:
	_hover_index = i
	if i < 0 or game == null or i >= game.locations.size():
		_info.text = "-"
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
		s += "\n[color=#ffab40][b]%s: %s[/b][/color]\n" % ["Scherge" if t.henchman else "Bedrohung", t.name]
		s += "Fortschritt: %s\nAusloeser: %s\n%s\n" % [t.progress_text(), t.trigger_text(), t.text]
		s += "[color=#888888]Verdeckt: Zugende - %s[/color]" % loc.end_of_turn_text
	else:
		s += "\n[color=#81c784]Zugende-Effekt: %s[/color]" % loc.end_of_turn_text
	_info.text = s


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
