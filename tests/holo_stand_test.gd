extends "res://tests/wip_scene.gd"
## WIP "Figuren auf Holo-Podesten": every hero and villain is cut out or fills the frame, the
## light follows the turn and goes out with a K.O., and the switch changes the stands of a
## running match in place. Also the slant of the headline font, which once bent every letter.

## Tight pictures from dashboards that stay whole (tools/make_figure_masks.py).
const WHOLE := ["stryfe", "sinister_six"]


func run() -> void:
	_check_masks()
	_check_shapes()
	_check_slant()
	await _start()
	_check_light()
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


## Both ways to show a picture, on both feet; and one of another shape.
func _check_shapes() -> void:
	for entry: Array in [["cyclops", false], ["stryfe", true]]:
		var stand := HoloStand.make(entry[0], TableStyle.portrait(entry[0]), Color("#3399ff"), entry[1])
		assert(stand.solid.size() == 2 and stand.solid.all(func(m: MeshInstance3D) -> bool: return m.mesh.get_surface_count() == 1))
		var frame := stand.get_node("Bezel")
		assert(frame.has_node("Portrait") and frame.has_node("Figure%d" % HoloStand.LAYERS) == ResourceLoader.exists(HoloStand.mask_path(entry[0])))
		stand.free()
	var wide := ImageTexture.create_from_image(Image.create(300, 200, false, Image.FORMAT_RGB8))
	var own := HoloStand.make("not_known", wide, Color.WHITE, false)
	var uvs: PackedVector2Array = (own.get_node("Bezel/Portrait") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	for uv in uvs:
		assert(uv.x > 0.2 and uv.x < 0.8 and uv.y >= 0.0 and uv.y <= 1.0)
	own.free()


func _check_slant() -> void:
	for font: FontVariation in [HudSkin.heading, HudSkin.italic]:
		assert(font.variation_transform.y == Vector2.DOWN)
	assert(HudSkin.italic.variation_transform.x.y > 0.0 and HudSkin.heading.variation_transform.x.y == 0.0)


func _power(p: Puck) -> float:
	return p._stand_model._materials[0].get_shader_parameter("power")


func _check_light() -> void:
	var hero := g.active_hero().index
	var on: Puck = board.hero_pucks[hero]
	var off: Puck = board.hero_pucks[1 - hero]
	assert(_power(on) > _power(off) and _power(off) > 0.0)
	assert(on._stand_model._materials[0].get_shader_parameter("lamp") == HoloStand.TURN_LIGHT)
	assert(not on.body.visible)
	off.set_ko(true)
	assert(is_zero_approx(_power(off)))
	off.set_ko(false)
	assert(_power(off) > 0.0)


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
			assert((p._stand_model != null) == holo and p.body.visible != holo and p.position.is_equal_approx(places[i]))
			assert(p.find_children("PortraitStand", "", true, false).size() == 1)
		var lying: Puck = board.hero_pucks[fallen.index]
		assert(lying._down and lying._model_root.position.is_equal_approx(lying.fallen_at()))
	fallen.ko = false
	board.sync(false)
