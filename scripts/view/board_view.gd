class_name BoardView
extends BoardInput

static var studio_profile := preload("res://design/studio.tres")
## Camera push and shake of a running animation.
var lens := BoardLens.new()
## The push towards what a phone aims at (tv/couch.gd).
var guest_lens := BoardLens.new()
## True while something hides the table (the turn banner, set by main.gd).
var curtain := Callable()
## Asked before a figure walks: waits(pawn, place, size) is true if it is still busy and
## follows by itself afterwards (ActionLanes.later(), set by main.gd).
var waits := Callable()
var _late_ko := false
## The figures on the table are 3D models where there are some (WIP "3D-Figuren").
var _models := false
## The figures without miniatures stand on holo stands (WipSettings.HOLO_STAND).
var _stands := false
var _extras := preload("res://scripts/view/table_extras.gd").new()
## Nur die Kamera umkreist den Tisch. Plättchen, Figuren, Marker und
## Aufdrucke behalten beim Betrachten ihre Position in der Welt.
## Pointer and keyboard input of the board are in board_input.gd.


func setup(p_game: GameController) -> void:
	game = p_game
	_build_environment()
	add_child(_extras)
	var n := game.locations.size()
	for i in n:
		var lv := LocationView.new()
		add_child(lv)
		lv.position = location_position(i)
		lv.build(game.locations[i])
		var plan_number: int = game.locations[i].plan_number
		if plan_number > 0:
			lv.setup_plan(load(game.db.villains[game.villain.id].plan_tokens[plan_number]))
		location_views.append(lv)
	_models = WipSettings.enabled(WipSettings.MODEL_PAWNS)
	_stands = WipSettings.enabled(WipSettings.HOLO_STAND)
	for h in game.heroes:
		var p := _hero_figure(h)
		hero_pucks.append(p)
		_hero_ids.append(h.id)
		var marker := BoardMesh.decal(p,Vector2(0.62,0.62),Vector3(-0.54,0.22,0.38),
			preload("res://assets/textures/tokens/crisis.svg"))
		var count := BoardMesh.label(marker, "", Vector3(0.33,0.02,0.1),0.38,0.38,Color.WHITE)
		count.outline_size = 24
		_crisis.append(marker)
	if game.six:
		for m in game.six.members.values():
			var pawn: Puck = PUCK_SCENE.instantiate()
			add_child(pawn)
			pawn.configure(m.name, m.color, "", "", m.id, true)
			six_pucks[m.id] = pawn
	if game.riders:
		for id in game.riders.ORDER:
			var figure: Puck = PUCK_SCENE.instantiate()
			add_child(figure)
			figure.configure(id.capitalize(),Color("#8764ad"),"","","horsemen/"+id,true)
			rider_pucks[id] = figure
			var hp := BoardMesh.label(figure, "6", Vector3(0.52,0.28,0.32),0.49,0.48,Color.WHITE)
			hp.name = "RiderLife"
			hp.outline_size = 24
			hp.outline_modulate = TableStyle.INK
	for c: VillainCompanion in game.board_companions():
		var pawn: Puck = PUCK_SCENE.instantiate()
		add_child(pawn)
		pawn.configure(c.name, c.color, "", "", c.art, true)
		var life := BoardMesh.label(pawn, str(c.health), Vector3(0.52,0.28,0.32),0.49,0.48,Color.WHITE)
		life.name = "CompanionLife"
		life.outline_size = 24
		life.outline_modulate = TableStyle.INK
		if game.sentinels and c in game.sentinels.units:
			var badge := BoardMesh.label(pawn, c.name.get_slice(" ",1), Vector3(-0.47,0.29,0.38),0.45,0.56,TableStyle.GOLD)
			badge.outline_size = 25
			badge.outline_modulate = TableStyle.INK
			for label: Label3D in [badge, life]:
				label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				label.position.y = 0.38
				label.position.z = 0.59
			pawn.set_meta("hunter", true)
		companion_pucks[c.id] = pawn
	villain_puck = _villain_figure()


func _hero_figure(h: HeroState) -> Puck:
	var figure: Puck = PUCK_SCENE.instantiate()
	add_child(figure)
	figure.configure(h.name, h.color, h.model if _models else "", h.texture, h.id)
	return figure


func _villain_figure() -> Puck:
	var figure: Puck = PUCK_SCENE.instantiate()
	add_child(figure)
	var v := game.villain
	if game.prelude:
		figure.configure(v.name, v.color, "", "", "horsemen/" + game.prelude.stages[game.prelude.current].id, true)
	elif not game.six:
		figure.configure(v.name, v.color, v.model if _models else "", v.texture, v.pawn_art if not v.pawn_art.is_empty() else v.id, true)
	else:
		figure.hide()
	return figure


