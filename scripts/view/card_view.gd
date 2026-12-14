class_name CardView
extends Control
## Ruhende Karten zeigen Motiv und Aktionsleiste. Beim Anheben wird
## die vollständige Vorderseite einschließlich des Spezialtexts sichtbar.

signal card_pressed(card_view: CardView)

const CARD_SIZE := Vector2(192, 272)
const BORDER := 4.0
const REST_HEIGHT := 130.0
var card: HeroCard
var hero_color := Color.WHITE
var interactive := true
var base_position := Vector2.ZERO
var base_rotation := 0.0
var hovering := false
var _tween: Tween
var _front: Texture2D
var _strip: Texture2D
var _fallback_portrait: Texture2D
var _hint := ""
var _expanded := 0.0:
	set(value):
		_expanded = value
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
	tooltip_text = card.describe()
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
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self,"position",base_position,0.30)
	_tween.tween_property(self,"rotation",base_rotation,0.30)
	_tween.tween_property(self,"scale",Vector2.ONE,0.30)
	_tween.chain().tween_callback(func(): z_index = 50 if hovering else 0)


func _draw() -> void:
	var w := size.x - BORDER*2
	var h := lerpf(REST_HEIGHT, size.y, _expanded)
	var frame := TableStyle.panel(TableStyle.INK,0,7)
	frame.shadow_size = 8
	frame.shadow_color = Color(0,0,0,0.56)
	frame.set_border_width_all(3)
	frame.border_color = TableStyle.GOLD if hovering and interactive else hero_color.darkened(0.25)
	draw_style_box(frame,Rect2(0,0,size.x,h))
	var foot := Rect2(BORDER,h-BORDER-54,w,54)
	if _front:
		var s := _front.get_size()
		var art := Rect2(BORDER,BORDER,w,h-2*BORDER-54)
		# Beim Einfahren nur den Ausschnitt verändern, nie die Illustration stauchen.
		var region := Rect2(0,0,s.x,art.size.y/w*s.x)
		if _expanded < 0.99:
			region.position.y = (1.0-_expanded) * 0.155*s.y
		draw_texture_rect_region(_front,art,region)
		draw_texture_rect(_strip,foot,false)
	else:
		var portrait := _fallback_portrait
		if portrait:
			var side := minf(w,h-62)
			draw_texture_rect(portrait,Rect2((size.x-side)*0.5,4,side,side),false)
		if not portrait:
			draw_string(TableStyle.display_font,Vector2(7,28),card.name,HORIZONTAL_ALIGNMENT_CENTER,w,16,TableStyle.PAPER)
		if card.has_special() and _expanded > 0.9:
			draw_string(TableStyle.display_font,Vector2(7,h-76),"Spezial: siehe Tooltip",HORIZONTAL_ALIGNMENT_CENTER,w,14,TableStyle.PAPER)
		draw_rect(foot,TableStyle.PAPER)
		for j in card.symbols.size():
			var x := size.x/2 + (j-(card.symbols.size()-1)*0.5)*56
			draw_texture_rect(ActionArt.ICONS[card.symbols[j]],Rect2(x-26,foot.position.y,52,52),false)
	if card.has_special() and _expanded < 0.65:
		draw_texture_rect(ActionArt.ICONS.special,Rect2(0,0,37,37),false)
	if hovering and interactive:
		draw_style_box(TableStyle.skin("blue",0),Rect2(18,-34,size.x-36,37))
		draw_string(TableStyle.display_font,Vector2(18,-11),_hint.to_upper(),HORIZONTAL_ALIGNMENT_CENTER,size.x-36,16,Color.WHITE)


func _gui_input(event: InputEvent) -> void:
	if interactive and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		card_pressed.emit(self)


func apply_base(animate: bool) -> void:
	_animate_to(base_position, base_rotation, 1.0, animate)


func _on_enter() -> void:
	hovering = true
	z_index = 50
	var lift := base_position.y - 7
	_animate_to(base_position - Vector2(0,lift), 0.0, 1.12, true)


func _on_exit() -> void:
	hovering = false
	z_index = 0
	apply_base(true)


func _animate_to(pos: Vector2, rot: float, sc: float, animate: bool) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if not animate:
		position = pos
		rotation = rot
		scale = Vector2(sc, sc)
		return
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", pos, 0.16)
	_tween.tween_property(self, "rotation", rot, 0.16)
	_tween.tween_property(self, "scale", Vector2(sc, sc), 0.16)
	_tween.tween_property(self, "_expanded", 1.0 if hovering else 0.0, 0.16)


func _make_custom_tooltip(for_text: String) -> Object:
	return TableStyle.readable_tooltip(for_text)
