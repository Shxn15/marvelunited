class_name Puck
extends Node3D
## Spielfigur. Ohne Modell: runder Stein (Puck) in der Figurenfarbe.
## Mit Modell (model_path, z.B. eine .glb): Das Modell wird automatisch auf
## MODEL_HEIGHT skaliert, mittig auf einen flachen Sockel in der Figurenfarbe gestellt
## und der Sockel zeigt den aktiven Helden an.

const MODEL_HEIGHT := 1.93      # Zielhoehe eines Modells in Welt-Einheiten
const BASE_HEIGHT_SCALE := 0.35  # Sockel = flachgedrueckter Puck

static var studio_profile := preload("res://design/studio.tres")
## A knocked-out figure lies on its back and is darkened.
const KO_TILT := -80.0 * PI / 180.0
const KO_HEIGHT := 0.25
const KO_DARK := 0.55
## WIP "K.O. mit Sturz": knocked over sideways, resting on the rim of its base and its head,
## the middle of the body over its own place. Seen from the front it clearly lies there.
const FALLEN := Vector3(-99.0 * PI / 180.0, 1.95, 0.0)
const FALLEN_AT := Vector3(0.84, 0.72, -0.33)
## A holo stand is wider and its figure taller: it lies higher.
const HOLO_LIFT := Vector3(0, 0.24, 0)
const SHADOW_AT := Vector3(0, 0.001, 0)
const SHADOW_STRENGTH := 0.86
const SHADOW_SIZE := 1.46
const HOLO_SHADOW := 1.6
## Way from one location to the next. Shorter than HOP_FROM is only making room.
const NEXT_TILE := 9.4
const HOP_FROM := 2.4
## Part of a hop after which the figure touches down; the rest is the bounce.
const TOUCH := 0.78
## The same for a fall: end of the stagger, then the back hits the table.
const TOPPLE := 0.42
const CRASH := 0.8
## The player's hand holds a figure at this height above its foot (PawnHand).
const HELD_AT := 1.5
## The shadow of a held figure also falls on cards and tokens; they are this high.
const TABLE_TOP := 0.19

@onready var body: MeshInstance3D = $Body
@onready var name_label: Label3D = $NameLabel

var display_name := ""
var color := Color("#2f7bff")
var _material := StandardMaterial3D.new()
var _model_root: Node3D = null   # Drehpunkt fuer K.O. / Blickrichtung
var _plate := Transform3D.IDENTITY   # Sockel der stehenden Figur
var _model_meshes: Array = []
var _ko_overlay := StandardMaterial3D.new()
var _tween: Tween
var _move_target := Vector3.ZERO
var _has_move_target := false
var _shadow: MeshInstance3D
## Falling down or getting up. Independent of _tween: a figure can do both at once.
var _pose_tween: Tween
var _down := false
## The figure has touched the table again: after a hop, after a fall or on getting up.
var _landed := false
var _crashed := false
## Results of the hero's actions that still move this figure (ActionLanes).
var claims := 0
## In the player's hand (PawnHand).
var held := false
var _light: PawnLight
## WIP "Figuren auf Holo-Podesten"; null: a miniature or the old stand.
var stand: HoloStand
var _portrait_id := ""
var _active := false
## A villain, a companion of one, a rider: not a hero.
var enemy := false
var _foot: MeshInstance3D
## Height of the surface the shadow of a held figure falls on.
var _shade_at := 0.0
## Its size at rest (resize()); one that is put down grows into it on the way.
var _size := Vector3.ZERO

## Put down on a new place by the player's hand: its foot has just touched the table.
signal touched


