class_name HandSwoosh
extends Control
## WIP "Heldenwechsel mit Swoosh" (WipSettings.HERO_SWAP): when somebody else takes over,
## the old hand of cards flies off to the right together with the turn banner. The new
## hand follows from the left, comes into focus and flashes in its hero's colour. It is
## one movement: it sets off when the banner does. A villain has no hand, so before a
## villain turn the old hand only leaves and afterwards the next one only arrives.
##
## This layer lies under the hand and keeps the old cards until they are gone. Purely
## visual: the new cards are at their places from the start (the offset transform never
## reaches input), and a press during the flight ends it and still hits its card.
## Duration, blur, zoom and colour are set in design/studio.tres.

static var studio_profile := preload("res://design/studio.tres")
const SHADER := preload("res://scripts/view/hand_swoosh.gdshader")
## Parts of the whole movement: the old hand is gone, the new one sets off, the card
## drawn for this turn is dealt into it.
const OLD_GONE := 0.44
const NEW_FROM := 0.24
const DEAL_AT := 0.8

enum Stage {REST, WAIT, MOVE}

var stage := Stage.REST
var _game: GameController
var _hand: HandView
var _banner: TurnBanner
## Who holds the hand; empty during a villain's turn.
var _holder := ""
var _armed := false
var _arrives := false
var _time := 0.0
var _color := Color.WHITE
var _old_look := _look()
var _new_look := _look()


func build(game: GameController, hand: HandView, banner: TurnBanner) -> void:
	name = "HandSwoosh"
	_game = game
	_hand = hand
	_banner = banner
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	anchor_right = hand.anchor_right
	anchor_top = hand.anchor_top
	anchor_bottom = hand.anchor_bottom
	offset_top = hand.offset_top
	# A resumed match shows the hand of the hero whose turn it is right away.
	if game.active_hero() != null and game.phase in [GameController.Phase.HERO_PLAY, GameController.Phase.HERO_ACTIONS]:
		_holder = _holder_of(game.active_hero().id)
	game.turn_started.connect(_on_turn)
	hand.replacing.connect(_on_replacing)
	set_process(false)


func busy() -> bool:
	return stage != Stage.REST


## In solo mode all heroes share one hand.
func _holder_of(id: String) -> String:
	if id == _game.villain.id:
		return ""
	return "team" if _game.solo_mode() else id


## The next change of cards belongs to this actor.
func _on_turn(id: String, _name: String) -> void:
	var holder := _holder_of(id)
	if holder == _holder:
		return
	_holder = holder
	_armed = WipSettings.enabled(WipSettings.HERO_SWAP)


## The table was laid out (TableSetup) with the hand of hero `shown`; now `next` begins.
func hand_on(shown: String, next: String) -> void:
	_holder = _holder_of(shown)
	_on_turn(next, "")


## The hand of hero `id` is on show again without having been away (a test is over).
func rest_with(id: String) -> void:
	finish(true)
	_holder = _holder_of(id)
	_armed = false


func _on_replacing(old: Array, fresh: Array, color: Color) -> void:
	if not _armed or (fresh.is_empty() and not _holder.is_empty()):
		return
	_armed = false
	if old.any(func(view: CardView) -> bool: return view.card.owner_id == _holder):
		return  # this hero's cards were already on show, e.g. for a choice
	if stage == Stage.MOVE:
		finish()
	if stage == Stage.WAIT and _arrives:
		# The banner still hides the change before: that hand was never seen.
		pass
	else:
		for view: CardView in old:
			view.rest()
			view.reparent(self, false)
	_arrives = not fresh.is_empty()
	_color = color
	stage = Stage.WAIT
	set_process(true)
	if _arrives:
		_hand.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		_place(_hand, -2.0, 0.0)


func _process(delta: float) -> void:
	if stage == Stage.WAIT:
		if not _banner.leaving():
			return
		_set_off()
	else:
		_time += delta / maxf(0.05, studio_profile.swoosh_dauer)
	if _time >= 1.0:
		finish()
		return
	# The old hand gathers speed like the banner, the new one brakes softly.
	var gone := clampf(_time / OLD_GONE, 0.0, 1.0)
	_place(self, gone * gone, gone)
	_paint(_old_look, gone, 0.0, 1.0 - smoothstep(0.75, 1.0, gone))
	if _arrives:
		var rest := 1.0 - clampf((_time - NEW_FROM) / (1.0 - NEW_FROM), 0.0, 1.0)
		_place(_hand, -pow(rest, 4.0), rest * rest)
		_paint(_new_look, pow(rest, 3.0), pow(rest, 0.8), smoothstep(0.0, 0.12, 1.0 - rest))
		if _time >= DEAL_AT:
			_hand.play_pending_draws()


func _set_off() -> void:
	stage = Stage.MOVE
	_time = 0.0
	_group(self, _old_look)
	if _arrives:
		_group(_hand, _new_look)
	var session := ReleaseSessionService.lookup(self)
	if session != null:
		session.sound("whoosh", -7.0)


## Everything at its place at once. A press asks for `now`: the drawn card is not dealt
## in but lies there, so that the press can hit it.
func finish(now := false) -> void:
	if stage != Stage.REST:
		stage = Stage.REST
		set_process(false)
		for view in get_children():
			remove_child(view)
			view.queue_free()
		for layer: Control in [self, _hand]:
			layer.offset_transform_enabled = false
			RenderingServer.canvas_item_set_canvas_group_mode(layer.get_canvas_item(), RenderingServer.CANVAS_GROUP_MODE_DISABLED)
			layer.material = null
			layer.queue_redraw()  # drops the quad the group was drawn with
		_hand.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_hand.play_pending_draws(now)


func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventKey) or not event.pressed:
		return
	if stage == Stage.REST and not WipSettings.enabled(WipSettings.HERO_SWAP):
		return
	# While the banner is up, a press only sends the banner away.
	if stage == Stage.MOVE or (stage == Stage.WAIT and not _banner.visible) or _hand.dealing():
		finish(true)


## `shift` in screen widths, `far` from 0 (at its place) to 1 (smallest).
func _place(layer: Control, shift: float, far: float) -> void:
	layer.offset_transform_enabled = true
	layer.offset_transform_visual_only = true
	layer.offset_transform_pivot_ratio = Vector2(0.5, 0.8)
	layer.offset_transform_position = Vector2(shift * size.x, 0.0)
	layer.offset_transform_scale = Vector2.ONE * (1.0 - far * studio_profile.swoosh_zoom)


func _paint(look: ShaderMaterial, speed: float, flash: float, fade: float) -> void:
	look.set_shader_parameter("reach", speed * studio_profile.swoosh_unschaerfe / maxf(1.0, get_viewport_rect().size.x))
	look.set_shader_parameter("tint", _color)
	look.set_shader_parameter("flash", flash * studio_profile.swoosh_farbe)
	look.set_shader_parameter("fade", fade)


## Draws all cards of a layer as one picture through `look`.
func _group(layer: Control, look: ShaderMaterial) -> void:
	layer.material = look
	var margin: float = studio_profile.swoosh_unschaerfe * get_viewport().get_screen_transform().get_scale().x + 8.0
	RenderingServer.canvas_item_set_canvas_group_mode(layer.get_canvas_item(),
		RenderingServer.CANVAS_GROUP_MODE_TRANSPARENT, margin, true, margin, false)


static func _look() -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = SHADER
	return look
