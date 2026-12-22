class_name CardView
extends Control
## Ruhende Karten zeigen Motiv und Aktionsleiste. Beim Anheben wird
## die vollständige Vorderseite einschließlich des Spezialtexts sichtbar.

signal card_pressed(card_view: CardView)
signal hover_changed(card_view: CardView, on: bool)

const CARD_SIZE := Vector2(192, 272)
const BORDER := 4.0
const REST_HEIGHT := 130.0
const COMIC_HEIGHT := 148.0
var card: HeroCard
var hero_color := Color.WHITE
var interactive := true
var comic := false
var base_position := Vector2.ZERO
var base_rotation := 0.0
var hovering := false
## On its way into the fan (deal_in).
var dealing := false
## WIP discard mode: red caption and rim instead of blue and gold.
var danger := false:
	set(value):
		danger = value
		queue_redraw()
var _tween: Tween
var _shine: ColorRect
var _pass: Tween
var _front: Texture2D
var _strip: Texture2D
var _fallback_portrait: Texture2D
var _hint := ""
var _expanded := 0.0:
	set(value):
		_expanded = value
		if _shine:
			_shine.size.y = lerpf(_rest(), CARD_SIZE.y, value) - 2*BORDER
		queue_redraw()


func setup(p_card: HeroCard, p_color: Color, hint_text: String, p_interactive: bool) -> void:
	card = p_card
	hero_color = p_color
	interactive = p_interactive
	_hint = hint_text
	_front = ActionArt.front(card)
	_strip = ActionArt.crop(_front, 0.79, 0.21) if _front else null
	if _front == null:
		_fallback_portrait = TableStyle.portrait(card.owner_id)
	size = CARD_SIZE
	pivot_offset = Vector2(CARD_SIZE.x * 0.5, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if interactive else Control.CURSOR_ARROW
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not interactive:
		modulate = Color(0.78,0.83,0.89)


func update_interaction(hint: String, enabled: bool) -> void:
	_hint = hint
	interactive = enabled
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if interactive else Control.CURSOR_ARROW
	modulate = Color.WHITE if interactive else Color(0.78,0.83,0.89)
	queue_redraw()


## Short, non-blocking deal from above/right into the fan.
func deal_in() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	position = base_position + Vector2(110,-170)
	rotation = base_rotation + 0.16
	scale = Vector2.ONE * 0.91
	z_index = 20
	dealing = true
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self,"position",base_position,0.30)
	_tween.tween_property(self,"rotation",base_rotation,0.30)
	_tween.tween_property(self,"scale",Vector2.ONE,0.30)
	_tween.chain().tween_callback(func():
		z_index = 50 if hovering else 0
		dealing = false)


func _rest() -> float:
	return COMIC_HEIGHT if comic else REST_HEIGHT


func _draw() -> void:
	var w := size.x - BORDER*2
	var h := lerpf(_rest(), size.y, _expanded)
	var frame := TableStyle.panel(TableStyle.INK,0,7)
	frame.shadow_size = 8
	frame.shadow_color = Color(0,0,0,0.56)
	frame.set_border_width_all(3)
	frame.border_color = (DiscardStage.RED if danger else TableStyle.GOLD) if hovering and interactive else hero_color.darkened(0.25)
	if comic:
		frame.shadow_size = 16
		frame.shadow_color = Color(TableStyle.GOLD, 0.38) if hovering and interactive and not danger else Color("#020b1dc9")
		frame.border_color = DiscardStage.RED if danger else TableStyle.GOLD if hovering else hero_color.lightened(0.35)
		frame.corner_radius_top_left = 14
		frame.corner_radius_bottom_right = 14
	draw_style_box(frame,Rect2(0,0,size.x,h))
	var foot := Rect2(BORDER,h-BORDER-54,w,54)
	if comic and _front and _expanded > 0.995:
		draw_texture_rect(_front, Rect2(BORDER, BORDER, w, h - BORDER * 2), false)
	elif _front:
		var s := _front.get_size()
		var art := Rect2(BORDER,BORDER,w,h-2*BORDER-54)
		# Beim Einfahren nur den Ausschnitt verändern, nie die Illustration stauchen.
		var region := Rect2(0,0,s.x,art.size.y/w*s.x)
		if _expanded < 0.99:
			region.position.y = (1.0-_expanded) * 0.155*s.y
		draw_texture_rect_region(_front,art,region)
		if comic and _expanded < 0.75:
			_draw_ribbon(foot)
		else:
			draw_texture_rect(_strip,foot,false)
	else:
		var portrait := _fallback_portrait
		if portrait:
			var side := minf(w,h-62)
			draw_texture_rect(portrait,Rect2((size.x-side)*0.5,4,side,side),false)
		if not portrait:
			draw_string(TableStyle.display_font,Vector2(7,28),card.name,HORIZONTAL_ALIGNMENT_CENTER,w,16,TableStyle.PAPER)
		if card.has_special() and _expanded > 0.9:
			draw_string(TableStyle.display_font,Vector2(7,h-76),card.name,HORIZONTAL_ALIGNMENT_CENTER,w,14,TableStyle.PAPER)
		draw_rect(foot,TableStyle.PAPER)
		for j in card.symbols.size():
			var x := size.x/2 + (j-(card.symbols.size()-1)*0.5)*56
			draw_texture_rect(ActionArt.ICONS[card.symbols[j]],Rect2(x-26,foot.position.y,52,52),false)
	if comic and card.has_special() and _expanded < 0.28:
		var tag := Rect2(4, foot.position.y - 24, size.x - 8, 24)
		draw_rect(tag, Color("#081a35ef"))
		var fs := TableStyle.fit(card.name.to_upper(), HudSkin.count_font, 16, tag.size.x - 16)
		draw_string(HudSkin.count_font, tag.position + Vector2(5, 18), card.name.to_upper(),
			HORIZONTAL_ALIGNMENT_CENTER, tag.size.x - 10, fs, TableStyle.GOLD)
	if card.has_special() and _expanded < 0.65:
		draw_texture_rect(ActionArt.ICONS.special,Rect2(0,0,37,37),false)
	if hovering and interactive:
		draw_style_box(TableStyle.skin("ruby" if danger else "blue",0),Rect2(18,-34,size.x-36,37))
		draw_string(TableStyle.display_font,Vector2(18,-11),_hint.to_upper(),HORIZONTAL_ALIGNMENT_CENTER,size.x-36,16,Color.WHITE)


