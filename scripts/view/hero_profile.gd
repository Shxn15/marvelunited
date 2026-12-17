extends Control
## The center column is a view of one hero. It never mutates the selected team.
const Draft := preload("res://scripts/view/hero_skin.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Breakdown := preload("res://scripts/view/hero_breakdown.gd")
const Piece := preload("res://scripts/view/hero_showpiece.gd")

var piece := Piece.new()
var action: Button
var cards: Button
var favorite: Button
var current: Breakdown
var _title: Label
var _origin: Label
var _byline: Label
var _role: Label
var _deck: Label
var _features: Label
var _description: Label
var _total: Label
var _watermark: Label
var _special_label: Label
var _specials: Array[SpecialPanel] = []
var _rows: Array[SymbolRow] = []
var _enter: Tween


func build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_watermark = Draft.label(self, "", Rect2(-7,13,735,270),224,Color("#ffffff00"),Draft.title)
	_watermark.add_theme_constant_override("outline_size", 2)
	_watermark.add_theme_color_override("font_outline_color", Color("#b5e5ff18"))
	Layout.place(self, piece, Rect2(0,0,708,568))
	piece.build()
	HudSkin.mark(self,Vector2(2,12), Draft.GOLD)
	_origin = Draft.label(self,"",Rect2(31,2,305,26),16,Draft.PALE)
	_title = Draft.label(self,"",Rect2(0,26,345,115),80,Draft.WHITE,Draft.title)
	_title.add_theme_color_override("font_shadow_color",Color("#020a19be"))
	_title.add_theme_constant_override("shadow_offset_x", 2)
	_title.add_theme_constant_override("shadow_offset_y", 5)
	_title.add_theme_constant_override("line_spacing", -10)
	_role = Draft.label(self,"",Rect2(0,149,116,29),16,Draft.WHITE,Draft.bold,true)
	_deck = _chip(124, 95)
	_features = _chip(227, 101)
	_description = Draft.label(self,"",Rect2(1,190,333,59),15,Draft.WHITE,Draft.body)
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_byline = Draft.label(self,"",Rect2(1,248,335,24),15,Draft.GOLD)
	Draft.label(self,"SYMBOLE IM DECK",Rect2(0,287,194,25),17,Draft.WHITE)
	_total = Draft.label(self,"",Rect2(176,287,154,25),15,Draft.PALE)
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in Breakdown.SYMBOLS.size():
		var row := SymbolRow.new()
		Layout.place(self, row, Rect2(0,316+i*37,330,35))
		row.setup(i)
		_rows.append(row)
	action = Draft.button(self,"",Rect2(0,481,174,53),19,"gold")
	cards = Draft.button(self,"KARTEN",Rect2(182,481,94,53),18)
	cards.tooltip_text = "Alle Karten dieses Helden ansehen"
	favorite = Draft.button(self,"☆",Rect2(284,481,48,53),24)
	favorite.add_theme_font_override("font",ThemeDB.fallback_font)
	_special_label = Draft.label(self,"",Rect2(0,558,695,28),17,Draft.PALE)
	for i in 3:
		var special := SpecialPanel.new()
		add_child(special)
		special.setup()
		_specials.append(special)


func _chip(x: int, width: int) -> Label:
	var chip := Draft.label(self,"",Rect2(x,149,width,29),15,Draft.PALE,Draft.bold,true)
	chip.add_theme_stylebox_override("normal",Draft.panel(Color("#123454dc"), Color("#548cb855"),5))
	return chip


func present(hero: Breakdown, preview: Texture2D, order: int, next: int, starred: bool) -> void:
	visible = hero != null
	if not hero:
		current = null
		return
	if current != hero:
		current = hero
		_populate()
	piece.present(hero, preview, order)
	var primary := order == 0 and next > 0
	if primary != bool(action.get_meta("gold",true)):
		Draft.style(action,19,"gold" if primary else "")
		action.set_meta("gold",primary)
	action.disabled = not primary and order == 0
	action.text = "TEAM VOLL" if action.disabled else ("+  INS TEAM   ·   ZUG %d" % next if primary else "IM TEAM   ·   ZUG %d" % order)
	action.tooltip_text = "Entferne zuerst einen Helden." if action.disabled else ("Hinzufügen" if primary else "Aus dem Team entfernen")
	favorite.text = "★" if starred else "☆"
	favorite.tooltip_text = "Favorit entfernen (F)" if starred else "Als Favorit markieren (F)"
	for key in ["font_color","font_hover_color","font_focus_color"]:
		favorite.add_theme_color_override(key,Draft.GOLD if starred else Draft.WHITE)


func _populate() -> void:
	var hero := current
	Draft.fit(_origin,hero.origin,16)
	var name_text := hero.title
	var fs := 80
	if Draft.title.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,62).x > 331:
		var split := name_text.rfind(" ")
		if split > 0:
			name_text = name_text.left(split) + "\n" + name_text.substr(split+1)
			fs = 51
	for line in name_text.split("\n"):
		fs = TableStyle.fit(line,Draft.title,fs,331)
	_title.text = name_text
	_title.add_theme_font_size_override("font_size",fs)
	_watermark.text = hero.title
	_role.text = Breakdown.ROLES[hero.role]
	_role.add_theme_stylebox_override("normal", Draft.panel(Draft.INK.lerp(hero.tint,0.40),hero.tint.lightened(0.18),6))
	_deck.text = "%d KARTEN" % hero.cards
	_features.text = "%d SPEZIAL" % hero.special_count
	_description.text = Breakdown.HINTS[hero.role]
	var tags := PackedStringArray([hero.strength()])
	if hero.total() >= 19:
		tags.append("Viele Symbole")
	if hero.exclusive:
		tags.append("Kickstarter-exklusiv")
	Draft.fit(_byline, "   /   ".join(tags), 15)
	_total.text = "%d GESAMT" % hero.total()
	for i in _rows.size():
		_rows[i].update_count(hero)
	_special_label.text = "SPEZIALKARTEN"
	if hero.specials.size() > 3:
		_special_label.text += "    /    3 VON %d    ·    ALLE UNTER KARTEN" % hero.specials.size()
	_special_label.visible = not hero.specials.is_empty()
	var columns := clampi(hero.specials.size(),1,3)
	var width := floori(718.0/columns)-10
	for i in _specials.size():
		var panel := _specials[i]
		panel.visible = i < hero.specials.size()
		if panel.visible:
			panel.position = Vector2(i*(width+10),592)
			panel.display(hero.specials[i], width)
	if _enter and _enter.is_valid():
		_enter.kill()
	_enter = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_enter.tween_property(_title,"position:x",0.0,0.21).from(-12.0)
	_enter.tween_property(_title,"modulate:a",1.0,0.2).from(0.55)
	for i in _specials.size():
		_enter.tween_property(_specials[i],"position:y",592.0,0.22+0.045*i).from(601.0)


