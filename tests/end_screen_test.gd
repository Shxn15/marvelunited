extends "res://tests/wip_scene.gd"
## WIP "Endbildschirm im Comic-Stil" and "Impact-Bild am Spielende": every villain can be inked,
## the pictures let the ready screen be seen and leave, a click ends them at once, the rest of the
## HUD comes back, every size of team fits, and without the switches the panels are as before.

const Layout := preload("res://scripts/view/selection_layout.gd")


func run() -> void:
	_check_ink()
	await _start()
	await _check_victory()
	await _check_defeat()
	await _check_switches()
	await _stop()
	await _check_teams()
	await _check_shatter()
	_check_flames()
	await _start(16, ["spider_man"])
	g._lose("Test")
	hud.refresh()
	await _frames(3)
	assert(hud._overlay.find_child("Hero_*", true, false) != null)
	await _stop()
	await _check_six()
	print("END_SCREEN_OK")
	quit()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check_ink() -> void:
	var db := ContentDB.new()
	db.load_all()
	for id: String in db.villains:
		if TableStyle.portrait(id) != null:
			assert(EndImpact.ready_for(id), "%s is not inked (tools/make_villain_ink.py)." % id)
			var head: Array = EndImpact.heads()[id]
			assert(head[0] > 0.1 and head[0] < 0.9 and head[1] > 0.1 and head[1] < 0.5 and head[2] > 0.4 and head[2] <= 1.0, id)
	assert(not EndImpact.ready_for("not_known"))
	for id: String in db.heroes:
		if ResourceLoader.exists(HoloStand.mask_path(id)):
			assert(ComicEnd.heads().has(id), "%s: where is the head? (tools/make_figure_masks.py)" % id)


func _check_victory() -> void:
	g.villain.health = 0
	g._win("%s wurde besiegt!" % g.villain.name)
	hud.refresh()
	await _frames(2)
	var screen: Control = hud._overlay
	var impact: EndImpact = screen.impact
	assert(screen.visible and impact.won and impact.duration() < 0.7)
	assert(not screen._comic.visible and _others().all(func(n: CanvasItem) -> bool: return n.visibility_layer == 1), "The table is still to be seen.")
	assert(screen.next_button != null and screen.next_button.text.begins_with("NOCHMAL SPIELEN"))
	await impact.revealed
	assert(screen._comic.visible and _others().all(func(n: CanvasItem) -> bool: return n.visibility_layer == 0))
	await _gone(impact)
	assert(screen.next_button.has_focus())
	assert(_texts().has("Letzter Treffer: " + g.active_hero().name))
	assert(screen._comic._banner._title == "SIEG!" and screen._comic._banner._role == g.villain.name.to_upper() + " BESIEGT")
	var peek: Button = screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "BRETT ANSEHEN")[0]
	peek.button_down.emit()
	assert(screen.modulate.a == 0.0 and _others().all(func(n: CanvasItem) -> bool: return n.visibility_layer == 0), "Nothing but the table.")
	peek.button_up.emit()
	assert(screen.modulate.a == 1.0)
	screen.hide()
	assert(_others().all(func(n: CanvasItem) -> bool: return n.visibility_layer == 1), "The HUD is back.")


func _check_defeat() -> void:
	var screen: Control = hud._overlay
	g.won = false
	g.game_over_reason = "Alle Helden sind gleichzeitig K.O."
	g.villain.health = 2
	screen.present(g)
	await _frames(2)
	var impact: EndImpact = screen.impact
	assert(not impact.won and impact.duration() < 1.0)
	# Every exposure has its picture, the last one ends it.
	var told := []
	impact.revealed.connect(func() -> void: told.append("revealed"))
	impact.finished.connect(func() -> void: told.append("finished"))
	impact.set_process(false)
	for tick in 12:
		impact.show_at(tick)
	assert(told.is_empty() and impact._trails.visible)
	impact.show_at(12)
	assert(told == ["revealed"] and impact._picture.visible and not impact._trails.visible)
	assert(impact._ink.get_shader_parameter("crack") == 0.0, "The winner stands whole.")
	impact.show_at(44)
	assert(told == ["revealed"] and impact._trails.visible)
	# A click ends it at once.
	_click(Vector2(800, 300))
	assert(told == ["revealed", "finished"])
	await _gone(impact)
	assert(screen._comic._banner._title == "NIEDERLAGE" and screen._comic._banner._role == g.villain.name.to_upper() + " GEWINNT")
	assert(_texts().has("Alle Helden sind gleichzeitig K.O") and screen.visible)
	screen.hide()


func _check_switches() -> void:
	var screen: Control = hud._overlay
	WipSettings.set_enabled(WipSettings.END_IMPACT, false)
	screen.present(g)
	await _frames(2)
	assert(not is_instance_valid(screen.impact) and screen._comic.visible)
	WipSettings.set_enabled(WipSettings.COMIC_END, false)
	screen.hide()
	screen.present(g)
	await _frames(2)
	assert(screen._comic == null and _texts().has("DEIN TEAM") and _others().all(func(n: CanvasItem) -> bool: return n.visibility_layer == 1))
	screen.hide()
	WipSettings.use_defaults()


