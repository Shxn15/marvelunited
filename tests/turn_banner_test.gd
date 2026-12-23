extends SceneTree
## The turn queue owns the side, the two shader clocks and the visible portrait.
## The integration with cards, TV and skipping is covered by wip_flow_test.

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# The test fast-forwards several turns in a single audio block.
	root.get_node("ReleaseSession").sound_volume = 0.0
	WipSettings.use_defaults()
	WipSettings.set_enabled(WipSettings.TURN_BEAT, false)
	var game := GameController.new()
	game.villain = VillainState.new()
	game.villain.id = "ultron"
	var banner := TurnBanner.new()
	banner.game = game
	root.add_child(banner)
	banner.set_process(false)
	var art := banner._art
	banner.parked = true
	banner.announce(game.villain.id, "Ultron")
	banner.announce("captain_america", "Captain America")
	assert(not banner.visible and art._face.texture == null)
	# The table can already have moved on by the time the queue is released.
	game.villain.id = "red_skull"
	banner.parked = false
	banner._process(0.5)
	assert(art._impulse.transform.x == Vector2.LEFT and art._impulse.position.x == art._edge)
	assert(art.villain and art._role == "SCHURKENZUG" and art._title == "ULTRON")
	assert(art._paint.get_shader_parameter("villain") and art._ring.get_shader_parameter("villain"))
	assert(art._face.texture.resource_path.ends_with("turns/ultron.webp"))
	assert(art.position.x == 0 and art._hub.x > art._edge*0.5 and art._face.scale == Vector2.ONE)
	if DisplayServer.get_name() != "headless":
		await _check_lettering()
	banner._process(TurnBanner.DURATION - 0.55)
	assert(not banner.leaving() and art._out > 0.0)
	banner._process(0.06)
	assert(not art.villain and art._role == "HELDENZUG" and art._title == "CAPTAIN AMERICA")
	assert(art._paint.get_shader_parameter("age") == 0.0 and art._out == 0.0)
	assert(art._title_width <= art.TITLE_WIDTH and art._title_scale.x < 1.0)
	banner._process(0.5)
	assert(art._edge == 0 and art._hub.x == art.HUB)
	var hub := art._hub
	var pose := art._face.get_transform()
	banner._process(0.5)
	assert(art._hub == hub and art._face.get_transform() == pose)
	assert(is_equal_approx(art._paint.get_shader_parameter("age"), 0.36 + 9*0.0965))
	banner._process(TurnBanner.DURATION - TurnBanner.EXIT - 1.0)
	assert(banner.leaving())
	banner._process(TurnBanner.EXIT + 0.01)
	assert(not banner.busy() and art._face.texture == null)
	banner.announce("shield", "S.H.I.E.L.D.")
	assert(art._face.texture != null and not art.villain)
	banner.held = true
	banner._process(20.0)
	assert(banner.visible and not banner.leaving() and art._out == 0.0)
	assert(art._impulse.beat == 60 and art._paint.get_shader_parameter("charge") == 0.0)
	assert(art._ring.get_shader_parameter("opacity") == 1.0 and art._face.scale == Vector2.ONE)
	banner.release()
	assert(not banner.busy())
	_check_impulses(banner)
	_check_beat(banner)
	banner.free()
	print("TURN_BANNER_OK")
	quit()


func _check_impulses(banner: TurnBanner) -> void:
	var art := banner._art
	assert(art._paint.get_shader_parameter("album") is Texture2D)
	var blows := []
	var count := func(hostile: bool) -> void: blows.append(hostile)
	banner.struck.connect(count)
	for fps: int in [30, 60, 120]:
		blows.clear()
		banner.announce("captain_america", "Captain America")
		assert(art._impulse.transform.x == Vector2.RIGHT and art._impulse.beat == 0)
		for frame in range(1, fps+1):
			banner._process(1.0/fps)
			var tick := floori(frame*60.0/fps)
			assert(art._impulse.beat == tick)
			if tick in [5, 6]:
				assert(art._age == art.IMPACT and art._face.scale.x > 1.0)
			assert(blows.size() == (1 if tick >= art.Strike.HIT else 0), "one blow, at the impact")
			if tick >= art.Strike.REST and tick < 60:
				assert(art._face.scale == Vector2.ONE and art._face.rotation == 0.0, "nothing rattles while reading")
				assert(art._sheet.position.y == -222.0)
			if tick in [6, 28, 46]:
				assert(art._paint.get_shader_parameter("charge") > 0.0)
			if tick in [20, 40, 56]:
				assert(art._paint.get_shader_parameter("charge") == 0.0)
		assert(not banner.leaving() and blows == [false])
		banner.finish()
	banner.struck.disconnect(count)
	_check_strike(art.Strike)