## Another hero has joined, the next rider has come, or the player wants the other kind of
## figures: these figures are made anew.
func _renew_figures() -> void:
	var other_stands := _stands != WipSettings.enabled(WipSettings.HOLO_STAND)
	if other_stands:
		game.interrupted.emit()
		_stands = not _stands
		for p: Puck in figures():
			p.restyle()
	for p: Puck in figures():
		VillainMist.sync(p)
	var other_kind := _models != WipSettings.enabled(WipSettings.MODEL_PAWNS)
	if other_kind:
		# Nothing may still move a figure that goes.
		game.interrupted.emit()
		_models = not _models
	for h in game.heroes:
		var joined: bool = _hero_ids[h.index] != h.id
		if joined or (other_kind and not h.model.is_empty()):
			var old: Puck = hero_pucks[h.index]
			var replacement := _hero_figure(h)
			if not joined:
				replacement.position = old.position
			_crisis[h.index].reparent(replacement, false)
			# The old figure takes its warning along.
			_danger_marks.erase(h.index)
			hero_pucks[h.index] = replacement
			_hero_ids[h.index] = h.id
			old.hide()
			old.queue_free()
	var next: bool = game.prelude != null and villain_puck.display_name != game.villain.name
	if next:
		game.interrupted.emit()
	if next or (other_kind and not game.prelude and not game.six and not game.villain.model.is_empty()):
		var old := villain_puck
		villain_puck = _villain_figure()
		villain_puck.position = old.position
		old.hide()
		old.queue_free()


## The map shown under the board when it is switched on (data/maps, ContentDB.maps).
const DEFAULT_MAP := {"scene": "res://maps/manhattan/park.tscn", "sky_shader": "res://maps/manhattan/sunset.gdshader",
	"panorama": "res://maps/manhattan/evening.webp", "traffic": true, "camera_distance": 96.0}
var map_def: Dictionary = DEFAULT_MAP


func set_park(enabled: bool) -> void:
	if enabled == is_instance_valid(_park):
		return
	if _pressing or _right_pressed or _grab != null:
		_cancel()
	_clear_hover()
	if enabled:
		# Load the city kit only when this map is visible.
		_park = load(str(map_def.get("scene", DEFAULT_MAP.scene))).instantiate()
		_calm_target = _limit_focus(_calm_target)
		_focus = _limit_focus(_focus)
		add_child(_park)
		set_traffic_enabled(traffic_enabled)
		var sunset := _classic.duplicate() as Environment
		sunset.background_mode = Environment.BG_SKY
		sunset.glow_enabled = false
		sunset.sky = Sky.new()
		var sky_material := ShaderMaterial.new()
		sky_material.shader = load(str(map_def.get("sky_shader", DEFAULT_MAP.sky_shader)))
		sky_material.set_shader_parameter("panorama", load(str(map_def.get("panorama", DEFAULT_MAP.panorama))))
		sunset.sky.sky_material = sky_material
		_world.environment = sunset
	else:
		remove_child(_park)
		_park.queue_free()
		_park = null
		_world.environment = _classic
	_table.visible = not enabled
	for i in location_views.size():
		location_views[i].position = location_position(i)
		var angle := _angle(i - 0.5)
		_arrows[i].position.z = ring_point(angle,enabled).y
	_place_pucks(false)
	_process(0.0)


## Shared X/Z positions for cards, arrows and the park planting plan.
static func ring_point(angle: float, park: bool) -> Vector2:
	var point := Vector2(sin(angle), -cos(angle)) * RING_RADIUS
	if park:
		point.y += 0.84 * maxf(0.0, -cos(angle))
	return point


const SENTINEL_STRETCH := 1.105


func _layout_table() -> void:
	var stretch := SENTINEL_STRETCH if game.sentinels and not game.sentinels.challenge else 1.0
	_table.layout(game.locations.size(), _angle(0), RING_RADIUS, stretch)


## Position eines Ortes: Index steigt im Uhrzeigersinn (von oben gesehen).
func _angle(index: float) -> float:
	var offset := -float(game.sentinels.origin) if game.sentinels and not game.sentinels.challenge else 0.5
	return TAU * (index + offset) / game.locations.size()