func configure(p_name: String, p_color: Color, model_path := "", texture_path := "", actor_id := "", is_enemy := false) -> void:
	display_name = p_name
	color = p_color
	enemy = is_enemy
	name_label.text = p_name
	_material.albedo_color = p_color
	_material.roughness = 0.35
	_material.metallic = 0.1
	if texture_path != "" and ResourceLoader.exists(texture_path):
		_material.albedo_texture = load(texture_path)
		_material.albedo_color = Color.WHITE
	body.material_override = _material
	_ko_overlay.albedo_color = Color(0, 0, 0, 0.55)
	_ko_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ko_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ko_overlay.cull_mode = BaseMaterial3D.CULL_DISABLED
	if model_path != "" and ResourceLoader.exists(model_path):
		var scene = load(model_path)
		if scene is PackedScene:
			_attach_model(scene.instantiate(), model_path.get_file() in ["iron_man.glb","black_widow.glb","ultron.glb"] or model_path in ["res://assets/heroes/iron_man/model.glb", "res://assets/heroes/black_widow/model.glb"])
	if _model_root == null:
		var id := actor_id if not actor_id.is_empty() else p_name.to_lower().replace(" ", "_").replace("-", "_").replace(".", "")
		_portrait_id = id
		_attach_stand()
	VillainMist.sync(self)


## The figure without a miniature: its portrait on one of the two kinds of stands.
func _attach_stand() -> void:
	var portrait := TableStyle.portrait(_portrait_id)
	if portrait == null:
		return
	if not WipSettings.enabled(WipSettings.HOLO_STAND):
		_attach_model(preload("res://scripts/view/portrait_stand.gd").make(portrait, color, enemy), false)
		return
	stand = HoloStand.make(_portrait_id, portrait, color, enemy)
	stand.set_active(_active)
	_new_root(stand)
	_model_meshes.assign(stand.solid)
	_set_base(HOLO_SHADOW)
	body.hide()


## The player wants the other kind of stand: only the stand is made anew, where it is.
func restyle() -> void:
	if _portrait_id.is_empty() or _model_root == null or (stand != null) == WipSettings.enabled(WipSettings.HOLO_STAND):
		return
	settle()
	for part: Node3D in [_model_root, _shadow, _foot]:
		if part != null:
			remove_child(part)
			part.queue_free()
	stand = null
	_foot = null
	_model_meshes.clear()
	body.show()
	_attach_stand()
	_lie(_down)
	set_active(_active)


func has_model() -> bool:
	return _model_root != null


func _attach_model(model: Node3D, centered_base: bool) -> void:
	_new_root(model)
	_collect_meshes(model)
	# Groesse normalisieren: Hoehe -> MODEL_HEIGHT, unten auf den Sockel, mittig
	var aabb := _combined_aabb(model)
	if aabb.size.y > 0.0:
		var s := MODEL_HEIGHT / aabb.size.y
		model.scale = Vector3.ONE * s
		# Die Figuren stehen auf einem kreisrunden, im GLB zentrierten Fuß.
		# Seitlich ausgestreckte Arme dürfen den Fuß nicht verschieben.
		var base_top := body.mesh.get_aabb().size.y * BASE_HEIGHT_SCALE
		var center := Vector3.ZERO if centered_base else aabb.get_center()
		model.position = Vector3(-center.x * s, -aabb.position.y * s + base_top, -center.z * s)
	_set_base(SHADOW_SIZE)
	_foot = BoardMesh.disc(self, 0.72, 0.026, 0.014, Color("#091322"))


func _new_root(model: Node3D) -> void:
	_model_root = Node3D.new()
	_model_root.name = "ModelRoot"
	add_child(_model_root)
	_model_root.add_child(model)


func _set_base(shadow: float) -> void:
	# Puck wird zum flachen Sockel in Figurenfarbe
	body.scale = Vector3(1.86, BASE_HEIGHT_SCALE, 1.86)
	body.position.y = body.mesh.get_aabb().size.y * BASE_HEIGHT_SCALE * 0.5
	_plate = body.transform
	_shadow = BoardMesh.contact(self, Vector2.ONE * shadow, SHADOW_AT, shadow * 0.5, 0.25, SHADOW_STRENGTH)
	name_label.visible = false
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


## Manche Godot-Importer behalten COLOR_0 im Mesh, aktivieren es aber
## nicht am Material. Die Miniaturen verwenden es für Hauttöne und Schatten.
static func apply_paint(mi: MeshInstance3D) -> void:
	if not mi.mesh is ArrayMesh:
		return
	for i in mi.mesh.get_surface_count():
		var material := mi.get_active_material(i) as StandardMaterial3D
		if material and mi.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
			var paint := material.duplicate() as StandardMaterial3D
			paint.vertex_color_use_as_albedo = true
			mi.set_surface_override_material(i, paint)


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_model_meshes.append(node)
		apply_paint(node)
	for c in node.get_children():
		_collect_meshes(c)


