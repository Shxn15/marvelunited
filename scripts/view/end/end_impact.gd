class_name EndImpact
extends Control
## WIP: the impact pictures between the table and the end screen, as in an anime: speed lines
## close in, one breath of black, then the villain in ink. Beaten, he is struck in two and the
## hero's banner sweeps him away; as the winner he stands whole, seen from below, comes closer
## once and the lines fly past the viewer. Everything is drawn from his portrait
## (tools/make_villain_ink.py), no villain needs a picture of his own.
##
## Counted in exposures of 1/60 s. A click or key ends it at once.

## The end screen can be seen from now on, below the last lines.
signal revealed
signal finished

const INK := preload("res://scripts/view/end/impact_ink.gdshader")
const TRAILS := preload("res://scripts/view/end/impact_trails.gdshader")
const HEADS := "res://data/villain_ink.json"
const PAPER := Color("#fbfbf6")
const BLACK := Color("#07060d")
## Frames in which both shaders are only made ready, on a few pixels.
const WARM := 2
const STEP := 2
## The lines close in: how near, how many, one line per step.
const CLOSING := [Vector2(0.80, 0.16), Vector2(0.62, 0.26), Vector2(0.46, 0.36), Vector2(0.32, 0.46), Vector2(0.20, 0.58)]
const BREATH := 2
## Exposures, picture (index in WON / LOST), shake in pixels of 900.
const WON_SHOTS := [[2, 0, Vector2(14, -8)], [2, 0, Vector2(-9, 6)], [2, 1, Vector2(5, 3)], [2, 1, Vector2.ZERO],
	[2, 2, Vector2(-12, 7)], [2, 3, Vector2(7, -4)], [2, 3, Vector2.ZERO]]
const LOST_SHOTS := [[2, 0, Vector2(0, 16)], [2, 0, Vector2(0, -9)], [3, 1, Vector2(0, 4)], [3, 2, Vector2.ZERO],
	[2, 3, Vector2(0, 20)], [2, 3, Vector2(0, -11)], [4, 4, Vector2(0, 5)], [4, 5, Vector2.ZERO], [4, 3, Vector2.ZERO]]
const WON := [{"seed": 1.0}, {"seed": 5.0}, {"seed": 2.0, "negative": true}, {"seed": 6.0, "negative": true}]
const LOST := [{"seed": 1.0}, {"seed": 5.0}, {"seed": 9.0}, {"seed": 2.0, "near": true}, {"seed": 6.0, "near": true}, {"seed": 10.0, "near": true}]
const SWEEP := [0.30, 0.78, 1.35]
## The lines leave: how near, how many.
const LEAVING := [Vector2(-0.12, 0.80), Vector2(0.02, 0.66), Vector2(0.18, 0.52), Vector2(0.36, 0.42), Vector2(0.54, 0.34), Vector2(0.74, 0.26), Vector2(0.96, 0.2)]

static var studio_profile := preload("res://design/studio.tres")
static var _heads := {}
var won := false
var _shots: Array
var _time := 0.0
var _frames := 0
var _shown := false
var _over := false
var _head: Array
var _size := Vector2.ONE
var _copy := BackBufferCopy.new()
var _trails := ColorRect.new()
var _picture := ColorRect.new()
var _lines := ShaderMaterial.new()
var _ink := ShaderMaterial.new()


## The villain on the pictures: of a team the one who acted or fell last.
static func face(game: GameController) -> String:
	if game.six == null:
		return game.villain.id
	var place := game.active_hero().location if game.won else game.villain.location
	for m: SixEncounter.Member in game.six.members.values():
		if m.location == place and (m.health <= 0) == game.won:
			return m.id
	return game.six.members.keys()[0]


static func picture_path(id: String) -> String:
	return "res://assets/figures/ink/%s.png" % id


static func heads() -> Dictionary:
	if _heads.is_empty():
		_heads = JSON.parse_string(FileAccess.get_file_as_string(HEADS))
	return _heads


static func ready_for(id: String) -> bool:
	return heads().has(id) and ResourceLoader.exists(picture_path(id))


func _init(id: String, victory: bool) -> void:
	won = victory
	_shots = WON_SHOTS if won else LOST_SHOTS
	_head = heads()[id]
	var tones: Texture2D = load(picture_path(id))
	_size = Vector2(tones.get_width() / float(tones.get_height()), 1.0) / float(_head[2])
	_ink.shader = INK
	_ink.set_shader_parameter("tones", tones)
	_ink.set_shader_parameter("mask", mask_of(id))
	_ink.set_shader_parameter("paint", load("res://assets/gui/hud/turn_flames.webp"))
	_ink.set_shader_parameter("head", Vector2(_head[0], _head[1]))
	_lines.shader = TRAILS