func location_position(i: int) -> Vector3:
	var a := _angle(i)
	var p := ring_point(a, _park != null)
	if game.sentinels and not game.sentinels.challenge:
		# The hexagon's tips need clearance at the two side pairs.
		p.x *= SENTINEL_STRETCH
		if cos(a) > 0.99 and _park:
			p.y -= 0.84
	return Vector3(p.x, 0, p.y)


var _key_light: DirectionalLight3D
var _rim_light: DirectionalLight3D


func _apply_studio() -> void:
	camera.fov = studio_profile.sichtfeld
	_classic.ambient_light_energy = studio_profile.umgebungslicht
	_world.environment.ambient_light_energy = studio_profile.umgebungslicht
	_key_light.light_energy = studio_profile.hauptlicht
	_rim_light.light_energy = studio_profile.gegenlicht


func _build_environment() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = studio_profile.sichtfeld
	camera.current = true
	add_child(camera)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#081220")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = studio_profile.umgebungsfarbe
	e.ambient_light_energy = studio_profile.umgebungslicht
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("#a3b8dc")
	sky.sky_horizon_color = Color("#b2c5e1")
	sky.ground_horizon_color = Color("#546784")
	sky.ground_bottom_color = Color("#3d466c")
	e.sky.sky_material = sky
	_world = env
	_classic = e
	env.environment = e
	add_child(env)
	_key_light = _light(Vector3(-48, -32, 0), studio_profile.hauptfarbe, studio_profile.hauptlicht, true)
	_rim_light = _light(Vector3(-24, 144, 0), studio_profile.gegenfarbe, studio_profile.gegenlicht, false)
	studio_profile.changed.connect(_apply_studio)

	_table = HoloTable.new()
	_table.environment = e
	add_child(_table)
	add_child(FocusBlur.new(self))
	for i in game.locations.size():
		var a := _angle(i - 0.5)
		var point := ring_point(a, false)
		var pos := Vector3(point.x,-0.23,point.y)
		var arrow := BoardMesh.decal(self, Vector2(0.66,0.52), pos, preload("res://assets/textures/direction.svg"))
		arrow.rotation.y = -a
		_arrows.append(arrow)
	_build_core()


func _process(delta: float) -> void:
	if camera == null or game == null:
		return
	if _table.visible:
		# A game that opens in Manhattan never needs the relief or its lights.
		if not _table.surface:
			_table.build(RING_RADIUS)
		if _table.labels.size() != location_views.size():
			_layout_table()
		_table.advance(delta, location_views)
	_distance = lerpf(_distance, _target_distance, minf(1.0, delta * 10.0))
	# Fokuspunkt: Brettmitte -> aktiver Held, je weiter man reinzoomt
	var hero_pos := Vector3.ZERO
	var h := game.active_hero()
	if h != null and h.index < hero_pucks.size():
		hero_pos = hero_pucks[h.index].position if _grab == null else location_position(h.location)
	if _inspect != -1:
		if _inspect == DASHBOARD:
			hero_pos = _core.position + Vector3(0,0,0.54)
		else:
			hero_pos = location_position(_inspect)
			hero_pos.z += 0.67 + 0.12 * smoothstep(0.73,1.0,zoom_amount())
		if _target_distance >= DIST_DEFAULT:
			reset_camera()
	var t := zoom_amount()
	# Beim Heranzoomen auch die Köpfe im Bild halten.
	if _inspect != DASHBOARD:
		hero_pos.y += 0.96 * smoothstep(0.73 if _inspect >= 0 else 0.45, 1.0, t)
	var wanted_focus := Vector3.ZERO.lerp(hero_pos, smoothstep(0.0, 0.78, t))
	_read_calm_pan(delta)
	_calm_target = _limit_focus(_calm_target)
	wanted_focus = _calm_target
	if _right_pressed and _right_dragged:
		_focus = wanted_focus
	else:
		_focus = _focus.lerp(wanted_focus, minf(1.0, delta * 8.0))

	if _park != null:
		_pitch = maxf(_pitch, PARK_PITCH_MIN)
	var pitch_rad := deg_to_rad(_pitch)
	var axis := Vector3(sin(_yaw) * cos(pitch_rad), sin(pitch_rad), cos(_yaw) * cos(pitch_rad))
	# An animation may borrow the camera; the player's own view waits unchanged.
	var own_focus := _focus
	var own_distance := _distance
	lens.advance(delta)
	_focus = lens.focus(guest_lens.focus(own_focus))
	_distance = lens.distance(guest_lens.distance(own_distance))
	camera.position = _focus + axis * (float(map_def.get("camera_distance", 96.0)) if _park != null else 32.0)
	camera.look_at(_focus, Vector3.UP)
	_apply_screen_offset()
	_focus = own_focus
	_distance = own_distance
	# The same swing on the screen, however close the player is.
	var jolt := lens.shift() * _distance / DIST_DEFAULT
	camera.h_offset += jolt.x
	camera.v_offset += jolt.y
	if _late_ko and not curtain.call():
		_sync_ko(true)

	var free: bool = _initialized and not pointer_off and not _pressing and not _right_pressed and not game.waiting and game.pending.is_empty() \
		and get_window().has_focus() and get_viewport().gui_get_hovered_control() == null
	if _hand != null:
		_carry(delta)
	if _grab != null and _dragged:
		_hold_pawn()
		_hover_at(_cursor)
	elif free and not moving:
		_hover_at(get_viewport().get_mouse_position())
	elif _hover >= 0 and not _pressing and _grab == null:
		_clear_hover()
		_highlight()
	_light_pawn(free)


