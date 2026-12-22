class_name TurnBanner
extends Control
## Jeder Zug kommt in die Warteschlange, auch wenn der Schurke automatisch
## abgehandelt wird und die Engine im selben Frame den Helden aufruft.

const ART := {
	"iron_man": "res://assets/heroes/iron_man/turn.webp",
	"black_widow": "res://assets/heroes/black_widow/turn.webp",
	"ultron": "res://assets/textures/turns/ultron.webp"
}
const ACCENTS := {
	"taskmaster": Color("#75c7fc"), "red_skull": Color("#ff3421"),
	"iron_man": Color("#ffc033"), "black_widow": Color("#ff4542"), "ultron": Color("#ff5433")
}
const DURATION := 1.24
## The flight out to the right, at the end of DURATION.
const EXIT := 0.22
const INK := Color("#090f20")
var _queue := []
var _actor := ""
## Set by Hud.listen() to tell heroes from the villain.
var game: GameController
## With WipSettings.HERO_SWAP off, a new hero at the same computer waits for a click.
## With it on, every banner flies through and leaves by itself.
var held := false
## False while a paired phone steers every hero (TV mode): nobody hands over the mouse.
var hand_over := true
## While the table is laid out (TableSetup) announcements only queue up.
var parked := false:
	set(value):
		if parked == value:
			return
		parked = value
		if not parked and not visible:
			_next()
var _last_hero := ""
var _name_text := ""
var _elapsed := 0.0
var _art_texture: Texture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 100
	hide()


func announce(id: String, actor_name: String) -> void:
	_queue.append([id,actor_name])
	if not visible and not parked:
		_next()


func _next() -> void:
	if _queue.is_empty():
		_art_texture = null
		hide()
		return
	var actor: Array = _queue.pop_front()
	_actor = actor[0]
	held = _holds(_actor)
	var path: String = ART.get(_actor,"res://assets/heroes/%s/turn.webp" % _actor)
	_art_texture = load(path) as Texture2D if ResourceLoader.exists(path) else TableStyle.portrait(_actor)
	_name_text = str(actor[1]).to_upper() + " AM ZUG"
	_elapsed = 0.0
	show()
	var session := ReleaseSessionService.lookup(self)
	if session != null:
		session.sound("turn")
	queue_redraw()


## Holds when another hero than the last one takes over; the same hero announced
## again (e.g. after an extra master plan) does not wait.
func _holds(id: String) -> bool:
	if game == null or not game.heroes.any(func(h: HeroState) -> bool: return h.id == id):
		return false
	var fresh := id != _last_hero
	_last_hero = id
	return fresh and hand_over and not WipSettings.enabled(WipSettings.HERO_SWAP)


## A banner is on show or comes as soon as the table lies ready.
func busy() -> bool:
	return visible or parked


## True once the last banner in the queue flies out: what follows it may set off.
func leaving() -> bool:
	return not visible or (_queue.is_empty() and not held and _elapsed >= DURATION - EXIT)


## Lets a waiting banner go, as a click would.
func release() -> void:
	if visible and held:
		_next()


func finish() -> void:
	_queue.clear()
	_art_texture = null
	hide()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_next()


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE,KEY_ESCAPE,KEY_ENTER]:
		get_viewport().set_input_as_handled()
		_next()


func _process(delta: float) -> void:
	if visible:
		_elapsed += delta
		if _elapsed >= DURATION and not held:
			_next()
		else:
			queue_redraw()


func _poly(points: Array, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),tint)


