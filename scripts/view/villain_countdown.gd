class_name VillainCountdown
extends Control
## WIP countdown (WipSettings.COUNTDOWN) below the storyline label: one point per hero
## card until the villain plays. Played cards are dark rings, the remaining ones glow,
## and the last point, the card that starts the villain turn, is red and pulses;
## faster when it is the next card.

const SPACING := 16.0
const RADIUS := 5.0
const USED := Color("#35557a")
const OPEN := Color("#8bd9ff")
const TRIGGER := Color("#ff5a4a")

var played := 0
var interval := 0
var _time := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func refresh(game: GameController) -> void:
	visible = not game.hunting() and WipSettings.enabled(WipSettings.COUNTDOWN) and (not game.training_mode() or game.training_villain_turns)
	played = clampi(game.hero_cards_since_villain, 0, game.effective_villain_interval())
	interval = maxi(1, game.effective_villain_interval())
	var left := interval - played
	tooltip_text = "Der Schurke ist nach der kommenden Heldenkarte am Zug." if left <= 1 \
		else "Schurkenzug nach %d weiteren Heldenkarten (%d von %d gespielt)." % [left, played, interval]
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var y := size.y * 0.5
	# Long delays still fit: the points move closer together.
	var step := minf(SPACING, (size.x - 2.0 * RADIUS - 2.0) / maxf(1.0, interval - 1))
	for i in interval:
		var centre := Vector2(RADIUS + 1.0 + i * step, y)
		if i < played:
			draw_circle(centre, RADIUS - 0.8, USED, false, 1.6, true)
			continue
		var last := i == interval - 1
		var tint := TRIGGER if last else OPEN
		var beat := 0.0
		if last:
			var speed := 9.0 if played == interval - 1 else 4.5
			beat = 0.5 + 0.5 * sin(_time * speed)
		draw_circle(centre, RADIUS * (1.9 + 0.7 * beat), Color(tint, 0.10 + 0.18 * beat), true, -1.0, true)
		draw_circle(centre, RADIUS * (1.0 + 0.22 * beat), tint, true, -1.0, true)
		draw_circle(centre - Vector2(1.2, 1.2), RADIUS * 0.38, Color(1, 1, 1, 0.75), true, -1.0, true)


func _make_custom_tooltip(for_text: String) -> Object:
	return TableStyle.readable_tooltip(for_text)
