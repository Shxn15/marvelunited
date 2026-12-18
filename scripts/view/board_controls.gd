class_name BoardControls
extends Node3D
## Camera, pointer picking, hover previews and highlights of the 3D board, plus
## the board's state. BoardView (board_view.gd) builds the scene, dispatches input
## and syncs it with the game on top of this.

signal threat_clicked(actions: Array)
signal action_preview(symbols: Array)

var _preview_symbols: Array = []
var _preview_key := Vector3i(-1,-1,-1)
## WIP hand preview: actions a hovered hand card would allow; their targets glow.
var preview_actions: Array = []
## WIP target hints (TargetHints.reachable), refreshed on every sync.
var target_hints: Dictionary = {}
## WIP danger markers above hero figures, by hero index.
var _danger_marks := {}
const DANGER_ICONS := {"bam": preload("res://assets/textures/tokens/bam.svg"),
	"hit": preload("res://assets/textures/tokens/life.svg")}

signal move_mode_changed(on: bool)
signal location_clicked(index: int)
signal location_hovered(index: int)
signal threat_hovered(index: int)
signal location_unhovered(index: int)

const CameraMath := preload("res://scripts/view/board_camera_math.gd")
const FigureLayout := preload("res://scripts/view/figure_layout.gd")
const PUCK_SCENE := preload("res://scenes/puck.tscn")
const RING_RADIUS := 9.4
const PITCH_DEFAULT := 40.0
const DASHBOARD := -2
const DIST_MIN := 4.65
const DIST_MAX := 24.0
const DIST_DEFAULT := 21.0
const PITCH_MIN := 15.0
const PARK_PITCH_MIN := 28.0
const PITCH_MAX := 85.0
const DRAG_THRESHOLD := 6.0  # Pixel, ab denen ein Klick als Ziehen zaehlt
const MANUAL_CAMERA_GRACE_MS := 3000
const ROTATE_SPEED := 0.008
const PITCH_SPEED := 0.25
const CALM_FOV := 25.0
const CALM_PAN_SPEED := 42.0
const CALM_PAN_LIMIT := 22.0

## Bildschirmbereich, den die HUD verdeckt (in Pixeln) - das Brett wird im freien
## Bereich zentriert. Wird von main.gd aus der HUD gesetzt.
var screen_margin_left := 0.0
var screen_margin_right := 440.0
var screen_margin_top := 110.0
var screen_margin_bottom := 190.0
var game: GameController
var location_views: Array = []
var hero_pucks: Array = []
var _hero_ids: Array = []
var villain_puck: Puck
var six_pucks := {}
var camera: Camera3D
var calm_camera := false
var rotation_multiplier := 1.0
var pan_multiplier := 1.0
var dynamic_camera := false
var _right_pressed := false
var _right_dragged := false
var _right_origin := Vector2.ZERO
var _right_last := Vector2.ZERO
var _busy_camera_pressed := false
var _busy_camera_dragged := false
var _busy_camera_origin := Vector2.ZERO
var _camera_override_until := 0
var _was_waiting := false
var _manual_pan := false
var traffic_enabled := true
var _initialized := false
var _yaw := 0.0
var _pitch := PITCH_DEFAULT
var _distance := DIST_DEFAULT
var _target_distance := DIST_DEFAULT
var _focus := Vector3.ZERO
var _calm_target := Vector3.ZERO
var _pressing := false
var _dragged := false
var _press_pos := Vector2.ZERO
var moving := false
var move_with_wild := false
var _grab: Puck
var _cursor := Vector2.ZERO
var _hover := -1
var _hover_threat := false
var _core: MissionDashboard
var _crisis: Array[Node3D] = []
var _inspect := -1
var _arrows: Array[MeshInstance3D] = []
var _figure_yaw := 0.0
var _park: Node3D
var _table: MeshInstance3D
var _world: WorldEnvironment
var _classic: Environment


func set_traffic_enabled(enabled: bool) -> void:
	traffic_enabled = enabled
	if is_instance_valid(_park):
		var traffic := _park.get_node_or_null("Traffic")
		if traffic != null:
			traffic.call("set_movement_enabled", enabled)


