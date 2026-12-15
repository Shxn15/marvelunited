extends RefCounted
## Desktop display preferences. Fullscreen uses the native desktop mode; its
## resolution setting scales the 3D render only, preserving sharp HUD text.
const PATH := "user://display_settings.cfg"
const STANDARD := [Vector2i(1280,720), Vector2i(1600,900), Vector2i(1920,1080), Vector2i(2560,1440), Vector2i(3840,2160)]

static func load_preferences(path: String = PATH) -> Dictionary:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return {}
	var fullscreen := bool(config.get_value("display", "fullscreen", false))
	var resolution = config.get_value("display", "resolution", Vector2i.ZERO)
	if not resolution is Vector2i or resolution.x < 0 or resolution.y < 0:
		resolution = Vector2i.ZERO
	return {"fullscreen": fullscreen, "resolution": resolution}


static func save_preferences(fullscreen: bool, resolution: Vector2i, path: String = PATH) -> Error:
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "resolution", resolution)
	return config.save(path)


static func resolutions(limit: Vector2i, current: Vector2i, fullscreen: bool) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if fullscreen:
		result.append(Vector2i.ZERO)
	for candidate: Vector2i in STANDARD:
		if candidate.x <= limit.x and candidate.y <= limit.y:
			# Godot's 3D resolution scale is limited to 0.5–1 for this menu.
			if not fullscreen or raw_scale(candidate, limit) >= 0.5:
				result.append(candidate)
	if not fullscreen and current.x > 0 and current.y > 0 and current.x <= limit.x and current.y <= limit.y and not result.has(current):
		result.append(current)
	if result.is_empty():
		result.append(limit)
	return result


static func raw_scale(target: Vector2i, native: Vector2i) -> float:
	if target == Vector2i.ZERO or native.x <= 0 or native.y <= 0:
		return 1.0
	return minf(float(target.x) / native.x, float(target.y) / native.y)


static func render_scale(target: Vector2i, native: Vector2i) -> float:
	return clampf(raw_scale(target, native), 0.5, 1.0)


static func window_limit(screen: int) -> Vector2i:
	# Leave room for the title bar and window borders.
	var usable := DisplayServer.screen_get_usable_rect(screen).size
	return Vector2i(maxi(1, usable.x - 24), maxi(1, usable.y - 64))


static func restore(window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var settings := load_preferences()
	if not settings.is_empty():
		apply(window, settings.fullscreen, settings.resolution)


static func apply(window: Window, fullscreen: bool, resolution: Vector2i) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var screen := window.current_screen
	if fullscreen:
		window.mode = Window.MODE_FULLSCREEN
		window.scaling_3d_scale = render_scale(resolution, DisplayServer.screen_get_size(screen))
	else:
		window.mode = Window.MODE_WINDOWED
		window.scaling_3d_scale = 1.0
		var limit := window_limit(screen)
		var requested := resolution if resolution.x > 0 and resolution.y > 0 else Vector2i(1600,900)
		var chosen := Vector2i(clampi(requested.x, 1, limit.x), clampi(requested.y, 1, limit.y))
		window.size = chosen
		var usable := DisplayServer.screen_get_usable_rect(screen)
		window.position = usable.position + (usable.size - chosen) / 2
