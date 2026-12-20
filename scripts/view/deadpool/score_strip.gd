extends Control
## A single counter owns the burst. Refreshes can coalesce into it without
## suspending board input, consuming match RNG or starting a sound loop.
const Kit := preload("res://scripts/view/stats/stats_kit.gd")
const RAIL := preload("res://assets/gui/deadpool/score_rail.svg")
const FACE := preload("res://assets/gui/deadpool/mask.svg")
const IMPACT := preload("res://assets/gui/deadpool/impact.svg")
const INK := Color("#070d21")
const GOLD := Color("#ffda52")
const LIMITS := [0, 10, 25, 40, 50]
var total: Label
var rank: Label
var goal: Label
var change: Label
var ink: TextureRect
var mask: TextureRect
var sheen: ShaderMaterial
var previous := 0
var batch := 0
var initialized := false
var fill := 0.0:
	set(value):
		fill = value
		queue_redraw()
var burst := 1.0:
	set(value):
		burst = value
		if ink and ink.visible:
			ink.modulate.a = 1.0 - smoothstep(0.5, 0.9, burst)
			ink.scale = Vector2.ONE * (0.6 + 0.4 * smoothstep(0.0, 0.16, burst))
		queue_redraw()
var _tick: Tween
var _flare: Tween
var _meter: Tween


func _ready() -> void:
	name = "ScoreStrip"
	set_anchors_preset(PRESET_TOP_RIGHT)
	offset_left = -281
	offset_right = -24
	offset_top = 103
	offset_bottom = 165
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask = HudSkin.picture(self, FACE, Rect2(6, 6, 46, 46))
	mask.pivot_offset = mask.size / 2
	mask.rotation = -0.14
	sheen = ShaderMaterial.new()
	sheen.shader = preload("res://scripts/view/deadpool/pool_foil.gdshader")
	sheen.set_shader_parameter("mask", true)
	mask.material = sheen
	total = Kit.label(self, "0", Rect2(59, 0, 53, 54), 39, GOLD, HudSkin.count_font, true)
	total.pivot_offset = total.size / 2
	rank = Kit.label(self, "", Rect2(114, 3, 134, 26), 16, Kit.WHITE, HudSkin.italic)
	goal = Kit.label(self, "", Rect2(114, 25, 136, 21), 14, Kit.PALE, HudSkin.count_font)
	ink = HudSkin.picture(self, IMPACT, Rect2(-92, -10, 102, 79))
	ink.pivot_offset = ink.size / 2
	ink.hide()
	change = Kit.label(self, "", Rect2(0, 0, 85, 46), 31, GOLD, HudSkin.italic, true)
	change.add_theme_color_override("font_outline_color", INK)
	change.add_theme_constant_override("outline_size", 9)
	change.pivot_offset = change.size / 2
	change.hide()


func refresh(game: GameController) -> void:
	var points := game.points()
	var delta := points - previous
	if initialized and delta == 0:
		return
	var before := rank.text
	Kit.Draft.fit(rank, game.score_rank(), 17)
	var target := 0
	var floor_value := -10
	for limit in LIMITS:
		target = limit
		if points < limit:
			break
		floor_value = limit
	var fraction := 1.0 if points >= 50 else clampf(float(points - floor_value) / (target - floor_value), 0.0, 1.0)
	goal.text = "PUNKTE   /   MAX. RANG" if points >= 50 else "PUNKTE   /   NOCH %d BIS %d" % [target - points, target]
	Kit.Draft.fit(goal, goal.text, 14)
	Kit.Draft.fit(total, str(points), 39)
	if initialized and not game.spectator:
		if _meter:
			_meter.kill()
		_meter = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if before != rank.text and delta > 0:
			_meter.tween_property(self, "fill", 1.0, 0.12)
			_meter.tween_property(self, "fill", 0.0, 0.0)
		_meter.tween_property(self, "fill", fraction, 0.26)
		_feedback(delta, before != rank.text)
	else:
		fill = fraction
	initialized = true
	previous = points


func _feedback(delta: int, promoted: bool) -> void:
	if _tick:
		_tick.kill()
	if _flare and _flare.is_running() and burst < 0.58 and signi(delta) == signi(batch):
		batch += delta
	else:
		batch = delta
	if _flare:
		_flare.kill()
	var strong := absi(batch) >= 5 or promoted
	_tick = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	total.scale = Vector2.ONE * (1.22 if strong else 1.11)
	_tick.tween_property(total, "scale", Vector2.ONE, 0.22)
	rank.modulate = GOLD if promoted else Color.WHITE
	_tick.tween_property(rank, "modulate", Color.WHITE, 0.42)
	change.text = "%+d" % batch
	change.add_theme_color_override("font_color", GOLD if batch > 0 else Color("#ff716a"))
	change.position = Vector2(-85, 20)
	change.scale = Vector2.ONE * 0.7
	change.modulate.a = 1.0
	change.rotation = -0.13
	change.show()
	ink.visible = strong and batch > 0
	burst = 0.0
	var duration := 0.74 if strong else 0.48
	_flare = create_tween().set_parallel()
	if strong:
		_flare.tween_method(func(t: float): sheen.set_shader_parameter("phase", t), 0.0, 1.0, 0.56)
		_flare.tween_property(mask, "rotation", -0.14, 0.40).from(-0.49 if batch > 0 else 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flare.tween_property(self, "burst", 1.0, duration)
	_flare.tween_property(change, "scale", Vector2.ONE * (1.18 if strong else 1.0), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flare.tween_property(change, "position:y", -4, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_flare.tween_property(change, "modulate:a", 0.0, 0.19).set_delay(duration - 0.19)
	_flare.chain().tween_callback(change.hide)


func _draw() -> void:
	draw_texture_rect(RAIL, Rect2(-5, -2, 269, 65), false)
	draw_rect(Rect2(113, 48, 127, 4), Color("#32445e"))
	draw_rect(Rect2(113, 48, 127 * fill, 4), GOLD)
	if burst < 1 and ink.visible and burst < 0.75:
		for i in 12:
			var dir := Vector2.from_angle(i * TAU / 12)
			var pos := Vector2(-42, 25) + dir * (20 + 27 * sqrt(burst))
			draw_line(pos, pos + dir * (11 - burst*10), Color(GOLD, 1.0 - burst), 3, true)
