extends SceneTree
## Called by test_live_sync.py with an isolated local remote and disposable clone.
const Sync := preload("res://addons/mu_studio/live_sync.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var sync := Sync.new(args[0], args[1], args[2].replace("__PERCENT__", "%"))
	var thread := Thread.new()
	assert(thread.start(sync.poll) == OK)
	var result: Dictionary = thread.wait_to_finish()
	if result.has("target") and result.target != result.previous and args[3] != "fetch":
		if args[3] == "edit":
			var file := FileAccess.open(args[0].path_join("scene.txt"), FileAccess.WRITE)
			file.store_string("unsaved local work")
			file.close()
		result = sync.apply_update(result)
	print("MU_RESULT ", JSON.stringify(result))
	quit()
