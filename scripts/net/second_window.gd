class_name SecondWindow
extends RefCounted
## Trying an online match alone on one computer: opens the game once more beside this window, where
## it joins the lobby by itself. Such a window is silent, writes no statistics and closes together
## with the lobby.

const CODE := "--beitreten="
const NAME := "--fenster="

## The processes started from this window.
static var started: Array = []


## The code this window was opened with, "" for an ordinary start.
static func code() -> String:
	return _argument(CODE)


static func is_this() -> bool:
	return not code().is_empty()


## Of its player: which window of this computer it is.
static func title(number := 0) -> String:
	return "Fenster %d" % (number if number > 0 else maxi(2, int(_argument(NAME))))


static func _argument(key: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(key):
			return argument.trim_prefix(key)
	return ""


## Starts window `number` with the right half of the screen; this window gets the left one. If it is
## part of the editor it stays where it is, and the new one stays on top, or the first click would
## send it behind the editor. False when it could not be started.
static func open(lobby: String, number: int, window: Window) -> bool:
	var arguments := PackedStringArray()
	if OS.has_feature("editor"):
		arguments.append_array(["--path", ProjectSettings.globalize_path("res://")])
	arguments.append_array(["--log-file", OS.get_user_data_dir().path_join("logs/fenster_%d.log" % number)])
	if DisplayServer.get_name() == "headless":
		arguments.append("--headless")
	else:
		var embedded := Engine.is_embedded_in_editor()
		var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
		var wide := usable.size.x * (0.4 if embedded else 0.5)
		var room := Vector2i(Vector2(wide, wide * 9.0 / 16.0))
		var top := usable.position.y + maxi(32, floori((usable.size.y - room.y) * 0.5))
		if embedded:
			arguments.append("--always-on-top")
		else:
			window.mode = Window.MODE_WINDOWED
			window.size = room
			window.position = Vector2i(usable.position.x, top)
		var corner := Vector2i(usable.end.x - room.x, top) + Vector2i(-40, 40) * (number - 2)
		arguments.append_array(["--windowed", "--resolution", "%dx%d" % [room.x, room.y], "--position", "%d,%d" % [corner.x, corner.y]])
	arguments.append_array(["--", CODE + lobby, NAME + str(number)])
	var process := OS.create_instance(arguments)
	if process > 0:
		started.append(process)
	return process > 0


## Right after its start: silent, named so that the windows can be told apart, and on its way into
## the lobby. It closes together with the lobby, and also when the first window is gone without a
## word, as after a stop in the editor. A line that went dead alone is no reason.
static func settle_in(session: OnlineSession, window: Window) -> void:
	AudioServer.set_bus_mute(0, true)
	window.title = "Marvel United · " + title()
	var known := {"seated": false}
	session.changed.connect(func() -> void:
		if session.seated():
			known.seated = true
		elif session.problem == OnlineSession.CLOSED or (known.seated and session.problem in ["", OnlineSession.GONE]):
			session.get_tree().quit())
	var watch := Timer.new()
	watch.ignore_time_scale = true
	watch.timeout.connect(func() -> void:
		if known.seated and session.orphaned():
			session.get_tree().quit())
	session.add_child(watch)
	watch.start(1.0)
	session.join(code(), title(), ["127.0.0.1"])