## Gemeinsame Bounding-Box aller Meshes im lokalen Raum von root.
func _combined_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for m in _model_meshes:
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := _relative_transform(root, mi)
		var box: AABB = xf * mi.mesh.get_aabb()
		if first:
			result = box
			first = false
		else:
			result = result.merge(box)
	return result


func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return root.transform * xf


## K.O.: the figure lies down and darkens. With `animate` it staggers and falls
## (WipSettings.KNOCK_OUT) or gets up again; otherwise it lies there at once.
func set_ko(ko: bool, animate := false) -> void:
	_material.albedo_color = color.darkened(0.6) if ko else color
	name_label.text = display_name + (" (K.O.)" if ko else "")
	var turning := _pose_tween != null and _pose_tween.is_valid()
	if ko == _down and turning:
		return
	if turning:
		_pose_tween.kill()
	_pose_tween = null
	if ko == _down or not animate or _model_root == null:
		_lie(ko)
		return
	_down = ko
	_crashed = false
	_pose_tween = create_tween()
	_pose_tween.tween_method(_fall_frame if ko else _rise_frame, 0.0, 1.0,
		studio_profile.ko_dauer if ko else studio_profile.aufstehen_dauer)
	_pose_tween.tween_callback(_lie.bind(ko))


func _lie(ko: bool) -> void:
	_down = ko
	if _model_root == null:
		body.rotation = Vector3(0, 0, deg_to_rad(80)) if ko else Vector3.ZERO
		return
	if ko and WipSettings.enabled(WipSettings.KNOCK_OUT):
		_topple(FALLEN, fallen_at())
	else:
		_topple(Vector3.ZERO, Vector3.ZERO)
		if ko:
			_model_root.rotation.x = KO_TILT
			_model_root.position.y = KO_HEIGHT
	_darken(KO_DARK if ko else 0.0)


## Where the foot of a knocked-out figure is, from its place.
func fallen_at() -> Vector3:
	return FALLEN_AT + (HOLO_LIFT if stand != null else Vector3.ZERO)


## Tips the figure over together with its base.
func _topple(turn: Vector3, at: Vector3) -> void:
	_model_root.rotation = turn
	_model_root.position = at
	body.transform = Transform3D(Basis.from_euler(turn), at) * _plate


func _darken(amount: float) -> void:
	_ko_overlay.albedo_color.a = amount
	refresh_ink()


## What lies over the paint: the dark of a knocked-out figure or the light below the pointer.
func refresh_ink() -> void:
	var over: Material = _ko_overlay if _ko_overlay.albedo_color.a > 0.0 else null
	if over == null and _light != null:
		over = _light.ink()
	for m in _model_meshes:
		(m as MeshInstance3D).material_overlay = over
	if stand != null:
		stand.ink(_ko_overlay.albedo_color.a, _light.tint() if _light != null else Color.WHITE, _light.amount() if _light != null else 0.0)


## WIP "Figuren anfassen": the figure that can be taken lights up.
func set_lit(on: bool) -> void:
	if _light == null:
		if not on:
			return
		_light = PawnLight.new()
		add_child(_light)
	_light.turn(on, held)


## The figure is hit: light of this colour runs over it for a moment.
func flash(tint: Color) -> void:
	if _light == null:
		_light = PawnLight.new()
		add_child(_light)
	_light.flash(tint)


func is_lit() -> bool:
	return _light != null and _light.on


