extends Control
## Common card stage, typography, rows and entry animation for both selection pages.
const Draft := preload("res://scripts/view/hero_skin.gd")
const Layout := preload("res://scripts/view/selection_layout.gd")
const Breakdown := preload("res://scripts/view/hero_breakdown.gd")
const Piece := preload("res://scripts/view/hero_showpiece.gd")

var piece := Piece.new()
var action: Button
var cards: Button
var favorite: Button
var _foe := false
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


func _build_profile(foe: bool) -> void:
	_foe = foe
	var pale := Draft.ROSE if foe else Draft.PALE
	var skin := "ruby" if foe else ""
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_watermark = Draft.label(self, "", Rect2(-7,13,735,270),224,Color("#ffffff00"),Draft.title)
	_watermark.add_theme_constant_override("outline_size", 2)
	_watermark.add_theme_color_override("font_outline_color", Color("#ffb5ad1a") if foe else Color("#b5e5ff18"))
	Layout.place(self, piece, Rect2(0,0,708,568))
	piece.build()
	HudSkin.mark(self,Vector2(2,12), Draft.GOLD)
	_origin = Draft.label(self,"",Rect2(31,2,305,26),16,pale)
	_title = Draft.label(self,"",Rect2(0,26,345,115),80,Draft.WHITE,Draft.title)
	_title.add_theme_color_override("font_shadow_color",Color("#160107de") if foe else Color("#020a19be"))
	_title.add_theme_constant_override("shadow_offset_x", 2)
	_title.add_theme_constant_override("shadow_offset_y", 5)
	_title.add_theme_constant_override("line_spacing", -10)
	_role = Draft.label(self,"",Rect2(0,149,116,29),16,Draft.WHITE,Draft.bold,true)
	_deck = _chip(124, 95)
	_features = _chip(227, 101)
	_description = Draft.label(self,"",Rect2(1,190,333,59),15,Draft.WHITE,Draft.body)
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_byline = Draft.label(self,"",Rect2(1,248,335,24),15,Draft.GOLD)
	Draft.label(self,"MASTERPLAN-DECK" if foe else "SYMBOLE IM DECK",Rect2(0,287,194,25),17,Draft.WHITE)
	_total = Draft.label(self,"",Rect2(176,287,154,25),15,pale)
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in Breakdown.SYMBOLS.size():
		var row := SymbolRow.new()
		Layout.place(self, row, Rect2(0,316+i*37,330,35))
		row.setup(i,foe)
		_rows.append(row)
	action = Draft.button(self,"",Rect2(0,481,174,53),19,"gold")
	cards = Draft.button(self,"KARTEN",Rect2(182,481,94,53),18,skin)
	cards.tooltip_text = "Masterpläne, Gefahren und Dashboard ansehen" if foe else "Alle Karten dieses Helden ansehen"
	favorite = Draft.button(self,"☆",Rect2(284,481,48,53),24,skin)
	favorite.add_theme_font_override("font",ThemeDB.fallback_font)
	_special_label = Draft.label(self,"",Rect2(0,558,695,28),17,pale)
	for i in 3:
		var special := SpecialPanel.new()
		add_child(special)
		special.setup(i,foe)
		_specials.append(special)


func _chip(x: int, width: int) -> Label:
	var chip := Draft.label(self,"",Rect2(x,149,width,29),15,Draft.ROSE if _foe else Draft.PALE,Draft.bold,true)
	var bg := Color("#571423dc") if _foe else Color("#123454dc")
	chip.add_theme_stylebox_override("normal",Draft.panel(bg, Color("#de636455") if _foe else Color("#548cb855"),5))
	return chip


func _star(starred: bool) -> void:
	favorite.text = "★" if starred else "☆"
	favorite.tooltip_text = "Favorit entfernen (F)" if starred else "Als Favorit markieren (F)"
	for key in ["font_color","font_hover_color","font_focus_color"]:
		favorite.add_theme_color_override(key,Draft.GOLD if starred else Draft.WHITE)



func _heading(origin: String, caption: String) -> void:
	Draft.fit(_origin,origin,16)
	var name_text := caption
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
	_watermark.text = caption


