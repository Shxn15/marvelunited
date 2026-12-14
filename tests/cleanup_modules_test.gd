extends SceneTree

const CameraMath := preload("res://scripts/view/board_camera_math.gd")
const VillainPlan := preload("res://scripts/core/villain_plan.gd")
const HeroVisibility := preload("res://scripts/view/hero_visibility.gd")

func _init() -> void:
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
	print("CLEANUP_MODULES_OK")
	quit()