## Sways twice, wider each time, turns away and tips over faster and faster, hits the
## table and rocks once.
func _fall_frame(t: float) -> void:
	var sway := minf(1.0, t / TOPPLE)
	var drop := pow(clampf((t - TOPPLE) / (CRASH - TOPPLE), 0.0, 1.0), 2.0)
	var twist := smoothstep(TOPPLE * 0.75, CRASH, t)
	var rock := sin(PI * clampf((t - CRASH) / (1.0 - CRASH), 0.0, 1.0))
	var reel := sin(TAU * sway * 1.25) * (0.10 + 0.16 * sway) * (1.0 - twist)
	_topple(Vector3(lerpf(0.0, FALLEN.x, drop) + 0.2 * rock, FALLEN.y * twist, reel),
		Vector3(-0.5 * reel, 0.0, 0.0).lerp(fallen_at(), drop) + Vector3.UP * (0.12 * rock + 0.25 * sin(PI * drop)))
	_darken(maxf(0.001, KO_DARK * smoothstep(TOPPLE * 0.6, CRASH, t)))
	if t >= CRASH and not _crashed:
		_crashed = true
		_noise("hit", -9.0, 0.62)


## Jumps up, turns to the front in the air and lands with a small bounce.
func _rise_frame(t: float) -> void:
	var u := minf(1.0, t / TOUCH)
	var up := 1.0 - pow(1.0 - u, 2.2)
	var bounce := sin(PI * clampf((t - TOUCH) / (1.0 - TOUCH), 0.0, 1.0))
	_topple(Vector3(FALLEN.x * (1.0 - up) + 0.1 * sin(PI * smoothstep(0.6, 1.0, t)), FALLEN.y * (1.0 - up), 0.0),
		fallen_at() * (1.0 - up) + Vector3.UP * (0.62 * sin(PI * u) + 0.05 * bounce))
	_darken(maxf(0.001, KO_DARK * (1.0 - smoothstep(0.1, 0.8, t))))
	if t >= TOUCH and not _crashed:
		_crashed = true
		_noise("click", -13.0, 0.66)


## WIP "Drehung beim Schlag": the stand whose picture turns with a blow (TableStrike), or null.
func swinging() -> HoloStand:
	return stand if not _down and WipSettings.enabled(WipSettings.STAND_SWING) else null


## True until a knocked-out figure has hit the table.
func is_falling() -> bool:
	return _down and not _crashed and _pose_tween != null and _pose_tween.is_valid()


## Ends every running animation of the figure: it stands or lies where it belongs.
func settle() -> void:
	if is_moving() or held:
		move_to(_move_target, false)
	if stand != null:
		stand.swing(0.0)
	if _pose_tween != null and _pose_tween.is_valid():
		_pose_tween.kill()
		_lie(_down)


## For animations: `height` above its place, leaning by `lean` (radians around X and Z)
## and flattened by `squash`. The contact shadow stays on the table and shrinks while the
## figure is up. pose() without arguments stands it back on its foot.
func pose(height := 0.0, lean := Vector2.ZERO, squash := 0.0) -> void:
	position.y = _move_target.y + height
	rotation.x = lean.x
	rotation.z = lean.y
	if _model_root == null:
		return
	_model_root.scale = Vector3(1.0 + squash * 0.7, 1.0 - squash, 1.0 + squash * 0.7)
	if absf(height) < 0.001 and lean.is_zero_approx():
		_shadow.transform = Transform3D(Basis.IDENTITY, SHADOW_AT)
		_shadow.material_override.set_shader_parameter("strength", SHADOW_STRENGTH)
		return
	_drop_shadow(height)


## Free flight of a figure that was thrown: `at` is its foot, `turn` its attitude (global).
func fly(at: Vector3, turn: Basis) -> void:
	global_position = at
	global_basis = turn
	if _model_root != null:
		_drop_shadow(position.y - _move_target.y)


func _drop_shadow(height: float) -> void:
	var up := clampf(height / 1.3, 0.0, 1.0)
	_shadow.global_transform = Transform3D(Basis.from_scale(global_basis.get_scale() * (1.0 - 0.45 * up)),
		global_position - Vector3.UP * (height - SHADOW_AT.y - _shade_at * smoothstep(0.0, 0.45, height)))
	_shadow.material_override.set_shader_parameter("strength", SHADOW_STRENGTH * (1.0 - 0.25 * up))


## Lean that tips the head towards `direction` on the table.
func lean_to(direction: Vector3) -> Vector2:
	var local := direction.rotated(Vector3.UP, -rotation.y)
	return Vector2(local.z, -local.x)


