extends SceneTree

const CameraMath := preload("res://scripts/view/board_camera_math.gd")
const VillainPlan := preload("res://scripts/core/villain_plan.gd")
const HeroVisibility := preload("res://scripts/view/hero_visibility.gd")
const ActionRules := preload("res://scripts/core/action_rules.gd")
const HudText := preload("res://scripts/view/hud_text.gd")
const PlaybackText := preload("res://scripts/view/playback_text.gd")
const FigureLayout := preload("res://scripts/view/figure_layout.gd")
const LocationPoolView := preload("res://scripts/view/location_pool_view.gd")

func _init() -> void:
	var display := preload("res://scripts/view/display_preferences.gd")
	assert(display.resolutions(Vector2i(1920,1080), Vector2i(1600,900), false).has(Vector2i(1920,1080)))
	assert(not display.resolutions(Vector2i(1920,1080), Vector2i(1600,900), false).has(Vector2i(2560,1440)))
	assert(display.resolutions(Vector2i(2560,1440), Vector2i.ZERO, true).has(Vector2i.ZERO))
	assert(is_equal_approx(display.render_scale(Vector2i(1920,1080), Vector2i(2560,1440)), 0.75))
	assert(display.render_scale(Vector2i.ZERO, Vector2i(2560,1440)) == 1.0)
	var display_path := "user://module_test_display.cfg"
	assert(display.save_preferences(true, Vector2i(1920,1080), display_path) == OK)
	assert(display.load_preferences(display_path) == {"fullscreen": true, "resolution": Vector2i(1920,1080)})
	DirAccess.remove_absolute(display_path)
	assert(CameraMath.limit_focus(Vector3(30, 5, -30), false, 0, 22) == Vector3(22, 0, -22))
	assert(is_equal_approx(CameraMath.limit_focus(Vector3(30, 5, 30), true, 0, 22).length(), 10.2))
	assert(is_equal_approx(CameraMath.limit_focus(Vector3(30, 5, 30), true, 1, 22).length(), 15.2))
	assert(CameraMath.pan_offset(Vector2(1, 0), 0, 4, 0.5).is_equal_approx(Vector3(2, 0, 0)))
	assert(CameraMath.pan_offset(Vector2(1, 0), PI / 2, 4, 0.5).is_equal_approx(Vector3(0, 0, -2)))
	assert(CameraMath.pan_offset(Vector2(1, 1), 0, 4, 0.5).length() <= 2.0001)
	assert(CameraMath.zoom_amount(21, 21, 4.65) == 0.0)
	assert(CameraMath.zoom_amount(4.65, 21, 4.65) == 1.0)
	assert(VillainPlan.wrap_location(-1, 6) == 5)
	assert(VillainPlan.wrap_location(6, 6) == 0)
	var card := MasterPlanCard.new()
	card.spawn = {"left": [Sym.CIVILIAN, Sym.THUG, Sym.THUG], "right": [Sym.CIVILIAN], "center": [Sym.THUG]}
	assert(VillainPlan.placements(card, 0, 6) == [
		{"location": 5, "token": Sym.THUG, "key": "left"},
		{"location": 5, "token": Sym.THUG, "key": "left"},
		{"location": 5, "token": Sym.CIVILIAN, "key": "left"},
		{"location": 0, "token": Sym.THUG, "key": "center"},
		{"location": 1, "token": Sym.CIVILIAN, "key": "right"}
	])
	card.spawn.clear()
	assert(VillainPlan.placements(card, 5, 6).is_empty())
	var path := "user://module_test_hero_visibility.cfg"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	assert(HeroVisibility.load_hidden(path).is_empty())
	assert(HeroVisibility.save_hidden(path, ["iron_man"]))
	assert(HeroVisibility.load_hidden(path) == ["iron_man"])
	DirAccess.remove_absolute(path)
	var locations: Array = []
	for i in 6:
		locations.append(LocationState.new())
	assert(ActionRules.move_targets(locations, 0, 0).is_empty())
	assert(ActionRules.move_targets(locations, 0, 1) == {5: 1, 1: 1})
	assert(ActionRules.move_targets(locations, 0, 3) == {5: 1, 4: 2, 3: 3, 1: 1, 2: 2})
	assert(ActionRules.person_cost(locations[0], Sym.THUG) == 1)
	assert(FigureLayout.offset(0, 1).is_equal_approx(Vector3(0, 0.018, 0.72)))
	assert(FigureLayout.offset(0, 2).is_equal_approx(Vector3(-0.82, 0.018, 0.72)))
	assert(FigureLayout.offset(1, 2).is_equal_approx(Vector3(0.82, 0.018, 0.72)))
	assert(FigureLayout.scale_for_count(5).x < 1.0)
	var entry := {"name": "Central Park", "expansion": "Grundspiel"}
	assert(LocationPoolView.matches_filter(entry, "central_park", "park", "", 0, 0, true))
	assert(not LocationPoolView.matches_filter(entry, "central_park", "park", "Other", 1, 0, true))
	assert(not LocationPoolView.matches_filter(entry, "central_park", "", "", 0, 2, true))
	assert(LocationPoolView.matches_filter(entry, "central_park", "", "", 0, 2, false))
	var villain := VillainState.new()
	assert(not VillainPlan.can_take_damage(false, villain, locations, {}))
	assert(VillainPlan.can_take_damage(true, villain, locations, {}))
	villain.protected_by_location_crises = true
	assert(not VillainPlan.can_take_damage(true, villain, locations, {locations[0]: 1}))
	villain.protected_by_location_crises = false
	assert(VillainPlan.can_take_damage(true, villain, locations, {locations[0]: 1}))
	var threat := ThreatCard.from_dict({"passives": ["villain_invulnerable", "entangling_trap", "elite_thugs"]})
	locations[0].threat = threat
	assert(not VillainPlan.can_take_damage(true, villain, locations, {}))
	assert(ActionRules.move_targets(locations, 0, 1).is_empty())
	assert(ActionRules.move_targets(locations, 0, 2) == {5: 2, 1: 2})
	assert(ActionRules.person_cost(locations[0], Sym.THUG) == 2)
	threat.cleared = true
	assert(VillainPlan.can_take_damage(true, villain, locations, {}))
	assert(ActionRules.remaining({"pool": {Sym.ATTACK: 2}}, {Sym.ATTACK: 1}, Sym.ATTACK) == 3)
	assert(ActionRules.remaining({"pool": {Sym.ATTACK: 2}, "double_tokens": true}, {Sym.ATTACK: 1}, Sym.ATTACK) == 4)
	assert(CameraMath.ray_plane(Vector3(2, 5, 3), Vector3.DOWN, 1) == Vector3(2, 1, 3))
	assert(CameraMath.ray_plane(Vector3(2, 5, 3), Vector3.RIGHT, 1).x == INF)
	assert(CameraMath.ray_plane(Vector3(2, 5, 3), Vector3.UP, 1).x == INF)
	var view := Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 10, 0))
	assert(CameraMath.orthographic_plane(Vector2(400, 300), Vector2(800, 600), 6, view, 0).is_equal_approx(Vector3.ZERO))
	assert(CameraMath.orthographic_plane(Vector2(500, 300), Vector2(800, 600), 6, view, 0).is_equal_approx(Vector3.RIGHT))
	var first := {"type": "hero", "id": "first"}
	var second := {"type": "hero", "id": "second"}
	var story := [first, {"type": "villain"}, second, {"type": "villain"}]
	assert(ActionRules.previous_hero_entry(story, 0).is_empty())
	assert(ActionRules.previous_hero_entry(story, 2) == first)
	assert(ActionRules.previous_hero_entry(story, 4) == second)
	var hero_a := HeroState.new()
	var hero_b := HeroState.new()
	hero_a.location = 2
	hero_b.location = 3
	assert(ActionRules.heroes_at([hero_a, hero_b], 2) == [hero_a])
	assert(ActionRules.heroes_at([hero_a, hero_b], 0).is_empty())
	hero_b.location = 2
	assert(ActionRules.heroes_at([hero_a, hero_b], 2) == [hero_a, hero_b])

	# Preserve card-before-marker priority, explicit wild choice and token bonuses.
	var payment := {"pool": {Sym.ATTACK: 1, Sym.WILD: 1}, "spent": {}, "pool_spent": {}}
	var markers := {Sym.ATTACK: 1}
	assert(ActionRules.pay(payment, markers, Sym.ATTACK) == "")
	assert(markers[Sym.ATTACK] == 1 and payment.pool_spent[Sym.ATTACK] == 1)
	assert(ActionRules.pay(payment, markers, Sym.ATTACK, true) == " (Joker)")
	assert(ActionRules.pay(payment, markers, Sym.ATTACK) == " (Marker)")
	assert(payment.token_spent[Sym.ATTACK] == 1 and payment.spent[Sym.ATTACK] == 2)
	assert(ActionRules.pay(payment, markers, Sym.ATTACK) == "")
	var bonus := {"pool": {Sym.ATTACK: 0}, "spent": {}, "pool_spent": {}, "double_tokens": true, "gamora_bonus": true}
	var bonus_markers := {Sym.ATTACK: 1}
	assert(ActionRules.pay(bonus, bonus_markers, Sym.ATTACK) == " (Marker)")
	assert(bonus.pool[Sym.ATTACK] == 2 and bonus_markers[Sym.ATTACK] == 0)

	# UI formatting remains read-only and can be verified without a 3D renderer.
	var display_game := GameController.new()
	display_game.locations = locations
	display_game.villain = villain
	villain.deck = Deck.new()
	villain.name = "Testschurke"
	villain.location = 0
	locations[0].name = "Mitte"
	locations[5].name = "Links"
	locations[1].name = "Rechts"
	display_game.villain_damageable = true
	display_game.storyline = [{"type": "villain"}]
	var summary := HudText.villain_summary(display_game)
	assert(summary.life == "10/10" and summary.master_count == "0/1")
	assert("Verwundbar" in summary.info and "Testschurke" in summary.overview)
	assert("Mitte" in HudText.location_text(display_game, 0))
	villain.protected_by_location_crises = true
	display_game.crisis_tokens[locations[0]] = 2
	summary = HudText.villain_summary(display_game)
	assert(summary.plot == "KRISEN  ×2" and "Durch Ortskrisen geschützt" in summary.info)
	assert("Krisen  ×2" in HudText.location_text(display_game, 0))
	assert(display_game.crisis_tokens[locations[0]] == 2)
	assert(is_equal_approx(PlaybackText.reading_time(""), 1.65))
	assert(is_equal_approx(PlaybackText.reading_time("x".repeat(300)), 5.60))
	assert(PlaybackText.wave_text(display_game, []) == "")
	assert(PlaybackText.wave_text(display_game, [
		{"kind": "drop", "origin": 0, "token": Sym.CIVILIAN},
		{"kind": "overflow", "origin": 0, "token": Sym.CIVILIAN},
		{"kind": "drop", "origin": 5, "token": Sym.THUG},
		{"kind": "drop", "origin": 1, "token": Sym.THUG}
	]) == "2 Zivilisten am Ort von Testschurke.\nMitte\nLinks  ·  1 Handlanger\nLinks\nRechts  ·  1 Handlanger\nRechts")
	assert(PlaybackText.threat_text(display_game, {"location": 0, "trigger": "bam", "message": "Test"}) == "BAM! in Mitte löst die Gefahr aus. Test")
	display_game.abandon()
	print("CLEANUP_MODULES_OK")
	quit()
