extends RefCounted
## A short hop from the actual board position, then a separate recoil.
## All movement lives in the playback tween, so a skip also seeks home.
var actor: Puck
var home: Vector3
var direction := Vector3.RIGHT
static var studio_profile := preload("res://design/studio.tres")
## WIP "Drehung beim Schlag": the picture of the hero winds up, turns through the blow and
## swings back by itself; the foot keeps its attitude. 1: the blow goes to the right.
var _side := 1.0
## Both stand still for this long at the contact: the eye sees the hit.
const FREEZE := 0.045


func approach(tween: Tween, hero: Puck, tile: LocationView, hit: Vector3, clearance: float) -> void:
	if hero and hero.is_moving():
		hero.move_to(hero._move_target, false)
	if not hero or not hero.visible or not tile.contains(hero.global_position):
		tween.tween_interval(0.08)
		return
	actor = hero
	home = hero.global_position
	var delta := Vector3(hit.x - home.x, 0, hit.z - home.z)
	if delta.length_squared() > 0.0001:
		direction = delta.normalized()
	var pull := home - direction * 0.18
	var reach := maxf(0.0, delta.length() - clearance * hero.scale.x)
	var contact := home + direction * reach + Vector3.UP * 0.065
	var stand := actor.swinging()
	if stand != null:
		_side = -1.0 if (actor.global_basis.inverse() * direction).x < -0.05 else 1.0
	var from := stand.angle() if stand != null else 0.0
	var wind := -_side * deg_to_rad(studio_profile.schlag_ausholen)
	tween.tween_property(actor, "global_position", pull, 0.075).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if stand != null:
		tween.parallel().tween_method(stand.swing, from, wind, 0.075).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_method(_hop.bind(pull, contact), 0.0, 1.0, 0.135).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if stand != null:
		tween.parallel().tween_method(stand.swing, wind, _side * deg_to_rad(studio_profile.schlag_drehung), 0.135).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
		tween.tween_callback(stand.release.bind(0.0, FREEZE))


## From the start of approach() to the contact.
func seconds() -> float:
	return 0.21 if actor != null else 0.08


func _hop(t: float, start: Vector3, end: Vector3) -> void:
	actor.global_position = start.lerp(end, t) + Vector3.UP * (0.25 * sin(t * PI))


func recover(tween: Tween) -> void:
	if actor:
		tween.parallel().tween_property(actor, "global_position", home, 0.21 - FREEZE).set_delay(FREEZE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func recoil(tween: Tween, target: Node3D, distance: float) -> void:
	var rest := target.global_position
	var knock := rest + (direction * distance if actor else Vector3.ZERO) + Vector3.UP * distance * 0.55
	var struck: HoloStand = target.swinging() if target is Puck else null
	if struck != null:
		# The card that is hit gives way to the same side.
		tween.tween_callback(struck.release.bind(_side * deg_to_rad(studio_profile.schlag_wegdrehen), FREEZE))
	tween.tween_property(target, "global_position", knock, 0.075).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(target, "global_position", rest, 0.175).from(knock).set_delay(0.075).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