func _draw() -> void:
	if not visible:
		return
	# A held banner stays in its middle pose until it is clicked away.
	var shown := minf(_elapsed, DURATION - EXIT - 0.01) if held else _elapsed
	var entrance := 1.0 - pow(1.0-clampf(shown/0.24,0,1),4.0)
	var exit := pow(clampf((shown - DURATION + EXIT)/EXIT,0,1),3.0)
	var dx := (entrance-1.0+exit)*size.x
	var k := minf(size.x/1536.0,size.y/860.0)
	var accent: Color = ACCENTS.get(_actor, TableStyle.GOLD)
	var hostile := ResourceLoader.exists("res://assets/textures/%s/dashboard.webp" % _actor)
	var paper := Color("#ffd059") if not hostile else Color("#ff4846")
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.01,0.03,0.08,0.47 * (entrance-exit)))
	var center := size*Vector2(0.5,0.47)+Vector2(dx,0)
	draw_set_transform(center,-0.047,Vector2.ONE*k)
	# Auslaufende Farbkeile hinter der Sprechblende.
	for i in 12:
		var y := (i-5.5)*20.0
		var length := 560.0+float((i*73)%267)+shown*45.0
		var direction := -1.0 if i%2 else 1.0
		_poly([Vector2(-320*direction,y+15), Vector2(length*direction,y-15), Vector2(-110*direction,y-20)],accent if i%3 else TableStyle.PAPER)
	_poly([Vector2(-765,9),Vector2(-260,-113),Vector2(625,-90),Vector2(549,-43),Vector2(725,31),Vector2(516,89),Vector2(-371,104)],INK)
	_poly([Vector2(-776,0),Vector2(-301,-95),Vector2(599,-77),Vector2(532,-36),Vector2(671,25),Vector2(500,76),Vector2(-294,91)],Color.WHITE)
	_poly([Vector2(-741,0),Vector2(-301,-86),Vector2(581,-70),Vector2(514,-34),Vector2(650,24),Vector2(498,69),Vector2(-300,83)],paper)
	for i in 67:
		for j in 10:
			var x := i*13-343
			draw_circle(Vector2(x,-60+j*13+6*(i%2)),1.0+absf(x-95)*0.0048,Color(0.20,0.02,0.04,0.15))
	# Eine eigene Schräglage für den fetten Titelsatz.
	var font := TableStyle.display_font
	var fs := 100
	var title_w := font.get_string_size(_name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	if title_w > 676:
		fs = int(fs*676.0/title_w)
		title_w = font.get_string_size(_name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	var text_pos := Vector2(140-title_w*0.5 + 150.0*(1-entrance), fs*0.34)
	var ink := Color.WHITE if hostile else INK
	draw_string_outline(font,text_pos,_name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,12,INK if hostile else Color("#fff9dc"))
	draw_string(font,text_pos,_name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,ink)
	# Eingefasstes Porträt aus dem oberen Bildteil, Augen im Fokus.
	var hub := Vector2(-386,-6)
	var r := 136.0 + 8.0*sin(PI*shown/DURATION)
	draw_circle(hub,r+15,INK,true,-1,true)
	draw_circle(hub,r+9,Color.WHITE,true,-1,true)
	draw_circle(hub,r+5,INK,true,-1,true)
	var tex := _art_texture
	if tex:
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		for i in 96:
			var p := Vector2.RIGHT.rotated(TAU*i/96.0)
			points.append(hub+p*r)
			uv.append(Vector2(0.50,0.41)+(p*Vector2(0.475,0.34))*(1.0-0.045*shown))
		draw_colored_polygon(points,Color.WHITE,uv,tex)
	draw_arc(hub,r+13,_elapsed*2.7,_elapsed*2.7+1.6,64,accent,7,true)
	draw_arc(hub,r+13,PI+_elapsed*2.7,PI+_elapsed*2.7+1.7,64,accent,7,true)
	if held:
		var hint := "KLICKEN ODER LEERTASTE  ·  WEITER"
		var hint_size := 34
		var hint_w := font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,hint_size).x
		var glow := 0.8 + 0.2*sin(_elapsed*3.2)
		var spot := Vector2(140-hint_w*0.5, 164)
		var back := TableStyle.panel(Color(INK,0.86),0,10)
		back.set_border_width_all(2)
		back.border_color = Color(accent,glow)
		draw_style_box(back,Rect2(spot+Vector2(-22,-40),Vector2(hint_w+44,56)))
		draw_string(font,spot,hint,HORIZONTAL_ALIGNMENT_LEFT,-1,hint_size,Color(Color.WHITE,glow))
