extends "res://tests/wip_scene.gd"
## WIP "Figuren auf Holo-Podesten": every hero and villain is cut out or fills the frame, the
## light follows the turn and goes out with a K.O., a blow turns the picture, enemies stand in
## mist, and the switch changes the stands of a
## running match in place. Also the slant of the headline font, which once bent every letter.

const TableStrike := preload("res://scripts/view/table_strike.gd")
## Tight pictures from dashboards that stay whole (tools/make_figure_masks.py).
const WHOLE := ["stryfe", "sinister_six"]


func run() -> void:
	_check_masks()
	_check_shapes()
	_check_slant()
	await _start()
	_check_light()
	await _check_swing()
	_check_mist()
	await _check_switch()
	await _stop()
	print("HOLO_STAND_OK")
	quit()


func _check_masks() -> void:
	var db := ContentDB.new()
	db.load_all()
	for id: String in db.heroes.keys() + db.villains.keys():
		if TableStyle.portrait(id) == null or id in WHOLE:
			continue
		assert(ResourceLoader.exists(HoloStand.mask_path(id)), "%s has no mask (tools/make_figure_masks.py)." % id)
		# The edge stays within the frame and the picture and is as deep as the figure.
		var edge := FigureCut.edge(id, Rect2(0, 0, 1, 1), HoloStand.DEPTH)
		assert(edge != null, "%s has no edge (tools/make_figure_masks.py)." % id)
		var box := edge.get_aabb()
		assert(is_equal_approx(box.size.z, HoloStand.DEPTH * 2.0) and box.size.y > 1.2)
		assert(box.position.x > -0.73 and box.end.x < 0.73 and box.position.y >= FigureCut.LOW - 0.001 and box.end.y < FigureCut.TOP + 0.03)


## Both ways to show a picture, on both feet; and one of another shape.
func _check_shapes() -> void:
	for entry: Array in [["cyclops", false], ["stryfe", true]]:
		var stand := HoloStand.make(entry[0], TableStyle.portrait(entry[0]), Color("#3399ff"), entry[1])
		assert(stand.solid.size() == 3 and stand.solid.all(func(m: MeshInstance3D) -> bool: return m.mesh.get_surface_count() == 1))
		var frame := stand.get_node("Turn/Bezel")
		assert(frame.has_node("Portrait") and ["Figure", "FigureBack", "Edge"].all(func(part: String) -> bool: return frame.has_node(part) == ResourceLoader.exists(HoloStand.mask_path(entry[0]))))
		stand.free()
	var wide := ImageTexture.create_from_image(Image.create(300, 200, false, Image.FORMAT_RGB8))
	var own := HoloStand.make("not_known", wide, Color.WHITE, false)
	var uvs: PackedVector2Array = (own.get_node("Turn/Bezel/Portrait") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	for uv in uvs:
		assert(uv.x > 0.2 and uv.x < 0.8 and uv.y >= 0.0 and uv.y <= 1.0)
	own.free()


func _check_slant() -> void:
	for font: FontVariation in [HudSkin.heading, HudSkin.italic]:
		assert(font.variation_transform.y == Vector2.DOWN)
	assert(HudSkin.italic.variation_transform.x.y > 0.0 and HudSkin.heading.variation_transform.x.y == 0.0)


func _power(p: Puck) -> float:
	return p.stand._materials[0].get_shader_parameter("power")


func _check_light() -> void:
	var hero := g.active_hero().index
	var on: Puck = board.hero_pucks[hero]
	var off: Puck = board.hero_pucks[1 - hero]
	assert(_power(on) > _power(off) and _power(off) > 0.0)
	assert(on.stand._materials[0].get_shader_parameter("lamp") == HoloStand.TURN_LIGHT)
	assert(not on.body.visible)
	off.set_ko(true)
	assert(is_zero_approx(_power(off)))
	off.set_ko(false)
	assert(_power(off) > 0.0)


## The picture of the hero winds up, turns through the blow and comes back by itself; the enemy
## turns away. The feet keep their attitude, and without the switch nothing turns.
func _check_swing() -> void:
	var hero: Puck = board.hero_pucks[0]
	var foe := board.villain_puck
	g.villain.location = g.heroes[0].location
	board.sync(false)
	for turning: bool in [true, false]:
		WipSettings.set_enabled(WipSettings.STAND_SWING, turning)
		var home := hero.global_position
		var blow := TableStrike.new()
		var tween := board.create_tween()
		tween.pause()
		blow.approach(tween, hero, board.location_views[g.heroes[0].location], foe.global_position, 1.08)
		blow.recoil(tween, foe, 0.35)
		blow.recover(tween)
		tween.custom_step(0.075)
		var wound := hero.stand.angle()
		tween.custom_step(blow.seconds() - 0.075 + 0.001)
		var through := hero.stand.angle()
		var hit := foe.stand.angle()
		tween.custom_step(1.0)
		if turning:
			assert(wound * through < 0.0 and absf(through) > deg_to_rad(50.0) and hit * through > 0.0)
			hero.stand._process(TableStrike.FREEZE * 0.9)
			assert(is_equal_approx(hero.stand.angle(), through), "It stands still at the contact.")
		else:
			assert(wound == 0.0 and through == 0.0 and hit == 0.0)
		assert(hero.rotation.y == board._figure_yaw and hero.global_position.is_equal_approx(home))
		for i in 40:
			for p: Puck in [hero, foe]:
				if p.stand.is_processing():
					p.stand._process(0.05)
		assert(hero.stand.angle() == 0.0 and foe.stand.angle() == 0.0 and not foe.stand.is_processing())
	WipSettings.set_enabled(WipSettings.STAND_SWING, true)
	await process_frame


## Around enemies only, whatever they stand on.
func _check_mist() -> void:
	for on: bool in [false, true]:
		WipSettings.set_enabled(WipSettings.VILLAIN_MIST, on)
		board.sync(false)
		assert(board.villain_puck.has_node("Mist") == on)
		assert(board.hero_pucks.all(func(p: Puck) -> bool: return not p.has_node("Mist")))


## Place, turn and K.O. stay when the stands are changed.
func _check_switch() -> void:
	var fallen: HeroState = g.heroes[1 - g.active_hero().index]
	fallen.ko = true
	board.sync(false)
	var places: Array = board.figures().map(func(p: Puck) -> Vector3: return p.position)
	for holo: bool in [false, true]:
		WipSettings.set_enabled(WipSettings.HOLO_STAND, holo)
		board.sync(false)
		await process_frame
		var figures := board.figures()
		for i in figures.size():
			var p: Puck = figures[i]
			assert((p.stand != null) == holo and p.body.visible != holo and p.position.is_equal_approx(places[i]))
			assert(p.find_children("PortraitStand", "", true, false).size() == 1)
		var lying: Puck = board.hero_pucks[fallen.index]
		assert(lying._down and lying._model_root.position.is_equal_approx(lying.fallen_at()))
	fallen.ko = false
	board.sync(false)
