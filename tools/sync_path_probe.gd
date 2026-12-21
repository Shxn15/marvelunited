extends SceneTree
## Windows paths as returned by different Godot and environment APIs.
const Sync := preload("res://addons/mu_studio/live_sync.gd")


func _initialize() -> void:
	var local := "C:\\Users\\Test User\\AppData\\Local"
	var expected := "C:/Users/Test User/AppData/Local/MarvelUnited-Live/Projekt"
	# Reproduce the old comparison: path_join generates a mixed separator path.
	assert(local.path_join("MarvelUnited-Live/Projekt").simplify_path() != expected)
	for folder in [local.path_join("MarvelUnited-Live/Projekt"), expected + "/", expected.replace("/", "\\"), expected + "/../Projekt"]:
		assert(Sync.normalize_path(folder) == expected)
	assert(Sync.installation_problem(expected, "", "Windows").contains("LOCALAPPDATA"))
	assert(Sync.installation_problem("C:/wrong", local, "Windows").contains("Falscher Projektordner"))
	assert(Sync.installation_problem(expected, local, "Linux").contains("Windows"))
	# Actual marker validation in a disposable tree, including CRLF and wrong branch.
	var test_local := OS.get_cmdline_user_args()[0]
	var test_root := test_local.path_join("MarvelUnited-Live/Projekt")
	assert(Sync.installation_problem(test_root, test_local, "Windows").contains("marker fehlt"))
	assert(DirAccess.make_dir_recursive_absolute(test_root.path_join(".git")) == OK)
	var marker := FileAccess.open(test_root.path_join(Sync.MARKER), FileAccess.WRITE)
	marker.store_string("daniel-development\r\n")
	marker.close()
	assert(Sync.installation_problem(test_root, test_local, "Windows").contains("Branch"))
	marker = FileAccess.open(test_root.path_join(Sync.MARKER), FileAccess.WRITE)
	marker.store_string(Sync.BRANCH + "\r\n")
	marker.close()
	assert(Sync.installation_problem(test_root, test_local, "Windows").is_empty())
	if OS.get_name() == "Windows":
		assert(Sync.installation_problem(test_root.replace("/", "\\"), test_local.replace("/", "\\"), "Windows").is_empty())
	print("MU_SYNC_PATHS_OK")
	quit()
