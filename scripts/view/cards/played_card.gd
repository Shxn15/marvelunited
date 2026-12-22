class_name PlayedCard
extends CardPaper
## A played card on its way from the hand into the storyline (WipSettings.STORY_PLAY). It
## draws back, flies off in an arc, grows smaller and turns once around its upright axis.
## The second time it stands on its edge it becomes the storyline card, which nobody can
## see, and then it lands flat and exactly in its place. One sheet of paper all the way;
## every pose follows from the time alone (FlightLayer.Flight.steer).

## The storyline card with the golden tab below it.
const PLACE := Vector2(StoryStrip.CARD.x, 88.0)
## The part of the turn at which the print changes: on the edge, the back just gone and the
## front not there yet.
const SWAP := 0.75
## Speed at the landing, compared with an even flight: sideways, and down onto the table.
const GLIDE := 0.9
const DROP := 1.45

## The storyline card, printed once for the last part of the way.
var _strip: SubViewport
var _from := Vector2.ZERO
var _goal := Vector2.ZERO
var _angle := 0.0
var _zoom := 1.0
var _unfolded := 1.0
var _folded_height := HAND.y
var _held := Vector2.ZERO
var _lit := 0.0
var _shone := 0.0
## Height on the screen in the hand and in the storyline.
var _high := 1.0
var _low := 1.0
var _side := 1.0
var _bulge := Vector2.UP
## The storyline side is up.
var _landing := false


## The flight of the storyline's `entry` to `strip`, its place there. `launch`: where the card
## is in the hand (PlayAnimator.note_card). The caller sets the duration and what follows.
static func flight(entry: Dictionary, villain: VillainState, launch: Dictionary, strip: StoryStrip) -> FlightLayer.Flight:
	var played := PlayedCard.new()
	played._take(entry, launch)
	played._aim(strip, entry, villain)
	var result := FlightLayer.Flight.new()
	result.paper = played
	result.steer = played.fly
	return result


## A card that is played face down shows its back all the way.
func _take(entry: Dictionary, launch: Dictionary) -> void:
	var card: HeroCard = entry.card
	dress(null if entry.get("facedown", false) else ActionArt.front(card), HAND)
	cover(TableStyle.hud_portrait(card.owner_id), entry.hero.color)
	_from = launch.centre
	_angle = launch.rotation
	_zoom = launch.zoom
	_unfolded = launch.unfolded
	_folded_height = launch.height
	_held = launch.lean
	_lit = launch.rim
	_shone = launch.shine


## Where it goes, and the print of the storyline card that will lie there.
func _aim(strip: StoryStrip, entry: Dictionary, villain: VillainState) -> void:
	var place := strip.get_global_transform()
	_goal = place * (PLACE * 0.5)
	_high = HAND.y * _zoom
	_low = PLACE.y * place.get_scale().y
	var way := _goal - _from
	_side = -1.0 if way.x < 0.0 else 1.0
	# The arc always bulges upwards; straight up it swings out to the side.
	_bulge = way.orthogonal().normalized()
	if not is_zero_approx(_bulge.y):
		_bulge *= -signf(_bulge.y)
	_strip = SubViewport.new()
	_strip.disable_3d = true
	_strip.transparent_bg = true
	_strip.gui_disable_input = true
	_strip.size_2d_override = Vector2i(PLACE)
	_strip.size_2d_override_stretch = true
	# A little finer than on the screen, because the card is larger on the way.
	_strip.size = Vector2i(PLACE * place.get_scale().y * strip.get_viewport().get_final_transform().get_scale().y * 1.4)
	_strip.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_strip)
	var landed := StoryStrip.new()
	landed.setup(entry, villain, strip.number, true)
	_strip.add_child(landed)


## Lays the card where it is `seconds` after the start of a flight that takes `duration`.
func fly(seconds: float, duration: float) -> void:
	var start := minf(studio_profile.ausholen_dauer, duration * 0.4)
	var back := 1.0 - pow(1.0 - clampf(seconds / maxf(start, 0.001), 0.0, 1.0), 3.0)
	var t := clampf((seconds - start) / maxf(duration - start, 0.001), 0.0, 1.0)
	var spin := smoothstep(0.0, 1.0, t)
	if spin >= SWAP and not _landing:
		_landing = true
		dress(_strip.get_texture(), PLACE)
		cut_out(true)
	var way := _speed_up(t, GLIDE)
	var fall := _speed_up(t, DROP)
	var pull := back * (1.0 - smoothstep(0.0, 0.3, t))
	var height := _high * pow(_low / _high, fall) * (1.0 + 0.05 * pull)
	var from := _from + (_from - _goal).normalized() * studio_profile.ausholen_weg * back
	place(from.lerp(_goal, way) + _bulge * studio_profile.ausspielen_bogen * sin(PI * way),
		lerp_angle(_angle, 0.0, smoothstep(0.0, 0.5, t)) + _side * 0.16 * sin(TAU * way), height / whole.y)
	if not _landing:
		fold(lerpf(_unfolded, 1.0, back), lerpf(_folded_height, HAND.y, back))
	turn = _side * (TAU * spin - 0.18 * pull)
	lean = _held * (1.0 - back) + Vector2(0.0, -deg_to_rad(studio_profile.ausspielen_neigung) * sin(PI * minf(t * 1.25, 1.0)) + 0.12 * pull)
	rim = _lit * (1.0 - smoothstep(0.0, 0.25, t))
	shine = _shone * (1.0 - back)
	gleam = studio_profile.ausspielen_lichtreflex
	lift = 1.0 + 0.4 * sin(PI * t) - smoothstep(0.6, 1.0, t)
	shade = 1.0 - smoothstep(0.85, 1.0, t)


## 0 to 1 from a standing start, still at `speed` times the average at the end.
static func _speed_up(t: float, speed: float) -> float:
	return t * t * (3.0 - speed + (speed - 2.0) * t)