## The table takes the colour of whoever's turn it is, from the place of the figure.
func light_turn(animate: bool) -> void:
	var hostile := game.phase in [GameController.Phase.VILLAIN, GameController.Phase.SENTINEL]
	var turner: int = game.villain.location if hostile or game.active_hero() == null else game.active_hero().location
	_table.turn(hostile, animate, location_position(turner) if turner >= 0 else Vector3.ZERO)


## A turn banner has struck: the table shakes, a wave runs over it from the banner's side.
func strike(hostile: bool) -> void:
	lens.shake(studio_profile.banner_wackeln)
	var side := camera.global_basis.x * (7.0 if hostile else -7.0)
	_table.pulse(HoloTable.Pulse.WAVE, Vector3(side.x, 0.0, side.z), Color("#ff8a5e") if hostile else Color("#5fdcff"))


## The holo table starts up before the pieces fall (TableSetup).
func set_boot(value: float) -> void:
	_table.set_boot(value)
	for arrow: Node3D in _arrows:
		arrow.visible = value >= 0.8 or not _table.visible


func sync(animate := true) -> void:
	if game == null:
		return
	if location_views.size() != game.locations.size() or game.locations.any(func(l): return not location_views[l.index].fits(l)):
		game.interrupted.emit()
		_rebuild_ring()
	light_turn(animate)
	if _inspect != -1 and not _manual_camera_recent():
		reset_camera()
	_renew_figures()
	_refresh_wip()
	for i in location_views.size():
		_refresh_tile(i)
	preload("res://scripts/view/challenge_markers.gd").sync(game, location_views, hero_pucks)
	preload("res://scripts/view/villain_markers.gd").sync(game, location_views, hero_pucks)
	_core.refresh(game)
	_extras.sync(game)
	_extras.pieces(game, location_views, _enemies())
	for id in rider_pucks:
		var tile: int = game.riders.pawns.get(id,-1)
		rider_pucks[id].visible = tile >= 0 and (_inspect == -1 or _inspect == tile)
		if tile >= 0:
			rider_pucks[id].get_node("RiderLife").text = str(game.riders.cards[id].remaining_health())
	for c: VillainCompanion in game.board_companions():
		if companion_pucks.has(c.id):
			companion_pucks[c.id].visible = c.health > 0 and (_inspect == -1 or _inspect == c.location)
			companion_pucks[c.id].get_node("CompanionLife").text = str(c.health)
	# The arrival notice pauses playback before the first Master Plan move.
	if game.sentinels and not game.sentinels.challenge and game.villain.in_play and not villain_puck.visible and _inspect < 0:
		_place_pucks(false)
	villain_puck.visible = _villain_visible(_inspect)
	if not game.villain.in_play and game.villain.absent_on_dashboard:
		villain_puck.move_to(_core.position + Vector3(-2.37,0.09,-1.62),false)
	_pressing = false
	_grab = null
	_clear_hover()
	select_move(false)
	_was_waiting = game.waiting
	if not game.waiting or not _initialized:
		_place_pucks(animate and _initialized)
	_let_go()
	for h in game.heroes:
		var p: Puck = hero_pucks[h.index]
		if h.eliminated:
			p.hide()
		var tag := _crisis[h.index]
		var count := int(game.crisis_tokens.get(h,0))
		tag.visible = count > 0
		tag.get_child(0).text = str(count) if count > 1 else ""
	_sync_ko(animate and _initialized)
	for h in game.heroes:
		var p: Puck = hero_pucks[h.index]
		p.set_active(game.phase in [GameController.Phase.HERO_PLAY, GameController.Phase.HERO_ACTIONS] and h == game.active_hero())
	_initialized = true
	if game.waiting:
		_show_queued_attacks()


