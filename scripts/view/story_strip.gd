class_name StoryStrip
extends Control
## Kartenfolge mit den gedruckten Aktionsstreifen und kompaktem Masterplan.

var _card
var _actor
var _number: int
var _last: bool
var _strip: Texture2D
var _enemy: bool


func setup(entry: Dictionary, villain: VillainState, number: int, last: bool) -> void:
	_card = entry.card
	_number = number
	_last = last
	_enemy = entry.type == "villain"
	_actor = villain if _enemy else entry.hero
	_strip = null if _enemy else ActionArt.story_strip(_card)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(143,66)
	tooltip_text = _actor.name + "\n" + _card.describe()


func _draw() -> void:
	var tint: Color = Color("#ff6162") if _enemy else _actor.color
	var bg := TableStyle.panel(Color("#77152f") if _enemy else Color("#0a3767"),0,4)
	bg.border_color = TableStyle.GOLD if _last else Color("#91caf1")
	bg.set_border_width_all(2 if _last else 1)
	draw_style_box(bg,Rect2(Vector2.ZERO,size))
	draw_string(TableStyle.display_font,Vector2(7,18),"%02d" % _number,HORIZONTAL_ALIGNMENT_LEFT,-1,16,tint)
	var name_width := 87 if not _card.special_effects.is_empty() else 109
	var fs := TableStyle.fit(_actor.name.to_upper(),TableStyle.name_font,16,name_width)
	draw_string(TableStyle.name_font,Vector2(29,17),_actor.name.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,name_width,fs)
	if not _card.special_effects.is_empty():
		draw_texture_rect(ActionArt.ICONS.special,Rect2(117,1,22,22),false)
	var box := Rect2(3,22,137,41)
	if _strip:
		draw_texture_rect(_strip,box,false)
	elif _enemy:
		_draw_plan(box)
	else:
		draw_rect(box,TableStyle.PAPER)
		for j in _card.symbols.size():
			var x: float = 72.0 + (j-(_card.symbols.size()-1)*0.5)*44
			draw_texture_rect(ActionArt.ICONS[_card.symbols[j]],Rect2(x-21,22,41,41),false)


func _draw_plan(box: Rect2) -> void:
	draw_rect(box,Color("#4f1531"))
	draw_texture_rect(ActionArt.ICONS.move,Rect2(5,28,30,30),false)
	draw_string(TableStyle.name_font,Vector2(35,51),str(_card.move),HORIZONTAL_ALIGNMENT_LEFT,-1,22)
	if _card.bam:
		var y := 22 if _card.special_effects.is_empty() and _card.spawn.is_empty() else 21
		var height := 39 if _card.special_effects.is_empty() and _card.spawn.is_empty() else 23
		draw_texture_rect(preload("res://assets/textures/tokens/bam.svg"),Rect2(60,y,66,height),false)
	if not _card.special_effects.is_empty():
		var fs := TableStyle.fit(_card.name.to_upper(),TableStyle.name_font,14,87)
		draw_string(TableStyle.name_font,Vector2(51,58 if _card.bam else 48),_card.name.to_upper(),HORIZONTAL_ALIGNMENT_CENTER,87,fs,TableStyle.PAPER)
	var kinds := {}
	for key in MasterPlanCard.SPAWN_KEYS:
		for token in _card.spawn.get(key,[]):
			kinds[token] = int(kinds.get(token,0)) + 1
	var x := 52 if kinds.size() == 2 else 72
	for token in kinds:
		var y := 43 if _card.bam else 32
		draw_texture_rect(LocationView.TOKENS[token],Rect2(x,y,18,18),false)
		draw_string(TableStyle.name_font,Vector2(x+20,y+15),"×%d" % kinds[token],HORIZONTAL_ALIGNMENT_LEFT,-1,15)
		x += 44


func _make_custom_tooltip(for_text: String) -> Object:
	return TableStyle.readable_tooltip(for_text)
