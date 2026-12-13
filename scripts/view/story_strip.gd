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
	_strip = null if _enemy else ActionArt.strip(_card)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(143,66)
	tooltip_text = _actor.name + "\n" + _card.describe()


func _draw() -> void:
	var tint: Color = Color("#ff6162") if _enemy else _actor.color
	var bg := TableStyle.panel(Color("#381c2a") if _enemy else Color("#193049"),0,4)
	bg.border_color = TableStyle.GOLD if _last else Color("#364c61")
	bg.set_border_width_all(2 if _last else 1)
	draw_style_box(bg,Rect2(Vector2.ZERO,size))
	draw_string(TableStyle.display_font,Vector2(7,18),"%02d" % _number,HORIZONTAL_ALIGNMENT_LEFT,-1,16,tint)
	draw_string(TableStyle.display_font,Vector2(29,18),_actor.name.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,16)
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
	draw_rect(box,Color("#801d31"))
	draw_texture_rect(ActionArt.ICONS.move,Rect2(4,26,34,32),false)
	draw_string(TableStyle.display_font,Vector2(38,51),str(_card.move),HORIZONTAL_ALIGNMENT_LEFT,-1,24)
	if _card.bam:
		draw_texture_rect(preload("res://assets/textures/tokens/bam.svg"),Rect2(62,23,61,40),false)
	if not _card.special_effects.is_empty():
		draw_string(TableStyle.display_font,Vector2(55,49),_card.name.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,85,13,TableStyle.PAPER)
	var count := 0
	for key in MasterPlanCard.SPAWN_KEYS:
		for token in _card.spawn.get(key,[]):
			draw_texture_rect(LocationView.TOKENS[token],Rect2(122-16*count,35,16,16),false)
			count += 1