## The outline of a figure; a picture without one is taken whole.
static func mask_of(id: String) -> Texture2D:
	var path := HoloStand.mask_path(id)
	if ResourceLoader.exists(path):
		return load(path)
	var whole := Image.create(4, 4, false, Image.FORMAT_L8)
	whole.fill(Color.WHITE)
	return ImageTexture.create_from_image(whole)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_copy)
	for part: Array in [[_trails, _lines], [_picture, _ink]]:
		var pane: ColorRect = part[0]
		pane.material = part[1]
		pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pane.size = Vector2(2, 2)
		add_child(pane)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		finish()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
		get_viewport().set_input_as_handled()
		finish()


## Ends it at once, also for a click.
func finish() -> void:
	if _over:
		return
	_over = true
	_reveal()
	finished.emit()
	queue_free()


## How long all of it takes, in seconds.
func duration() -> float:
	return (_opening() + _shot_time() + (SWEEP if won else LEAVING).size() * STEP) / 60.0 * studio_profile.impact_dauer


func _opening() -> int:
	return CLOSING.size() * STEP + BREATH


func _shot_time() -> int:
	return _shots.reduce(func(sum: int, shot: Array) -> int: return sum + int(shot[0]), 0)


func _process(delta: float) -> void:
	_frames += 1
	if _over or _frames <= WARM:
		return
	# Building the end screen takes a moment: no picture is skipped for it.
	_time += minf(delta, 1.0 / 30.0) / maxf(0.01, studio_profile.impact_dauer)
	show_at(floori(_time * 60.0 + 0.001))


## The picture of one exposure.
func show_at(tick: int) -> void:
	_trails.size = size
	_picture.size = size
	var aspect := size.x / maxf(size.y, 1.0)
	_lines.set_shader_parameter("aspect", aspect)
	_ink.set_shader_parameter("aspect", aspect)
	if tick < CLOSING.size() * STEP:
		var i := floori(tick / float(STEP))
		_draw_lines(CLOSING[i], 20.0 + i, 0.018 * (i + 1), 1.0 - 0.13 * i)
		return
	tick -= CLOSING.size() * STEP
	if tick < BREATH:
		_draw_lines(Vector2(-9.0, 1.0), 0.0, 0.0, 0.0)
		return
	_reveal()
	tick -= BREATH
	for shot: Array in _shots:
		if tick < int(shot[0]):
			_draw_picture(shot[1], shot[2] / 900.0, aspect)
			return
		tick -= int(shot[0])
	var i := floori(tick / float(STEP))
	if i >= (SWEEP if won else LEAVING).size():
		finish()
	elif won:
		_ink.set_shader_parameter("sweep", SWEEP[i])
	else:
		_draw_lines(LEAVING[i], 80.0 + i, maxf(0.0, 0.10 - 0.02 * i), 1.0)


func _reveal() -> void:
	if _shown:
		return
	_shown = true
	revealed.emit()


func _draw_lines(pose: Vector2, number: float, pull: float, bright: float) -> void:
	_trails.show()
	_picture.hide()
	for entry: Array in [["front", pose.x], ["keep", pose.y], ["seed", number], ["pull", pull], ["bright", bright]]:
		_lines.set_shader_parameter(entry[0], entry[1])


func _draw_picture(number: int, shake: Vector2, aspect: float) -> void:
	_trails.hide()
	_picture.show()
	var pose: Dictionary = (WON if won else LOST)[number]
	var negative: bool = pose.get("negative", false)
	var near: bool = pose.get("near", false)
	var at := Vector2(aspect * 0.5, 0.35 if near else 0.33)
	var tall := 1.80 if near else 1.30
	if won:
		at = Vector2(aspect * 0.5 + (0.145 if negative else 0.09), 0.30)
		tall = 1.40 if negative else 1.25
	var values := {
		"seed": pose.seed, "shake": shake * studio_profile.wackeln_staerke, "at": at, "dim": _size * tall,
		"light": BLACK if negative else PAPER, "ink": PAPER if negative else BLACK,
		"focus": Vector2(aspect * 0.5, 0.5) if won else at, "crack": 1.0 if won else 0.0, "sweep": 0.0,
		"hole": 0.30 if won else 0.40 if near else 0.27, "low": 0.0 if won else 0.30 if near else 0.62,
		"near": 9.0 if won else 0.74 if near else 0.66,
		"turn": (0.12 if negative else 0.05) if won else -0.07 if near else 0.05}
	for key: String in values:
		_ink.set_shader_parameter(key, values[key])