func _refresh_tile(i: int) -> void:
	location_views[i].refresh(game.locations[i], int(game.crisis_tokens.get(game.locations[i], 0)))


## One location as the rules know it now, after an animation that kept its card.
func refresh_location(i: int) -> void:
	# A ring that is about to be rebuilt has other locations than the rules.
	if location_views.size() == game.locations.size():
		_refresh_tile(i)
		_highlight()
		_preview_key = -Vector4i.ONE


## WIP "K.O. mit Sturz": a hero falls and gets up in sight, not behind the turn banner.
func _sync_ko(animate: bool) -> void:
	animate = animate and WipSettings.enabled(WipSettings.KNOCK_OUT)
	_late_ko = animate and curtain.is_valid() and curtain.call()
	if _late_ko:
		return
	for h in game.heroes:
		(hero_pucks[h.index] as Puck).set_ko(h.knocked_out(), animate)


func _enemies() -> Dictionary:
	var pawns := {game.villain: villain_puck}
	for c: VillainCompanion in game.board_companions():
		pawns[c] = companion_pucks.get(c.id)
	if game.six:
		for m: SixEncounter.Member in game.six.members.values():
			pawns[m] = six_pucks.get(m.id)
	return pawns


func figures() -> Array:
	return hero_pucks + [villain_puck] + six_pucks.values() + companion_pucks.values() + rider_pucks.values()


func hero_falling() -> bool:
	return hero_pucks.any(func(p: Puck) -> bool: return p.is_falling())


## Ends all running figure animations at their places (a skipped playback step).
func settle_figures() -> void:
	for p: Puck in figures():
		p.settle()


## Every figure goes to its place through here, except one the player is holding.
func seat(p: Puck, at: Vector3, size: Vector3, anim: bool) -> void:
	if p.held and p == _grab:
		return
	if anim and waits.is_valid() and waits.call(p, at, size):
		return
	if anim and p.held:
		p.put_down(at, size)
		return
	p.resize(size)
	p.move_to(at, anim)


func _place_pucks(anim: bool, villain_at := -1, only: Puck = null) -> void:
	if game.six and only == null:
		_core.place(self, anim)
	var figures := hero_pucks + [villain_puck]
	var actors := game.heroes + [game.villain]
	for h: HeroState in game.heroes:
		if h.away:
			hero_pucks[h.index].hide()
			hero_pucks[h.index].set_meta("away", true)
	for i in location_views.size():
		var group := []
		for j in actors.size():
			if (actors[j] is HeroState and (actors[j].eliminated or actors[j].away)) or (actors[j] == game.villain and not game.villain.in_play):
				continue
			var loc: int = villain_at if figures[j] == villain_puck and villain_at >= 0 else actors[j].location
			if loc == i:
				group.append(figures[j])
		for id in rider_pucks:
			if game.riders.pawns.get(id, -1) == i:
				group.append(rider_pucks[id])
		for c: VillainCompanion in game.figures_at(i):
			if companion_pucks.has(c.id):
				group.append(companion_pucks[c.id])
		var hunters := group.filter(func(p): return p.has_meta("hunter"))
		for j in group.size():
			var p: Puck = group[j]
			var offset := FigureLayout.offset(j, group.size())
			var size := FigureLayout.scale_for_count(group.size())
			if not hunters.is_empty():
				var slot := FigureLayout.with_hunters(j, group.size(), hunters.size())
				offset = slot.offset
				size = Vector3.ONE * slot.scale
			if only != null and p != only:
				continue
			var back := p.has_meta("away")
			if back:
				p.remove_meta("away")
				p.visible = _inspect in [-1, i]
			seat(p, location_position(i) + offset, size, anim and not back)
			p.face_yaw(_figure_yaw)


func _rebuild_ring() -> void:
	_clear_hover()
	_inspect = -1
	for lv in location_views:
		lv.hide()
		lv.queue_free()
	location_views.clear()
	while _arrows.size() > game.locations.size():
		var arrow: MeshInstance3D = _arrows.pop_back()
		arrow.hide()
		arrow.queue_free()
	for loc in game.locations:
		var lv := LocationView.new()
		add_child(lv)
		lv.position = location_position(loc.index)
		lv.build(loc)
		location_views.append(lv)
		var a: float = TAU * loc.index / game.locations.size()
		var p := ring_point(a, _park != null)
		_arrows[loc.index].position = Vector3(p.x,-0.23,p.y)
		_arrows[loc.index].rotation.y = -a
	_show_location(-1)
	_place_pucks(true)