## A little different every time.
func _noise(key: String, offset_db: float, pitch: float) -> void:
	var session := ReleaseSessionService.lookup(self)
	if session != null:
		session.sound(key, offset_db + randf_range(-1.5, 0.5), pitch * randf_range(0.93, 1.07))


func set_active(active: bool) -> void:
	_active = active
	if stand != null:
		stand.set_active(active)
	if has_model():
		_material.albedo_color = Color("#ffda4c") if active else color
	name_label.outline_modulate = Color("#ffd54f") if active else Color.BLACK
	name_label.font_size = 50 if active else 40


## Laesst das Modell zur Kamera schauen (Blickrichtung um die Hochachse).
func face_yaw(yaw: float) -> void:
	rotation.y = yaw


func is_moving() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


## Where the figure stands, or where its way ends.
func place() -> Vector3:
	return _move_target if _has_move_target else position


## Something waits for this figure: it walks faster, but all the way.
func hurry(tempo: float) -> void:
	if is_moving():
		_tween.set_speed_scale(tempo)


func move_to(pos: Vector3, animate := true) -> void:
	# Several changed signals can refer to the same destination. Never
	# restart an in-flight animation just because the HUD was refreshed.
	if animate and _has_move_target and _move_target.is_equal_approx(pos) and is_moving():
		return
	_halt()
	_move_target = pos
	_has_move_target = true
	if not animate or position.distance_to(pos) < 0.01:
		_stand()
		return
	var planar_distance := Vector2(pos.x - position.x, pos.z - position.z).length()
	# Set down by hand: also a figure that is already up, dragged or caught in a hop.
	if WipSettings.enabled(WipSettings.PAWN_HOP) and visible and (planar_distance > HOP_FROM or position.y - pos.y > 0.05):
		var reach := minf(1.4, planar_distance / NEXT_TILE)
		_landed = false
		_tween = create_tween()
		_tween.tween_method(_hop_frame.bind(position, pos, reach), 0.0, 1.0,
			studio_profile.laufen_dauer * (0.55 + 0.45 * reach))
		_tween.tween_callback(_stand)
		return
	# A short, continuous swish across the board, no wind-up or jump.
	var duration := clampf(0.12 + planar_distance * 0.018, 0.16, 0.34)
	pose(position.y - pos.y)
	_tween = create_tween()
	_tween.tween_property(self, "position", pos, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_stand)


func _halt() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	held = false
	_shade_at = 0.0


func _stand() -> void:
	position = _move_target
	if _size != Vector3.ZERO:
		scale = _size
	_shade_at = 0.0
	pose()


## The size the row of figures gives it, at once.
func resize(size: Vector3) -> void:
	scale = size
	_size = size


func size_at_rest() -> Vector3:
	return _size if _size != Vector3.ZERO else scale


## The player's hand takes the figure from where it is now, even out of a hop. Its place in
## the row stays the same until it is put down.
func pick_up() -> void:
	if not _has_move_target:
		_move_target = position
		_has_move_target = true
	_halt()
	held = true
	_shade_at = TABLE_TOP
	_noise("pawn_lift", studio_profile.anheben_lautstaerke, 1.0)


## Held by the head above `spot`; the foot swings below it. `swing` is the direction in
## which the head is ahead and as long as the angle.
func hang(spot: Vector3, height: float, swing: Vector3) -> void:
	var lean := lean_to(swing)
	var arm := HELD_AT * scale.y
	var head := Basis.from_euler(Vector3(lean.x, rotation.y, lean.y)) * (Vector3.UP * arm)
	position.x = spot.x - head.x
	position.z = spot.z - head.z
	pose(height + arm - head.y, lean)


## Out of the player's hand onto the place `at`, with a short bounce; or gently back to the
## place it was taken from.
func put_down(at: Vector3, size: Vector3) -> void:
	var back := at.is_equal_approx(_move_target)
	var way := Vector2(at.x - position.x, at.z - position.z).length()
	_halt()
	_move_target = at
	_has_move_target = true
	_size = size
	_shade_at = TABLE_TOP
	_landed = false
	var fall: float = studio_profile.absetzen_dauer * (1.0 + 0.12 * minf(way, 4.0))
	if back:
		fall = studio_profile.zurueck_dauer * lerpf(0.5, 1.0, minf(1.0, way / NEXT_TILE))
	var rest: float = studio_profile.nachfedern_dauer
	_tween = create_tween()
	_tween.tween_method(_put_frame.bind(transform, fall, back), 0.0, fall + rest, fall + rest)
	_tween.tween_callback(_stand)


