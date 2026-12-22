class_name PlanSlam
extends Control
## The villain's card comes to light (WipSettings.PLAN_SLAM): it shoots out of the deck and
## turns over on the way, hangs large above its place for the blink of an eye and comes down
## on it at full speed. The picture goes dark for that moment, a wave runs out from under the
## card and its print is pressed onto the table. Force instead of length: every pose follows
## from one clock, at(), for the playback as well as for the preview in MU Studio. The times
## and strengths are in design/studio.tres, group "Schurkenkarte aufdecken".

## The card has hit its place.
signal struck

static var studio_profile := preload("res://design/studio.tres")
## Parts of the time until the impact: out of the deck, turning over, coming down.
const OUT := 0.54
const TURN := Vector2(0.05, 0.6)
const FALL := 0.66
## Where it hangs, seen from its place: away from the edges of the screen, and how far the
## way there swings out.
const ABOVE := Vector2(44, 26)
const BEND := 46.0
## After the impact: how long the card stays pressed down, how deep, and the wave's run.
const HOLD := 0.04
const PRESS := 0.055
const WAVE := 0.24
const BANDS := 8
const SPLINTERS := 22
const NIGHT := Color(0.0, 0.008, 0.03)
const FLASH := Color(1.75, 1.65, 1.45)
## Above the hand cards and everything else on the table.
const FRONT := 60

var _plan: MasterPlanView
var _paper := CardPaper.new()
var _hit := false
var _dark := 0.0
var _wave := 1.0


## Takes the card from the deck. MasterPlanView shows it again from the impact on.
func _init(plan: MasterPlanView) -> void:
	_plan = plan
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	_paper.dress(plan._front, plan.size)
	_paper.cover(plan._back, plan._villain.color)
	add_child(_paper)
	plan.add_child(self)
	plan.thrown = true
	plan.z_index = FRONT
	plan.pivot_offset = plan.size * 0.5
	at(0.0)


## Until the next step of the villain's turn may follow.
func length() -> float:
	return studio_profile.aufdecken_dauer + studio_profile.aufdecken_nachhall


## The picture `seconds` after the start.
func at(seconds: float) -> void:
	var impact: float = studio_profile.aufdecken_dauer
	if seconds < impact:
		_plan.deal = seconds / impact
		_pose(seconds / impact)
		_dark = studio_profile.aufdecken_abdunkeln * smoothstep(0.35, 1.0, seconds / impact)
	else:
		if not _hit:
			_hit = true
			_paper.hide()
			_plan.deal = 1.0
			struck.emit()
		_ebb(seconds - impact)
	queue_redraw()


## Everything lies still; the plan goes on by itself.
func done() -> void:
	at(length())
	_plan.thrown = false
	_plan.z_index = 0
	queue_free()


## `t` runs from 0 in the deck to 1 at the impact.
func _pose(t: float) -> void:
	var out := 1.0 - pow(1.0 - pow(clampf(t / OUT, 0.0, 1.0), 1.5), 3.0)
	var fall := pow(clampf((t - FALL) / (1.0 - FALL), 0.0, 1.0), 2.6)
	var held := out * (1.0 - fall)
	var deck := _plan._origin
	var home := _plan.size * 0.5
	var small := deck.size.y / _plan.size.y
	# It keeps rising a little until it comes down.
	var high: float = studio_profile.aufdecken_groesse * (0.95 + 0.05 * smoothstep(OUT * 0.7, FALL + 0.08, t))
	var way := deck.get_center().lerp(home + ABOVE, out) + Vector2(BEND * sin(PI * out), 0.0)
	_paper.place(way.lerp(home, fall), -0.17 * sin(PI * out) + 0.05 * held, lerpf(small * pow(high / small, out), 1.0, fall))
	_paper.turn = -PI * (1.0 - smoothstep(TURN.x, TURN.y, t))
	var tilt := deg_to_rad(studio_profile.aufdecken_neigung)
	_paper.lean = Vector2(-0.5 * held, 0.8 * held - sin(PI * out)) * tilt
	_paper.gleam = studio_profile.aufdecken_lichtreflex
	_paper.lift = 1.5 * held


## `free` seconds after the impact: the light comes back, the wave runs out, the card springs
## back from under the blow. All of it is over at the end of the clock.
func _ebb(free: float) -> void:
	var after := maxf(studio_profile.aufdecken_nachhall, 0.001)
	var left := 1.0 - clampf(free / after, 0.0, 1.0)
	var loose := maxf(0.0, free - HOLD)
	_dark = studio_profile.aufdecken_abdunkeln * pow(1.0 - clampf(free / minf(studio_profile.aufdecken_aufhellen, after), 0.0, 1.0), 2.0)
	_wave = clampf(free / minf(WAVE, after), 0.0, 1.0)
	_plan.scale = Vector2.ONE * (1.0 - PRESS * left * exp(-15.0 * loose) * cos(32.0 * loose))
	_plan.self_modulate = Color.WHITE.lerp(FLASH, left * exp(-20.0 * free))


## Darkness, wave and splinters, all of it behind the card.
func _draw() -> void:
	if _dark > 0.0:
		draw_rect(get_global_transform().affine_inverse() * get_viewport_rect(), Color(NIGHT, _dark))
	var strength: float = studio_profile.aufdecken_druckwelle
	if _wave >= 1.0 or strength <= 0.0:
		return
	var plate := _plan.frame()
	var tint := _plan._villain.color.lightened(0.15)
	var far := (1.0 - pow(1.0 - _wave, 3.0)) * strength
	var fade := pow(1.0 - _wave, 1.5)
	var ring := CardPaper.outline(plate.grow(66.0 * far), 10.0 + 56.0 * far)
	ring.append(ring[0])
	# Many thin layers: the wave has no edge of its own.
	for layer in BANDS:
		var width := 66.0 * (1.0 - float(layer) / BANDS)
		draw_polyline(ring, Color(tint, (0.055 + 0.022 * layer) * fade), width * (0.35 + 0.65 * fade), true)
	_splinters(plate, tint, far, strength)


## Ink splinters like those of a hit on the table (ComicImpact), from below the plate's edge.
func _splinters(plate: Rect2, tint: Color, far: float, strength: float) -> void:
	for i in SPLINTERS:
		# Every side of the plate gets the same number.
		var ray := Vector2.from_angle(TAU * (i + 0.3 * sin(i * 5.1)) / SPLINTERS)
		ray /= maxf(absf(ray.x), absf(ray.y))
		var edge := plate.get_center() + plate.size * 0.5 * ray
		var way := (ray + (Vector2(ray.x, 0) if absf(ray.x) > absf(ray.y) else Vector2(0, ray.y))).normalized()
		var size := (1.0 - _wave) * strength * (0.75 + 0.35 * sin(i * 7.6))
		if size < 0.06:
			continue
		var tip := edge + way * (16.0 + 100.0 * far * (0.72 + 0.28 * cos(i * 4.3)))
		var side := way.orthogonal() * 11.0 * size
		var splinter := PackedVector2Array([tip, tip - way * 88.0 * size + side, tip - way * 88.0 * size - side])
		draw_colored_polygon(splinter, CardPaper.CREAM if i % 3 == 0 else tint)
		splinter.append(tip)
		draw_polyline(splinter, ComicImpact.INK, 1.6, true)