## WIP "Zugbanner im Comic-Takt": from the blow to the flight out, everything painted changes
## on the same exposures and stands perfectly still between them.
func _check_beat(banner: TurnBanner) -> void:
	var art := banner._art
	WipSettings.set_enabled(WipSettings.TURN_BEAT, true)
	for hostile: bool in [false, true]:
		banner.announce(banner.game.villain.id if hostile else "captain_america", "Name")
		var last := []
		var changes := 0
		for tick in range(1, 61):
			banner._process(1.0 / 60.0)
			assert(art._impulse.beat == tick)
			var paint := art._paint
			var now := [paint.get_shader_parameter("age"), paint.get_shader_parameter("charge"), paint.get_shader_parameter("tile"),
				art._ring.get_shader_parameter("age"), art._ring.get_shader_parameter("impact"), art._shine.get_shader_parameter("sweep"),
				art._face.get_transform(), art._sheet.position, art._impulse.fleck_time, art._impulse.shown]
			if tick > 5:
				assert((now != last) == ((tick - 5) % 4 == 0), "one common beat, exposure %d" % tick)
				changes += int(now != last)
			last = now
		assert(changes == 13)
		# The movement of portrait and lettering stays tiny while the name is read.
		assert(absf(art._face.position.y + art._face.pivot_offset.y) < 2.0 and art._face.scale == Vector2.ONE)
		banner._process(1.0 / 60.0)
		var out: float = art._age
		banner._process(1.0 / 60.0)
		assert(art._age > out, "the flight out runs smoothly")
		banner.finish()
	WipSettings.set_enabled(WipSettings.TURN_BEAT, false)


## Dark before the blow, one flash in it, then a rattle that dies away and can be left out.
func _check_strike(strike: GDScript) -> void:
	var night: Color = strike.backdrop(strike.HIT - 1, true, 0.0)
	var flash: Color = strike.backdrop(strike.HIT, true, 0.0)
	assert(night.get_luminance() < 0.1 and night.a > 0.6 and flash.get_luminance() > 0.8)
	assert(strike.backdrop(0, false, 0.0).a == 0.0 and strike.backdrop(40, false, 1.0).a == 0.0)
	var bright := 0
	for beat in range(1, 68):
		var before: Color = strike.backdrop(beat - 1, false, 0.0)
		if strike.backdrop(beat, false, 0.0).get_luminance() > 0.5 and before.get_luminance() <= 0.5:
			bright += 1
	assert(bright == 1, "never more than one flash in a banner")
	assert(strike.rattle(strike.HIT - 1, 0.0) == Vector3.ZERO and strike.rattle(strike.REST, 0.0) == Vector3.ZERO)
	assert(strike.rattle(strike.HIT, 0.0).length() > 4.0 * strike.rattle(strike.REST - 1, 0.0).length())
	var profile: Resource = strike.studio_profile
	var before := [profile.banner_blitz, profile.banner_scheppern]
	profile.banner_blitz = 0.0
	profile.banner_scheppern = 0.0
	assert(strike.backdrop(strike.HIT, true, 0.0).get_luminance() < 0.1)
	assert(strike.rattle(strike.HIT, 0.0) == Vector3.ZERO)
	profile.banner_blitz = before[0]
	profile.banner_scheppern = before[1]


## Optional rendered check: godot --script res://tests/turn_banner_test.gd
## At 1.2x the driver could cull the right-aligned words, leaving just the paint.
func _check_lettering() -> void:
	for resolution: Vector2i in [Vector2i(1920,1080), Vector2i(3840,2160)]:
		root.size = resolution
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		assert(frame.get_size() == resolution)
		# Sample the centre of ULTRON, away from the border and portrait.
		var dark := 0
		var coral := 0
		for x in range(920,1160,4):
			for y in range(370,424,4):
				var color := frame.get_pixel(x*resolution.x/1600, y*resolution.y/900)
				if color.r < 0.4:
					dark += 1
				if color.r > 0.75:
					coral += 1
		assert(dark > 140 and coral > 140, "Missing lettering or paint at %s" % resolution)