## Falls faster and faster and touches down at `fall` seconds, then two small hops and a
## rocking that dies away. The way back glides and comes down softly.
func _put_frame(time: float, from: Transform3D, fall: float, back: bool) -> void:
	var u := minf(1.0, time / fall)
	var along := smoothstep(0.0, 1.0, u) if back else 1.0 - (1.0 - u) * (1.0 - u)
	position.x = lerpf(from.origin.x, _move_target.x, along)
	position.z = lerpf(from.origin.z, _move_target.z, along)
	scale = from.basis.get_scale().lerp(_size, u)
	var height := maxf(0.0, from.origin.y - _move_target.y) * (1.0 - smoothstep(0.35, 1.0, u) if back else 1.0 - pow(u, 2.2))
	var turn := from.basis.get_euler()
	var lean := Vector2(turn.x, turn.z) * (1.0 - smoothstep(0.0, 0.9, u))
	var rest := clampf((time - fall) / maxf(0.001, studio_profile.nachfedern_dauer), 0.0, 1.0)
	if rest > 0.0:
		var hop: float = studio_profile.nachfedern_hoehe * (0.45 if back else 1.0)
		var beat := rest / 0.62
		height = hop * 4.0 * beat * (1.0 - beat) if beat < 1.0 else 0.24 * hop * sin(PI * (rest - 0.62) / 0.38)
		var way := Vector3(_move_target.x - from.origin.x, 0.0, _move_target.z - from.origin.z).limit_length(1.0)
		lean = lean_to(way) * (0.6 * hop * sin(TAU * 1.5 * rest) * (1.0 - rest))
	pose(height, lean)
	if u >= 1.0 and not _landed:
		_landed = true
		_noise("pawn_set", studio_profile.absetzen_lautstaerke - (6.0 if back else 0.0), 1.0)
		if not back:
			touched.emit()


## Up, across in a small arc and down, with a tiny bounce. Held by the head, the foot trails.
func _hop_frame(t: float, from: Vector3, to: Vector3, reach: float) -> void:
	var u := minf(1.0, t / TOUCH)
	var bounce := maxf(0.0, (t - TOUCH) / (1.0 - TOUCH))
	var along := 1.0 - pow(1.0 - pow(u, 1.3), 2.0)
	position.x = lerpf(from.x, to.x, along)
	position.z = lerpf(from.z, to.z, along)
	var height: float = studio_profile.laufen_hoehe * minf(1.2, reach) * 4.0 * u * (1.0 - u)
	height += (from.y - to.y) * (1.0 - u * u) + 0.09 * sin(PI * bounce)
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()
	pose(height, lean_to(way) * (0.17 * minf(1.0, reach) * sin(PI * u) - 0.03 * sin(PI * bounce)))
	if t >= TOUCH and not _landed:
		_landed = true
		_noise("click", -12.0, 0.66)


## A blow drives the figure `distance` back along `direction`; it wobbles and returns.
func knock(direction: Vector3, distance: float, seconds: float) -> void:
	if is_moving():
		move_to(_move_target, false)
	var away := Vector3(direction.x, 0.0, direction.z).normalized()
	_tween = create_tween()
	_tween.tween_method(_knock_frame.bind(away, distance), 0.0, 1.0, seconds)
	_tween.tween_callback(_stand)


func _knock_frame(t: float, away: Vector3, distance: float) -> void:
	var out := 1.0 - pow(1.0 - minf(1.0, t / 0.2), 3.0)
	var shift := away * (distance * out * (1.0 - smoothstep(0.42, 1.0, t)))
	position.x = _move_target.x + shift.x
	position.z = _move_target.z + shift.z
	var wobble := 0.42 * minf(1.0, distance) * sin(t * 21.0) * exp(-4.2 * t)
	pose(0.2 * minf(1.0, distance) * sin(PI * minf(1.0, t / 0.24)), lean_to(away) * wobble)