class SymbolRow extends Control:
	var index: int
	var _fill := 0.0
	var _motion: Tween
	var _grade: Label
	var _count: Label

	func setup(i: int) -> void:
		index = i
		var symbol: String = Breakdown.SYMBOLS[i]
		var icon := TableStyle.icon(HudSkin.art(symbol+"_sticker"),31)
		Layout.place(self, icon, Rect2(0,2,31,31))
		Draft.label(self,Sym.label(symbol),Rect2(39,0,86,35),14,Draft.WHITE,Draft.body)
		_grade = Draft.label(self,"",Rect2(275,0,26,35),21,Draft.WHITE,Draft.bold,true)
		_count = Draft.label(self,"",Rect2(301,0,31,35),22,Draft.WHITE,Draft.bold,true)

	func update_count(hero: Breakdown) -> void:
		var count := hero.counts[index]
		_count.text = str(count)
		_grade.text = hero.grade(index)
		_grade.add_theme_color_override("font_color",Breakdown.COLORS[index])
		var levels: Array = Breakdown.BANDS[index]
		tooltip_text = "%d× %s im Deck\nStufen nach Symbolanzahl   ·   C ab %d, B ab %d, A ab %d, S ab %d" % ([count, Sym.label(Breakdown.SYMBOLS[index])] + levels)
		if _motion and _motion.is_valid():
			_motion.kill()
		_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_motion.tween_method(_set_fill,_fill,float(count),0.25 + 0.035*index)

	func _set_fill(value: float) -> void:
		_fill = value
		queue_redraw()

	func _draw() -> void:
		# A stable 12-segment ruler keeps different heroes directly comparable.
		for i in 12:
			var x := 123+i*12
			var segment := PackedVector2Array([Vector2(x,24),Vector2(x+4,11),Vector2(x+14,11),Vector2(x+10,24)])
			var fill := clampf(_fill-i, 0., 1.)
			var color := Color("#264c70").lerp(Breakdown.COLORS[index],fill)
			draw_colored_polygon(segment,color)
			draw_line(segment[1],segment[2],Color(Color.WHITE, 0.08+fill*0.52),1.2,true)


class SpecialPanel extends Panel:
	var _name: Label
	var _effect: Label

	func setup() -> void:
		add_theme_stylebox_override("panel",Draft.panel(Color("#06172ded"),Color("#3a6a8c"),14))
		var icon := TableStyle.icon(HudSkin.art("special_sticker"),21)
		Layout.place(self, icon, Rect2(11,10,21,21))
		_name = Draft.label(self,"",Rect2(38,7,160,25),18,Draft.GOLD)
		_effect = Draft.label(self,"",Rect2(14,34,200,69),14,Draft.WHITE,Draft.body)
		_effect.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_effect.add_theme_constant_override("line_spacing",-3)
		_effect.max_lines_visible = 3
		_effect.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	func display(data: Dictionary, width: int) -> void:
		size = Vector2(width,108)
		_name.size.x = width-48
		var copies := "   ×%d" % data.copies if data.copies > 1 else ""
		Draft.fit(_name, str(data.title).to_upper()+copies, 18)
		_effect.size.x = width-28
		_effect.text = data.text
		queue_redraw()
		tooltip_text = str(data.title)+copies+"\n"+str(data.text)

	func _draw() -> void:
		# Halftone in the outer corner leaves the ability text legible.
		for column in 10:
			for row in (10-column):
				var r := 1.65 - (column+row)*0.14
				draw_circle(Vector2(size.x-7-column*6,7+row*6),r,Color("#6fabd72e"))

	func _make_custom_tooltip(for_text: String) -> Object:
		return TableStyle.readable_tooltip(for_text)
