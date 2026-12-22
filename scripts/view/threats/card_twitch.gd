class_name CardTwitch
extends Node
## The card below a piece that is slammed on it: the edge that is hit stays down, the other
## one jumps up, and the card rocks back to exactly where it was. Several hits add up.

static var studio_profile := preload("res://design/studio.tres")
const STEP := 1.0 / 240.0
## How soon the rocking dies away; at 1 the card would not rock at all.
const DAMPING := 0.34

var _card: Node3D
var _home := Transform3D.IDENTITY
## Towards the edge that is down, as long as the opposite edge is high.
var _lean := Vector2.ZERO
var _speed := Vector2.ZERO
var _late := 0.0


func _ready() -> void:
	_card = get_parent()
	_home = _card.transform
	set_process(false)


## `at` is the place on the card, from its middle.
func hit(at: Vector2) -> void:
	var way := at / LocationView.THREAT_SIZE
	way = way.normalized() if way.length() > 0.1 else Vector2.DOWN
	# This much speed lifts the edge to `karte_zucken` before it falls back.
	_speed += way * studio_profile.karte_zucken * _pace() * exp(DAMPING * acos(DAMPING) / sqrt(1.0 - DAMPING * DAMPING))
	set_process(true)


func at_rest() -> bool:
	return not is_processing()


func _process(delta: float) -> void:
	_late += minf(delta, 0.1)
	while _late >= STEP:
		_late -= STEP
		var pace := _pace()
		_speed += (-_lean * pace * pace - _speed * 2.0 * DAMPING * pace) * STEP
		_lean += _speed * STEP
	if _lean.length() < 0.002 and _speed.length() < 0.06:
		_lean = Vector2.ZERO
		_speed = Vector2.ZERO
		_late = 0.0
		_card.transform = _home
		set_process(false)
		return
	var way := _lean.normalized()
	var reach := way.abs().dot(LocationView.THREAT_SIZE)
	_card.transform = _home * Transform3D(Basis(Vector3(way.y, 0.0, -way.x), _lean.length() / reach) if way != Vector2.ZERO else Basis.IDENTITY,
		Vector3.UP * _lean.length() * 0.5)


func _pace() -> float:
	return PI / (maxf(studio_profile.karte_zucken_dauer, 0.02) * sqrt(1.0 - DAMPING * DAMPING))
