extends RefCounted
## WIP "Letzter Treffer in Zeitlupe": the hit that wins the match, on one clock. The hero
## leaps, the camera goes in, the villain lifts off in slow motion and is hurled off the
## table; the end screen comes after that. Slow motion is a tempo of this clock only, never
## Engine.time_scale. Times and strengths: design/studio.tres, group "Besiegt".

static var studio_profile := preload("res://design/studio.tres")
## Moments for the default length of two seconds; another length stretches all of them.
const LENGTH := 2.0
const DRAW := 0.12
const CONTACT := 0.30
const HOLD := 0.08
const SLOW_END := 1.22
const FAST := 1.36
## Flight of the villain in its own time.
const FLIGHT := 0.60
const LIFT := 9.5
const FALL := 11.0
const SPIN := 13.0
## How far the camera looks after the villain.
const FOLLOW := 0.45

var _stage: PlaybackStage
var _pawn: Puck
var _hero: Puck
var _cue: Dictionary
var _from: Vector3
var _far := Vector3.ZERO
var _home: Vector3
var _reach: Vector3
var _turn: Basis
var _impact: Node
var _hit := false
var _loose := false
var _last := 0.0
var _flown := 0.0


## True for the damage cue that ends the match: this enemy was the last one to fall.
static func wins(g: GameController, e: Dictionary) -> bool:
	if e.kind != "damage" or e.actor is HeroState or int(e.actor.health) > 0:
		return false
	if g.six:
		return g.six.members.values().all(func(m: SixEncounter.Member) -> bool: return m.health <= 0)
	return g.game_over and g.won


static func play(stage: PlaybackStage, e: Dictionary, pawn: Puck) -> void:
	var blow := new()
	blow._stage = stage
	blow._pawn = pawn
	blow._cue = e
	blow._prepare()
	var seconds: float = studio_profile.finale_dauer
	var clock := stage.create_tween()
	clock.tween_method(blow._frame, 0.0, LENGTH, seconds)
	await stage._play(clock)
	stage.board.lens.clear()
	if blow._hero != null:
		blow._hero.move_to(blow._hero._move_target, false)


func _prepare() -> void:
	var board := _stage.board
	_pawn.settle()
	_from = _pawn.global_position
	_turn = _pawn.global_basis
	board.lens.point = _from + Vector3.UP * 0.7
	board.lens.closer = studio_profile.finale_kamera
	var strike := Vector3.ZERO
	var hero: Puck = board.hero_pucks[_cue.attacker] if _cue.has("attacker") else null
	if hero != null and hero.visible:
		hero.settle()
		_hero = hero
		_home = hero.global_position
		strike = Vector3(_from.x - _home.x, 0.0, _from.z - _home.z)
		_reach = _home + strike.normalized() * maxf(0.0, strike.length() - 1.08 * hero.scale.x)
		strike = strike.normalized()
	_far = _landing(board, strike)


## Away from the table, bent by the direction of the hit, until out of the picture.
func _landing(board: BoardView, strike: Vector3) -> Vector3:
	var out := Vector3(_from.x, 0.0, _from.z).normalized()
	var way := Vector3(out.x + 0.5 * strike.x, 0.0, out.z * (0.4 if out.z > 0.0 else 0.8))
	if absf(way.x) < 0.35:
		way.x = 0.6 if strike.x >= 0.0 else -0.6
	way = way.normalized()
	var screen := Rect2(Vector2.ZERO, board.get_viewport().get_visible_rect().size).grow(110.0)
	var far := 11.0
	while far < 34.0:
		var end := _from + way * far
		if board.camera.is_position_behind(end) or not screen.has_point(board.camera.unproject_position(end)):
			break
		far += 1.5
	return way * far


func _frame(t: float) -> void:
	# In with the leap, creeping on in slow motion, and back home exactly at the end.
	var lens := _stage.board.lens
	lens.push = (0.88 * smoothstep(0.0, CONTACT + 0.14, t) + 0.12 * smoothstep(CONTACT, SLOW_END, t)) * (1.0 - smoothstep(SLOW_END, LENGTH, t))
	_swing(t)
	if t >= CONTACT and not _hit:
		_hit = true
		_strike()
	if _hit:
		var tempo := _tempo(t)
		_flown += maxf(0.0, t - maxf(_last, CONTACT)) * tempo
		if is_instance_valid(_impact):
			_impact.speed = maxf(tempo, 0.45)
		_fly(minf(1.0, _flown / FLIGHT) if t < LENGTH else 1.0)
	_last = t