func _light(angles: Vector3, color: Color, energy: float, shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = shadows
	add_child(light)


func _build_core() -> void:
	if game.six:
		_core = load("res://scripts/view/six_dashboard.gd").new()
	else:
		_core = MissionDashboard.new()
	_core.position.z = 0.53
	add_child(_core)
	_core.build(game)


func set_camera_preferences(rotation: float, pan: float, dynamic: bool) -> void:
	rotation_multiplier = rotation
	pan_multiplier = pan
	dynamic_camera = dynamic


func reset_camera() -> void:
	_camera_override_until = 0
	_manual_pan = false
	_calm_target = Vector3.ZERO
	_target_distance = DIST_DEFAULT
	_yaw = 0.0
	_pitch = PITCH_DEFAULT
	_show_location(-1)
	_figure_yaw = 0.0
	for p in hero_pucks + [villain_puck] + six_pucks.values():
		p.face_yaw(_figure_yaw)


func _show_location(idx: int) -> void:
	_inspect = idx
	_clear_hover()
	_core.visible = idx < 0
	for arrow in _arrows:
		arrow.visible = idx == -1
	for lv in location_views:
		lv.visible = idx == -1 or lv.index == idx
	for hero in game.heroes:
		hero_pucks[hero.index].visible = not hero.eliminated and (idx == -1 or hero.location == idx)
	villain_puck.visible = _villain_visible(idx)
	for id in six_pucks:
		var m: SixEncounter.Member = game.six.members[id]
		six_pucks[id].visible = idx == -1 or (m.location == idx if m.health > 0 else idx == DASHBOARD)


func _villain_visible(idx: int) -> bool:
	if not game.villain.in_play:
		return game.villain.absent_on_dashboard and idx == -1
	return idx == -1 or game.villain.location == idx


## Kameratransformation inklusive h_offset und v_offset. Der Schnitt mit
## der tatsächlichen Ebene des Markers bleibt auch bei flachen Winkeln exakt.
func world_point(pixel: Vector2, height := 0.0) -> Vector3:
	if calm_camera:
		return CameraMath.ray_plane(camera.project_ray_origin(pixel), camera.project_ray_normal(pixel), height)
	return CameraMath.orthographic_plane(pixel, get_viewport().get_visible_rect().size, camera.size, camera.get_camera_transform(), height)


func _location_at(pixel: Vector2) -> int:
	var point := world_point(pixel)
	for lv in location_views:
		if lv.visible and (lv.contains(point) or lv.over_threat(point)):
			return lv.index
	return -1


func _over_puck(pixel: Vector2, pawn: Puck) -> bool:
	if not pawn.visible:
		return false
	var base := camera.unproject_position(pawn.position)
	var head := camera.unproject_position(pawn.position + Vector3.UP * 1.58 * pawn.scale.x)
	var radius: float
	if calm_camera:
		if camera.is_position_behind(pawn.position):
			return false
		var right := camera.get_camera_transform().basis.x * (0.76 * pawn.scale.x)
		radius = base.distance_to(camera.unproject_position(pawn.position + right))
	else:
		radius = 0.76 * pawn.scale.x * get_viewport().get_visible_rect().size.y / camera.size
	return Geometry2D.get_closest_point_to_segment(pixel, base, head).distance_to(pixel) < radius


func _marker_at(pixel: Vector2) -> int:
	var lv: LocationView = location_views[game.active_hero().location]
	if not lv.visible:
		return -1
	return lv.marker_at(world_point(pixel, LocationView.TOKEN_Y))


func _highlight() -> void:
	var targets := game.move_targets() if moving else {}
	if game.pending.get("kind") == "location":
		for opt in game.pending.options:
			targets[opt.value] = 0
	var allowed := []
	if not moving:
		var previewing := not preview_actions.is_empty()
		for action in (preview_actions if previewing else game.get_actions()):
			if previewing and action.kind == "move":
				targets[int(action.to)] = int(action.cost)
			if action.kind in ["threat", "clear_crisis","reveal_threat"]:
				allowed.append(action.kind)
			if action.kind == "rescue":
				allowed.append(Sym.CIVILIAN)
			if action.kind == "attack_thug":
				allowed.append(Sym.THUG)
	for lv in location_views:
		var i: int = lv.index
		lv.set_highlight(targets.has(i), i == _hover and (targets.is_empty() or targets.has(i)), targets.get(i,0))
		lv.show_actions(game.locations[i], allowed if game.active_hero().location == i else [])
	if not moving and preview_actions.is_empty():
		for index: int in target_hints:
			if index != game.active_hero().location and not targets.has(index) and index != _hover:
				location_views[index].set_target_hint(int(target_hints[index].cost))


## WIP board hints, refreshed on every sync: target hints and danger markers.
func _refresh_wip() -> void:
	target_hints = TargetHints.reachable(game) if WipSettings.enabled(WipSettings.TARGET_HINTS) else {}
	var risks := DangerForecast.at_risk(game) if WipSettings.enabled(WipSettings.DANGER) else {}
	var totals := DangerForecast.totals(risks)
	for hero: HeroState in game.heroes:
		var amount := int(totals.get(hero, 0))
		var mark: Node3D = _danger_marks.get(hero.index)
		if amount <= 0:
			if is_instance_valid(mark):
				mark.hide()
			continue
		mark = _danger_mark(hero.index)
		mark.show()
		var bam: bool = risks[hero].any(func(risk: Dictionary) -> bool: return risk.source == "bam")
		var icon := mark.get_child(0) as Sprite3D
		icon.texture = DANGER_ICONS.bam if bam else DANGER_ICONS.hit
		# About one table unit wide, whatever the artwork's pixel size.
		icon.pixel_size = (1.45 if bam else 0.85) / maxf(1.0, icon.texture.get_width())
		(mark.get_child(1) as Label3D).text = "−%d" % amount


## A warning floating above a hero's figure, facing the camera through everything.
func _danger_mark(index: int) -> Node3D:
	var pawn: Puck = hero_pucks[index]
	var mark: Node3D = _danger_marks.get(index)
	if is_instance_valid(mark) and mark.get_parent() == pawn:
		return mark
	if is_instance_valid(mark):
		mark.queue_free()
	mark = Node3D.new()
	mark.name = "DangerMark"
	mark.position = Vector3(0, 2.45, 0)
	pawn.add_child(mark)
	var icon := Sprite3D.new()
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.no_depth_test = true
	icon.render_priority = 10
	icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.add_child(icon)
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 11
	label.font = TableStyle.display_font
	label.font_size = 128
	label.pixel_size = 0.0045
	label.outline_size = 26
	label.outline_modulate = TableStyle.INK
	label.modulate = Color("#ffd23f")
	label.position = Vector3(0.78, -0.36, 0)
	mark.add_child(label)
	var pulse := mark.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(mark, "scale", Vector3.ONE * 1.1, 0.55)
	pulse.tween_property(mark, "scale", Vector3.ONE, 0.55)
	_danger_marks[index] = mark
	return mark


func set_preview_actions(actions: Array) -> void:
	if actions.is_empty() and preview_actions.is_empty():
		return
	preview_actions = actions
	_highlight()


func _show_queued_attacks() -> void:
	if game.active_hero() == null or game.phase != GameController.Phase.HERO_ACTIONS:
		return
	var tile: LocationView = location_views[game.active_hero().location]
	for i in tile._glows.size():
		if i in game.rapid_attack_slots:
			tile._glows[i].visible = true
			tile._glows[i].material_override.set_shader_parameter("tint", Color("#ffd24d"))
		elif game.can_queue_rapid_attack(i):
			tile._glows[i].visible = true
			tile._glows[i].material_override.set_shader_parameter("tint", Color("#ff3027"))


func select_move(on: bool, prefer_wild := false) -> void:
	moving = on and not game.move_targets().is_empty()
	move_with_wild = moving and prefer_wild
	if moving:
		if _inspect != -1:
			_show_location(-1)
		if not calm_camera:
			_target_distance = maxf(_target_distance, DIST_DEFAULT)
		location_unhovered.emit(-1)
	_highlight()
	move_mode_changed.emit(moving)


func _clear_hover() -> void:
	_set_action_preview([])
	_preview_key = Vector3i(-1,-1,-1)
	_hover = -1
	_hover_threat = false
	location_unhovered.emit(-1)


func _threat_at(pos: Vector2) -> int:
	var point := world_point(pos, 0.09)
	if not point.is_finite():
		return -1
	for lv in location_views:
		if lv.visible and game.locations[lv.index].has_active_threat() and lv.over_threat(point):
			return lv.index
	return -1


func _set_action_preview(symbols: Array) -> void:
	if symbols != _preview_symbols:
		_preview_symbols = symbols
		action_preview.emit(symbols)


func _preview_at(pos: Vector2) -> void:
	var symbols: Array = []
	if game.active_hero() == null or game.is_busy() or game.phase != GameController.Phase.HERO_ACTIONS:
		_set_action_preview(symbols)
		return
	var hero := game.active_hero()
	var slot := _marker_at(pos)
	var idx := _location_at(pos)
	var tile: LocationView = location_views[hero.location]
	var point := world_point(pos, 0.09)
	for a in game.get_actions():
		var match_target := false
		match a.kind:
			"move": match_target = idx == int(a.to) and (moving or slot < 0 and not _hover_threat)
			"rescue": match_target = slot >= 0 and game.locations[hero.location].tokens[slot] == Sym.CIVILIAN
			"attack_thug": match_target = slot >= 0 and game._can_remove(game.locations[hero.location], Sym.THUG, Sym.ATTACK, slot)
			"attack_villain", "heroic_hit": match_target = _over_puck(pos, villain_puck)
			"weak_spot", "six_attack": match_target = _over_puck(pos, six_pucks[a.id])
			"threat", "reveal_threat": match_target = idx == hero.location and tile.over_threat(point)
			"clear_crisis": match_target = idx == hero.location and tile.over_crisis(point)
		if match_target:
			var sym := ActionArt.action_symbol(a)
			if not symbols.has(sym):
				symbols.append(sym)
	var preview_key := Vector3i(idx,slot,1 if _over_puck(pos,villain_puck) else 0)
	if preview_key != _preview_key or symbols != _preview_symbols:
		_preview_key = preview_key
		_highlight()
		if Sym.MOVE in symbols and idx >= 0 and not moving:
			location_views[idx].set_highlight(true,true,int(game.move_targets().get(idx,0)))
		if slot >= 0 and slot < tile._glows.size() and (Sym.ATTACK in symbols or Sym.HEROIC in symbols):
			var glow: MeshInstance3D = tile._glows[slot]
			if glow.visible:
				glow.material_override.set_shader_parameter("tint",Color("#ffcf5b"))
		elif Sym.ATTACK in symbols and _over_puck(pos,villain_puck):
			location_views[game.villain.location].set_highlight(true,true)
	_set_action_preview(symbols)


func _hover_at(pos: Vector2) -> void:
	var can_preview := not game.waiting and not moving and not _pressing and not _right_pressed and game.pending.is_empty()
	var threat := _threat_at(pos) if can_preview else -1
	var current := threat if threat >= 0 else _location_at(pos)
	var is_threat := threat >= 0
	if current == _hover and is_threat == _hover_threat:
		_preview_at(pos)
		return
	_clear_hover()
	_hover = current
	_hover_threat = is_threat
	if current >= 0 and can_preview:
		if is_threat:
			threat_hovered.emit(current)
		elif _inspect < 0:
			location_hovered.emit(current)
	_highlight()
	_preview_at(pos)


func _release_right_over_gui() -> void:
	_right_pressed = false


func _note_manual_camera() -> void:
	_camera_override_until = Time.get_ticks_msec() + MANUAL_CAMERA_GRACE_MS


func _manual_camera_recent() -> bool:
	return Time.get_ticks_msec() < _camera_override_until


func _rotate_camera(relative: Vector2) -> void:
	_note_manual_camera()
	_yaw -= relative.x * ROTATE_SPEED * rotation_multiplier
	_pitch = clampf(_pitch + relative.y * PITCH_SPEED * rotation_multiplier, PITCH_MIN, PITCH_MAX)


func _update_busy_rotation(event: InputEventMouseMotion) -> void:
	if not _busy_camera_dragged:
		if event.position.distance_to(_busy_camera_origin) <= DRAG_THRESHOLD:
			return
		_busy_camera_dragged = true
	_rotate_camera(event.relative)


func _hold_pawn() -> void:
	var at := world_point(_cursor,0.84)
	at.y = 0.32
	_grab.move_to(at,false)


func _limit_focus(point: Vector3) -> Vector3:
	return CameraMath.limit_focus(point, _park != null, zoom_amount(), CALM_PAN_LIMIT)


func _set_calm_focus(point: Vector3) -> void:
	if _inspect != -1:
		_show_location(-1)
	_calm_target = _limit_focus(point)
	_clear_hover()


## Movement is relative to camera yaw and scales with zoom for precision.
func _pan_calm(direction: Vector2, delta: float) -> void:
	if direction.is_zero_approx():
		return
	if not calm_camera and not _manual_pan:
		_calm_target = _limit_focus(_focus)
		_manual_pan = true
	_note_manual_camera()
	var speed := CALM_PAN_SPEED * pan_multiplier * clampf(_distance / DIST_DEFAULT, 0.22, 1.2)
	_set_calm_focus(_calm_target + CameraMath.pan_offset(direction, _yaw, speed, delta))


func _read_calm_pan(delta: float) -> void:
	if _grab != null or (_pressing and not _dragged) or not get_window().has_focus():
		return
	if _right_pressed:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit or focused is Slider:
		return
	var direction := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	_pan_calm(direction, delta)


## Zoom-Anteil: 0 = ganz rausgezoomt (ganzes Brett), 1 = ganz nah am Helden.
func zoom_amount() -> float:
	return CameraMath.zoom_amount(_distance, DIST_DEFAULT, DIST_MIN)


## Verschiebt das Bild so, dass das Brett im nicht von der HUD verdeckten Bereich liegt.
func _apply_screen_offset() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.y <= 0:
		return
	var free_center := Vector2(
		(screen_margin_left + vp.x - screen_margin_right) * 0.5,
		(screen_margin_top + vp.y - screen_margin_bottom) * 0.5)
	var shift_px := vp * 0.5 - free_center  # >0: Inhalt muss nach links/oben
	# Den sichtbaren Ring für beliebige Seitenverhältnisse einpassen.
	var free := vp - Vector2(screen_margin_right + screen_margin_left, screen_margin_top + screen_margin_bottom)
	if calm_camera:
		# Ein fester Umkreis statt eines pro Neigung neu berechneten Rechtecks.
		# Reserve fuer die perspektivisch naehere Tischseite in der Gesamtansicht.
		var radius := 0.0
		for lv in location_views:
			for corner in LocationView.corners():
				radius = maxf(radius, (lv.position + corner).length())
		radius += 0.25
		var stable_units := maxf(2.0 * radius / maxf(1.0, free.x), 2.0 * radius * sin(deg_to_rad(PITCH_DEFAULT)) / maxf(1.0, free.y))
		stable_units *= 1.12 * _distance / DIST_DEFAULT
		var frame_height := stable_units * vp.y
		var camera_distance := frame_height / (2.0 * tan(deg_to_rad(CALM_FOV) * 0.5))
		camera.position = _focus + camera.global_transform.basis.z * camera_distance
		camera.h_offset = shift_px.x * stable_units
		camera.v_offset = -shift_px.y * stable_units
		return
	# Auch die unten vorstehenden Bedrohungen einpassen. Die Drehung des
	# Kameraraums verschiebt deren Mittelpunkt relativ zu den Ortskarten.
	var pitch := deg_to_rad(_pitch)
	var bounds := Rect2()
	for lv in location_views:
		for corner in LocationView.corners():
			var p: Vector3 = (lv.position+corner).rotated(Vector3.UP,-_yaw)
			bounds = bounds.expand(Vector2(p.x,p.z*sin(pitch)))
	var extra := maxf(0.0, 2.25*cos(pitch)-3.90*sin(pitch))
	bounds = bounds.grow_individual(0.35,0.32+extra,0.35,0.35)
	var unit_x := bounds.size.x / maxf(1,free.x)
	var unit_y := bounds.size.y / maxf(1,free.y)
	var units_per_px := maxf(unit_x,unit_y) * _distance / DIST_DEFAULT
	var center := bounds.get_center() * (1.0 - smoothstep(0.0,0.65,zoom_amount()))
	camera.size = units_per_px * vp.y
	camera.h_offset = shift_px.x * units_per_px + center.x
	camera.v_offset = -shift_px.y * units_per_px - center.y
