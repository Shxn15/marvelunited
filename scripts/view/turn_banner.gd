class_name TurnBanner
extends Control
## Jeder Zug kommt in die Warteschlange, auch wenn der Schurke automatisch
## abgehandelt wird und die Engine im selben Frame den Helden aufruft.

## The bolt has struck: the table shakes and answers.
signal struck(hostile: bool)

const Art := preload("res://scripts/view/turn/turn_art.gd")
const DURATION := Art.Impulse.DURATION
const EXIT := DURATION - Art.Impulse.RELEASE
var _art := Art.new()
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
var _elapsed := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 100
	add_child(_art)
	resized.connect(_pose)
	hide()


func announce(id: String, actor_name: String) -> void:
	# A whole villain turn and the next hero can arrive on the same frame.
	var hostile := game != null and game.villain != null and game.villain.id == id
	_queue.append([id, actor_name, hostile])
	if not visible and not parked:
		_next()


func _next() -> void:
	if _queue.is_empty():
		_art.clear()
		hide()
		return
	var actor: Array = _queue.pop_front()
	_actor = actor[0]
	held = _holds(_actor)
	_art.prepare(_actor, actor[1], actor[2])
	_elapsed = 0.0
	show()
	_sound("turn", 0.0, 1.08)
	_pose()


func _sound(key: String, db: float, pitch: float) -> void:
	var session := ReleaseSessionService.lookup(self)
	if session != null:
		session.sound(key, db, pitch * (0.86 if _art.villain else 1.0))


## Holds when another hero than the last one takes over; the same hero announced
## again (e.g. after an extra master plan) does not wait.
func _holds(id: String) -> bool:
	if game == null or not game.heroes.any(func(h: HeroState) -> bool: return h.id == id and h.index not in game.bot_heroes and not game.away_heroes.has(h.index)):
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
	_art.clear()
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
	if not visible:
		return
	var before := _elapsed
	_elapsed += delta
	if _elapsed >= DURATION and not held:
		_next()
		return
	if before < Art.Impulse.HIT and _elapsed >= Art.Impulse.HIT and _elapsed < 0.32:
		_sound("turn_crash", Art.Strike.studio_profile.banner_lautstaerke, 1.0)
		struck.emit(_art.villain)
	if not held and before < DURATION - EXIT and _elapsed >= DURATION - EXIT:
		_sound("card_swish", -6.0, 1.48)
	_pose()


func _departure() -> float:
	return 0.0 if held else clampf((_elapsed - (DURATION-EXIT))/EXIT, 0.0, 1.0)


func _pose() -> void:
	if not visible:
		return
	_art.pose(size, _elapsed, _departure(), held)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Art.Strike.backdrop(_art._impulse.beat, _art.villain, _departure()))