func _animate() -> void:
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

	var _segments := 12
	var _foe_row := false
	var _color: Color

	func setup(i: int, foe: bool) -> void:
		index = i
		_foe_row = foe
		var symbol: String = Breakdown.SYMBOLS[i]
		var caption := Sym.label(symbol)
		var art := HudSkin.art(symbol+"_sticker")
		_color = Breakdown.COLORS[index]
		if foe:
			caption = ["BAM!", "Bewegung", "Platzierung", "Spezial"][i]
			art = [preload("res://assets/textures/tokens/bam.svg"), HudSkin.art("move_sticker"),
				preload("res://assets/textures/tokens/thug.svg"), HudSkin.art("special_sticker")][i]
		var icon := TableStyle.icon(art,31)
		Layout.place(self, icon, Rect2(0,2,31,31))
		Draft.label(self,caption,Rect2(39,0,86,35),14,Draft.WHITE,Draft.body)
		_grade = Draft.label(self,"",Rect2(275,0,26,35),21,Draft.WHITE,Draft.bold,true)
		_count = Draft.label(self,"",Rect2(301,0,31,35),22,Draft.WHITE,Draft.bold,true)

	func update_count(hero: Breakdown) -> void:
		var count := hero.counts[index]
		_grade.text = hero.grade(index)
		_grade.add_theme_color_override("font_color",Breakdown.COLORS[index])
		var levels: Array = Breakdown.BANDS[index]
		tooltip_text = "%d× %s im Deck\nStufen nach Symbolanzahl   ·   C ab %d, B ab %d, A ab %d, S ab %d" % ([count, Sym.label(Breakdown.SYMBOLS[index])] + levels)
		_display(count)

	func show_cards(count: int, total: int) -> void:
		_segments = maxi(1,total)
		tooltip_text = "%d von %d Masterplankarten" % [count,total]
		_display(count)

	func _display(count: int) -> void:
		_count.text = str(count)
		if _motion and _motion.is_valid():
			_motion.kill()
		_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_motion.tween_method(_set_fill,_fill,float(count),0.25 + 0.035*index)

	func _set_fill(value: float) -> void:
		_fill = value
		queue_redraw()

	func _draw() -> void:
		# Hero scale stays fixed. Villains show one segment per printed plan.
		var step := (165.0 if _foe_row else 144.0) / _segments
		var dim := Color("#682738") if _foe_row else Color("#264c70")
		for i in _segments:
			var x := 123+i*step
			var segment := PackedVector2Array([Vector2(x,24),Vector2(x+4,11),Vector2(x+step+2,11),Vector2(x+step-2,24)])
			var fill := clampf(_fill-i, 0., 1.)
			var color := dim.lerp(_color,fill)
			draw_colored_polygon(segment,color)
			draw_line(segment[1],segment[2],Color(Color.WHITE, 0.08+fill*0.52),1.2,true)


class SpecialPanel extends Panel:
	var _name: Label
	var _effect: Label

	var _dot := Color("#6fabd72e")

	func setup(i: int, foe: bool) -> void:
		var texture := HudSkin.art("special_sticker")
		if foe:
			_dot = Color("#ff807337")
			texture = [preload("res://assets/textures/tokens/bam.svg"),
				preload("res://assets/textures/tokens/crisis.svg"),HudSkin.art("life")][i]
			add_theme_stylebox_override("panel",Draft.panel(Color("#240914f2"),Color("#974050"),14))
		else:
			add_theme_stylebox_override("panel",Draft.panel(Color("#06172ded"),Color("#3a6a8c"),14))
		var icon := TableStyle.icon(texture,21)
		Layout.place(self, icon, Rect2(11,10,21,21))
		_name = Draft.label(self,"",Rect2(38,7,160,25),18,Draft.GOLD)
		_effect = Draft.label(self,"",Rect2(14,34,200,69),14,Draft.WHITE,Draft.body)
		_effect.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_effect.add_theme_constant_override("line_spacing",-3)
		_effect.max_lines_visible = 4 if foe else 3
		if foe:
			_effect.add_theme_font_size_override("font_size",13)
			_effect.add_theme_constant_override("line_spacing",-4)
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
				draw_circle(Vector2(size.x-7-column*6,7+row*6),r,_dot)

	func _make_custom_tooltip(for_text: String) -> Object:
		return TableStyle.readable_tooltip(for_text)
