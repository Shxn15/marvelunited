class_name StoryStrip
extends Control
## A whole, data-driven card. Never resolves the full card front.

const CARD := Vector2(171,79)
var card
var number: int
var actor_id: String
var actor_name: String
var covered := false
var _face: Texture2D
var _frame: Texture2D
var _tint: Color
var _latest: bool
var _hidden := false
var _symbols := []


func setup(entry: Dictionary, villain: VillainState, index: int, last: bool) -> void:
	card = entry.card
	number = index
	_latest = last
	var enemy: bool = entry.type == "villain"
	var actor = villain if enemy else entry.get("helper", entry.hero)
	actor_id = actor.id
	actor_name = actor.name
	_face = HudSkin.portrait(actor_id)
	_tint = Color("#d11349") if enemy else HudSkin.ACCENTS.get(actor_id,actor.color)
	_frame = HudSkin.art("skin_enemy" if enemy else ("skin_hero_warm" if actor.warm_frame else "skin_hero"))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_PASS
	size = CARD
	_hidden = entry.get("facedown", false)
	if _hidden:
		tooltip_text = actor.name + " · verdeckt"
		var back := HudSkin.label(self,"VERDECKT",Rect2(61,20,104,36),17)
		back.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	if not enemy:
		_symbols = GameController.story_symbols(entry)
		if entry.has("covered"):
			covered = true
			for _symbol in entry.covered:
				_symbols.append("crisis")
	var special: bool = not card.special_effects.is_empty()
	var title := HudSkin.label(self,actor.name.to_upper(),Rect2(61,4,79 if special else 100,22),
		TableStyle.fit(actor.name.to_upper(),HudSkin.heading,17,79 if special else 100))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if special:
		HudSkin.picture(self,HudSkin.art("special_sticker"),Rect2(141.5,4,21.4,21.4))
	var tag := HudSkin.label(self,"%02d" % number,Rect2(6,56,30,20),15,HudSkin.INK if last else HudSkin.PAPER)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _draw() -> void:
	var box := Rect2(Vector2.ZERO,CARD)
	draw_texture_rect(HudSkin.art("skin_tint"),box,false,_tint)
	HudSkin.face(self,actor_id,_face,Vector2(2.2,2.4),true)
	draw_texture_rect(_frame,box,false)
	if _latest:
		draw_texture_rect(HudSkin.art("skin_gold_edge"),box,false)
		draw_texture_rect(HudSkin.art("latest_tab"),Rect2(53,78,64,10),false)
	if _hidden:
		return
	if card is MasterPlanCard:
		_draw_plan(card)
	else:
		_draw_symbols(_symbols)


func _draw_symbols(symbols: Array) -> void:
	for i in symbols.size():
		var icon: Texture2D = ActionArt.ICONS.get(symbols[i],ActionArt.ICONS.special)
		if symbols[i] == "crisis":
			icon = preload("res://assets/textures/tokens/crisis.svg")
		draw_texture_rect(icon,symbol_box(i,symbols.size()),false)


## Where the i-th of `count` symbols is drawn, in this strip's coordinates.
static func symbol_box(i: int, count: int) -> Rect2:
	var step := minf(38.4,75.0/maxi(1,count))
	var width := 43.0 if count == 1 else step + 1.0
	var x := 112.5 + (i-(count-1)*0.5)*step
	return Rect2(x-width/2,50-width/2,width,width)


## The symbols drawn on this strip (covered ones as crisis), for flights from it.
func drawn_symbols() -> Array:
	return _symbols.duplicate()


func _draw_plan(plan: MasterPlanCard) -> void:
	var counts := {}
	for key in MasterPlanCard.SPAWN_KEYS:
		for token in plan.spawn.get(key,[]):
			counts[token] = int(counts.get(token,0)) + 1
	var detailed := not counts.is_empty() or not plan.special_effects.is_empty()
	var top := 33 if detailed else 36
	var side := 23 if detailed else 28
	draw_texture_rect(ActionArt.ICONS.move,Rect2(71,top,side,side),false)
	var amount := str(plan.move) if plan.direction >= 0 else "-%d" % plan.move
	if not plan.movement.is_empty():
		amount = "*"
	draw_string(TableStyle.name_font,Vector2(72+side,top+side-6),amount,HORIZONTAL_ALIGNMENT_LEFT,-1,17 if detailed else 20)
	if plan.bam:
		var box := Rect2(111,31,43,24) if detailed else Rect2(109,34,49,33)
		draw_texture_rect(preload("res://assets/textures/tokens/bam.svg"),box,false)
	if not plan.special_effects.is_empty():
		var fs := TableStyle.fit(plan.name.to_upper(),TableStyle.name_font,14,80)
		draw_string(TableStyle.name_font,Vector2(71,66),plan.name.to_upper(),HORIZONTAL_ALIGNMENT_CENTER,80,fs)
	elif not counts.is_empty():
		var x := 75 if counts.size() > 1 else 93
		for token in counts:
			draw_texture_rect(LocationView.TOKENS[token],Rect2(x,53,15,15),false)
			draw_string(HudSkin.count_font,Vector2(x+17,66),"×%d" % counts[token],HORIZONTAL_ALIGNMENT_LEFT,-1,15)
			x += 39


func _make_custom_tooltip(for_text: String) -> Object:
	return TableStyle.readable_tooltip(for_text)
