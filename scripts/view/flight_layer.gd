class_name FlightLayer
extends Control
## Short screen-space flights of cards and symbols above the HUD. Purely visual: the
## game state has already changed when a flight starts. Never blocks input. Any mouse
## button or key press ends every running flight at once (landing callbacks included)
## and still reaches its target, so no click is lost. With WIP "Aktionen ohne Wartezeit"
## the flights run to their end instead, next to whatever the player does.

## One moving picture. Positions are in this layer's (screen) coordinates.
class Flight extends RefCounted:
	var from: Rect2
	var to: Rect2
	var texture: Texture2D
	## Optional painter(canvas: CanvasItem, box: Rect2, alpha: float) instead of a texture.
	var painter: Callable
	## Optional sheet of paper (CardPaper) that flies instead; the layer keeps it until it lands.
	var paper: CardPaper
	## Optional func(seconds: float, duration: float) -> void: lays the paper itself, on a
	## way of its own.
	var steer: Callable
	var from_rotation := 0.0
	var to_rotation := 0.0
	var delay := 0.0
	var duration := 0.4
	## Sideways bulge of the path in pixels (positive bends to the right of travel).
	var arc := 0.0
	## Alpha over the last part of the flight, e.g. 0 to slip under a deck.
	var end_alpha := 1.0
	var glow := Color.TRANSPARENT
	var landed: Callable
	var elapsed := 0.0
	var frames := 0
	var finished := false

## The first two frames of a card that is thrown (PlayedCard, DrawnCard) count at most this
## long. The frame that builds the flight is often a long one, because its print is loaded
## then, and must not swallow the beginning.
const FIRST := 1.0 / 60.0

var _flights: Array[Flight] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 40


func add(flight: Flight) -> Flight:
	_flights.append(flight)
	if flight.paper != null:
		add_child(flight.paper)
		_lay(flight)
	queue_redraw()
	return flight


func busy() -> bool:
	return not _flights.is_empty()


## Lands every flight at once; used for "skip" and before a new hand is shown.
func finish_all() -> void:
	var landing := _flights.duplicate()
	_flights.clear()
	for flight in landing:
		_land(flight)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if _flights.is_empty() or WipSettings.enabled(WipSettings.ACTION_FLOW):
		return
	if (event is InputEventMouseButton or event is InputEventKey) and event.pressed:
		finish_all()


func _process(delta: float) -> void:
	if _flights.is_empty():
		return
	for flight in _flights.duplicate():
		flight.elapsed += in_flight(delta, flight.frames) if flight.steer.is_valid() else delta
		flight.frames += 1
		if flight.elapsed >= flight.delay + flight.duration:
			_flights.erase(flight)
			_land(flight)
		elif flight.paper != null:
			_lay(flight)
	queue_redraw()


func _land(flight: Flight) -> void:
	if flight.finished:
		return
	flight.finished = true
	if flight.paper != null:
		flight.paper.queue_free()
	if flight.landed.is_valid():
		flight.landed.call()


## The time that counts for a thrown card after so many frames.
static func in_flight(delta: float, frames: int) -> float:
	return minf(delta, FIRST) if frames < 2 else delta


## Fast start, soft stop.
static func ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)


## How far along its way a flight is, 0 to 1.
static func _progress(flight: Flight) -> float:
	return ease_out((flight.elapsed - flight.delay) / maxf(0.001, flight.duration))


static func _centre(flight: Flight, t: float) -> Vector2:
	var a := flight.from.get_center()
	var b := flight.to.get_center()
	var centre := a.lerp(b, t)
	if absf(flight.arc) > 0.0 and a.distance_to(b) > 1.0:
		centre += (b - a).normalized().orthogonal() * flight.arc * sin(PI * t)
	return centre


static func _alpha(flight: Flight, t: float) -> float:
	return lerpf(1.0, flight.end_alpha, smoothstep(0.7, 1.0, t))


func _lay(flight: Flight) -> void:
	flight.paper.visible = flight.elapsed >= flight.delay
	if flight.steer.is_valid():
		flight.steer.call(maxf(0.0, flight.elapsed - flight.delay), flight.duration)
		return
	var t := _progress(flight)
	flight.paper.modulate.a = _alpha(flight, t)
	flight.paper.lift = 1.0 - t * 0.7
	flight.paper.place(_centre(flight, t), lerp_angle(flight.from_rotation, flight.to_rotation, t),
		lerpf(flight.from.size.x, flight.to.size.x, t) / flight.paper.whole.x)


func _draw() -> void:
	for flight in _flights:
		if flight.elapsed < flight.delay or flight.paper != null:
			continue
		var t := _progress(flight)
		var box_size := flight.from.size.lerp(flight.to.size, t)
		var alpha := _alpha(flight, t)
		draw_set_transform(_centre(flight, t), lerp_angle(flight.from_rotation, flight.to_rotation, t), Vector2.ONE)
		var box := Rect2(-box_size * 0.5, box_size)
		if flight.glow.a > 0.0:
			var halo := TableStyle.panel(Color.TRANSPARENT, 0, 9)
			halo.shadow_color = Color(flight.glow, flight.glow.a * alpha)
			halo.shadow_size = 14
			draw_style_box(halo, box)
		if flight.painter.is_valid():
			flight.painter.call(self, box, alpha)
		elif flight.texture != null:
			draw_texture_rect(flight.texture, box, false, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO)