func _draw_ribbon(foot: Rect2) -> void:
	draw_rect(foot, TableStyle.INK)
	var paper := foot.grow(-2.0)
	draw_rect(paper, HudSkin.PAPER)
	var color := DiscardStage.RED if danger else hero_color
	for side: int in [0, 1]:
		var x := paper.position.x if side == 0 else paper.end.x
		var point := Vector2(x + (19 if side == 0 else -19), paper.get_center().y)
		draw_colored_polygon(PackedVector2Array([Vector2(x, paper.position.y), point, Vector2(x, paper.end.y)]), color)
	var step := minf(52, 140.0 / maxi(1, card.symbols.size()))
	for i in card.symbols.size():
		var x := size.x * 0.5 + step * (float(i) - card.symbols.size() * 0.5)
		var icon := Rect2(x, paper.get_center().y - step * 0.5, step, step)
		draw_texture_rect(ActionArt.ICONS[card.symbols[i]], icon, false)


func _gui_input(event: InputEvent) -> void:
	if interactive and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		card_pressed.emit(self)


func apply_base(animate: bool) -> void:
	_animate_to(base_position, base_rotation, 1.0, animate)


## Lies still in the fan, lowered, whatever it was doing (for a hand that is put away).
func rest() -> void:
	hovering = false
	if _pass:
		_pass.kill()
		_shine.hide()
	z_index = 0
	show()
	apply_base(false)


func _glint() -> void:
	if not _shine:
		_shine = ColorRect.new()
		_shine.name = "ComicFoil"
		_shine.mouse_filter = MOUSE_FILTER_IGNORE
		_shine.position = Vector2.ONE * BORDER
		var foil := ShaderMaterial.new()
		foil.shader = preload("res://scripts/view/hand_foil.gdshader")
		foil.set_shader_parameter("accent", hero_color)
		_shine.material = foil
		add_child(_shine)
	_shine.size = Vector2(CARD_SIZE.x, lerpf(_rest(), CARD_SIZE.y, _expanded)) - Vector2.ONE * 2*BORDER
	if _pass:
		_pass.kill()
	_shine.material.set_shader_parameter("sweep", 0.0)
	_shine.show()
	_pass = create_tween().set_loops()
	_pass.tween_property(_shine.material, "shader_parameter/sweep", 1.0, 0.81).from(0.0)
	_pass.tween_interval(2.35)


func _on_enter() -> void:
	hovering = true
	hover_changed.emit(self, true)
	_glint()
	z_index = 50
	var top := -18.0 if comic else 7.0
	_animate_to(Vector2(base_position.x, top), 0.0, 1.23 if comic else 1.12, true)


func _on_exit() -> void:
	hovering = false
	hover_changed.emit(self, false)
	if _pass:
		_pass.kill()
		_shine.hide()
	z_index = 0
	apply_base(true)


func _animate_to(pos: Vector2, rot: float, sc: float, animate: bool) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if dealing:
		dealing = false
		z_index = 50 if hovering else 0
	if not animate:
		position = pos
		_expanded = 1.0 if hovering else 0.0
		rotation = rot
		scale = Vector2(sc, sc)
		return
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", pos, 0.16)
	_tween.tween_property(self, "rotation", rot, 0.16)
	_tween.tween_property(self, "scale", Vector2(sc, sc), 0.16)
	_tween.tween_property(self, "_expanded", 1.0 if hovering else 0.0, 0.16)