## One to four heroes: every bay lies within the room for the team, beside the numbers.
func _check_teams() -> void:
	var db := ContentDB.new()
	db.load_all()
	for victory: bool in [true, false]:
		for count in range(1, 5):
			var comic := ComicEnd.new(victory, func(_key: String, _delay: float, _db := 0.0) -> void: pass)
			root.add_child(comic)
			var stats := []
			for id: String in ["cyclops", "gamora", "daredevil", "hulk"].slice(0, count):
				var hero := HeroState.new()
				hero.id = id
				hero.name = db.heroes[id].name
				stats.append({"hero": hero, "damage": 3, "ko": 1})
			comic.team(stats)
			var figures := comic.find_children("Hero_*", "", true, false)
			assert(figures.size() == count)
			for figure: Control in figures:
				_check_head(figure)
				var bay: Vector4 = (figure.material as ShaderMaterial).get_shader_parameter("bay")
				var left := 704.0 if victory else 48.0
				assert(bay.x >= left - 0.1 and bay.x + bay.z <= left + 810.1 and bay.z > 150.0)
				assert(figure.position.y + figure.size.y > bay.y + bay.w and figure.position.y < bay.y, "Feet below the edge, head above.")
			comic.free()
	await process_frame


## Whichever way a hero leans, the head is in the middle of the bay and the picture fills it.
func _check_head(figure: Control) -> void:
	var paint := figure.material as ShaderMaterial
	var bay: Vector4 = paint.get_shader_parameter("bay")
	var at: Vector2 = paint.get_shader_parameter("at")
	var dim: Vector2 = paint.get_shader_parameter("dim")
	var neck: float = paint.get_shader_parameter("neck")
	var head: Array = ComicEnd.heads()[figure.name.trim_prefix("Hero_")]
	var left := bay.x + (bay.y + bay.w - neck) * ComicEnd.SLANT
	assert(at.x <= left and at.x + dim.x >= left + bay.z, "No gap beside the picture.")
	assert(absf(at.x + (head[0] + head[1]) * 0.5 * dim.x - left - bay.z * 0.5) < bay.z * 0.16, str(figure.name))


## The villain's picture is whole, breaks into pieces that fill it, and is gone.
func _check_shatter() -> void:
	var ring := ShatteredRing.new("red_skull")
	var told := []
	ring.struck.connect(func() -> void: told.append("struck"))
	ring.burst.connect(func() -> void: told.append("burst"))
	root.add_child(ring)
	ring.set_process(false)
	var area := 0.0
	for piece: ShatteredRing.Piece in ring._pieces:
		for i in piece.shape.size():
			area += absf(piece.shape[i - 1].cross(piece.shape[i])) * 0.5
	assert(ring._pieces.size() > 20 and absf(area / (PI * pow(ShatteredRing.RADIUS, 2)) - 1.0) < 0.02)
	ring._process(0.5)
	assert(told.is_empty())
	ring._process(0.32)
	assert(told == ["struck"])
	ring._process(0.3)
	assert(told == ["struck", "burst"] and not ring.is_queued_for_deletion())
	ring._process(2.0)
	assert(ring.is_queued_for_deletion())
	await process_frame


## The flames of the headline never stop; those of a turn banner are as before.
func _check_flames() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://scripts/view/turn/flame.gdshader")
	var flames := preload("res://scripts/view/turn/turn_impulse.gd").new()
	flames.endless = true
	var seen := {}
	var bolts := 0
	for i in 60:
		flames.pose(5.0 + i / 15.0, true, 0.0, 1.0, paint)
		seen[paint.get_shader_parameter("tile")] = true
		bolts += 1 if flames.shown in [26, 28, 30, 45, 47] else 0
	assert(seen.size() == 6 and bolts > 5 and bolts < 40)
	flames.endless = false
	flames.pose(5.0, true, 0.0, 1.0, paint)
	assert(flames.beat == 60)
	flames.free()


## Of the Sinister Six one who fell or still stands is shown, never the whole strip.
func _check_six() -> void:
	Fixture.prepare(root)
	root.get_node("ReleaseSession").restart_villain = "sinister_six"
	main = load("res://scenes/main.tscn").instantiate()
	main.animate_turns = false
	root.add_child(main)
	g = main.game
	await _frames(2)
	assert(g.six != null)
	assert(g.six.members.has(EndImpact.face(g)) and g.six.members[EndImpact.face(g)].health > 0)
	g.won = true
	for m: SixEncounter.Member in g.six.members.values():
		m.health = 0
	assert(EndImpact.ready_for(EndImpact.face(g)))
	await _stop()


func _others() -> Array:
	return hud.get_children().filter(func(n: Node) -> bool: return n is CanvasItem and n != hud._overlay)


func _texts() -> Array:
	return hud._overlay.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)


func _gone(impact: EndImpact) -> void:
	for frame in 4000:
		if not is_instance_valid(impact):
			await process_frame
			return
		await process_frame
	assert(false, "The impact pictures never end.")