## 0 in the hit itself, then slow motion, then back to full speed.
func _tempo(t: float) -> float:
	if t < CONTACT + HOLD:
		return 0.0
	return lerpf(studio_profile.finale_zeitlupe, 1.0, smoothstep(SLOW_END, FAST, t))


## WIP "Drehung beim Schlag": his picture winds up, turns through the hit and comes back.
func _turn_card(t: float) -> void:
	var stand := _hero.swinging()
	if stand == null:
		return
	var side := -1.0 if (_hero.global_basis.inverse() * (_reach - _home)).x < 0.0 else 1.0
	var back := -deg_to_rad(studio_profile.schlag_ausholen) * smoothstep(0.0, DRAW, t)
	var through := pow(clampf((t - DRAW) / (CONTACT - DRAW), 0.0, 1.0), 4.0)
	var home := smoothstep(SLOW_END, SLOW_END + 0.3, t)
	stand.swing(side * lerpf(back, deg_to_rad(studio_profile.schlag_drehung), through) * (1.0 - home))


## The hero draws back, leaps, stays in the hit while time is slow, and lands at home.
func _swing(t: float) -> void:
	if _hero == null:
		return
	_turn_card(t)
	var way := (_reach - _home)
	var ahead := way.normalized()
	if t < DRAW:
		var u := sin(PI * 0.5 * t / DRAW)
		_hero.pose(0.0, _hero.lean_to(ahead) * -0.2 * u, 0.06 * u)
		_place_hero(_home - ahead * 0.3 * u)
	elif t < CONTACT:
		var u := (t - DRAW) / (CONTACT - DRAW)
		_hero.pose(0.75 * sin(PI * minf(1.0, u * 0.9)), _hero.lean_to(ahead) * lerpf(-0.2, 0.34, u))
		_place_hero((_home - ahead * 0.3).lerp(_reach, u * u))
	elif t < SLOW_END:
		_hero.pose(0.22, _hero.lean_to(ahead) * 0.34)
		_place_hero(_reach)
	else:
		var u := smoothstep(SLOW_END, SLOW_END + 0.36, t)
		_hero.pose(0.22 * (1.0 - u) + 0.5 * sin(PI * u), _hero.lean_to(ahead) * 0.34 * (1.0 - u))
		_place_hero(_reach.lerp(_home, u))


func _place_hero(at: Vector3) -> void:
	_hero.global_position.x = at.x
	_hero.global_position.z = at.z


func _strike() -> void:
	if _cue.has("before"):
		_stage.hud.story_bar.show_health(maxi(0, _cue.before - _cue.amount))
	if _stage.skipping:
		return
	_stage._punch()
	var session := ReleaseSessionService.lookup(_stage)
	if session != null:
		session.sound("bam", 3.0, 0.7)
	_stage.board.lens.shake(0.32)
	if HoloMoves.on():
		_impact = HoloMoves.blow(_stage, _from + Vector3.UP * 0.83 * _pawn.scale.y, _from.y + 0.04, 2.0, "−%d" % _cue.amount, _pawn)
		return
	_impact = ComicImpact.play(_stage.hud._root, _stage.board.camera, _from + Vector3.UP * 0.83 * _pawn.scale.y,
		ComicImpact.Kind.STRIKE, 1.75, TableStyle.GOLD)
	_impact.show_damage = true
	_impact.damage_text = "−%d" % _cue.amount


func _fly(u: float) -> void:
	if u >= 1.0:
		_pawn.hide()
		return
	var w := u * FLIGHT
	# Head over heels around the middle of the figure, not around its foot.
	var spin := Basis(Vector3.UP.cross(_far).normalized(), SPIN * w)
	var middle := Vector3.UP * 0.95 * _pawn.scale.y
	var way := _far * u + Vector3.UP * (LIFT * w - 0.5 * FALL * w * w)
	_pawn.fly(_from + way + middle - spin * middle, spin * _turn)
	_stage.board.lens.point = _from + Vector3.UP * 0.7 + way * FOLLOW
	if not _loose and _tempo(_last) > 0.6:
		_loose = true
		var session := ReleaseSessionService.lookup(_stage)
		if session != null and not _stage.skipping:
			session.sound("whoosh", 2.0, 0.6)
