extends SceneTree
## The online lobby on the screen of its host and of a guest, with a second player over a real
## connection on this computer: the entrance with codes and errors, the list of heroes and what
## happens when two want the same one, bots, the opponent and the rules, and the large button.
## godot --headless --path . --script res://tests/online_lobby_view_test.gd

const HERE := ["127.0.0.1"]

var session: OnlineSession
var other := OnlineSession.new()
var selection: Node
var lobby: Control


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1600, 900)
	WipSettings.use_defaults()
	if FileAccess.file_exists(OnlineProfile.path):
		DirAccess.remove_absolute(OnlineProfile.path)
	# The place of an earlier version: its code cannot be read any more.
	OnlineProfile.remember_place("1234-5678-90AB-CDEF", PackedByteArray())
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(5)
	session = current_scene._online
	selection = current_scene._selection
	selection._catalog.settings_path = "user://online_lobby_view_test.cfg"
	selection._catalog.favorites.clear()
	root.add_child(other)
	# After a campaign its opponent may still be chosen; here it is none.
	selection._villain = "thanos"
	selection.get_node("MainMenu").open_online()
	lobby = selection.get_node("MainMenu/OnlineLobby")
	assert(not selection._db.villains[selection._villain].get("campaign_only", false))
	await _frames(2)
	_check_entrance()
	await _check_list()
	await _check_bots()
	await _check_plan()
	await _check_guest()
	print("ONLINE_LOBBY_VIEW_OK")
	quit(0)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _until(done: Callable, what: String) -> void:
	var stop := Time.get_ticks_msec() + 15000
	while not done.call():
		assert(Time.get_ticks_msec() < stop, "waited in vain: " + what)
		await process_frame


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event, true)


func _mine() -> Dictionary:
	return session.room.of(session.me)


# ---------------------------------------------------------------- the entrance

func _check_entrance() -> void:
	var door: LobbyEntrance = lobby.entrance
	assert(door.visible and not lobby.plan.visible and not lobby.go.visible and lobby.stage.pose == LobbyStage.Pose.ENTRANCE)
	assert(not door.create.disabled and door.join.disabled and door._note.text == LobbyEntrance.HOW)
	var code := InviteCode.write(["192.168.178.24"], InviteCode.PORT, InviteCode.fresh_secret())
	door.code.text = " " + code.to_lower().replace("-", " ")
	door.code.text_changed.emit(door.code.text)
	assert(not door.join.disabled and door._note.text == "CODE ERKANNT")
	door.code.text = code.left(-1)
	door.code.text_changed.emit(door.code.text)
	assert(door.join.disabled)
	# One that nobody answers: on the way, and why it did not work, until something else is typed.
	door.put_code(code, LobbyEntrance.PASTED)
	assert(door._note.text == LobbyEntrance.PASTED and not door.cancel.visible)
	door.join.pressed.emit()
	assert(session.role == OnlineSession.Role.GUEST and not session.seated() and door.cancel.visible and door.join.disabled and door.create.disabled and not door.code.editable)
	assert(door._note.text == "SUCHE DEN GASTGEBER …")
	session._meeting.answered = true
	lobby._show_way_in()
	assert(door._note.text == "GASTGEBER GEFUNDEN, VERBINDE …")
	door.cancel.pressed.emit()
	assert(session.role == OnlineSession.Role.NONE and not door.cancel.visible and not door.join.disabled and door._trouble.text.is_empty())
	session._part(OnlineSession.NOBODY)
	assert(door._trouble.text == OnlineSession.NOBODY)
	door.put_code(code, LobbyEntrance.KNOWN)
	assert(door._trouble.text.is_empty())
	# The name is known the next time.
	door.player_name.text = " Anna "
	door.player_name.text_changed.emit(door.player_name.text)
	assert(OnlineProfile.player_name() == "Anna")


# ---------------------------------------------------------------- heroes

func _check_list() -> void:
	OnlineProfile.remember_hero("storm")
	lobby.entrance.create.pressed.emit()
	assert(session.name_of(1) == "Anna" and not lobby.entrance.visible and lobby._rail.get_node("Code") != null)
	_check_reach()
	await _frames(2)
	# The hero of the last time is on show at once, but not taken.
	var tray: ActorTray = lobby.tray
	assert(tray.visible and tray.kind == "hero" and tray.current == "storm" and _mine().hero == "storm" and not _mine().ready and lobby.stage.pose == LobbyStage.Pose.CHOICE)
	assert(tray._tiles.size() == selection._db.heroes.size() and not lobby.go.visible and lobby.plates[0].size == PlacePlate.SMALL)
	tray.search.text = "spider"
	tray.search.text_changed.emit("spider")
	assert(tray._tiles.size() in range(2, 12) and tray._tiles.has("spider_man") and not tray._tiles.has("storm"))
	tray.search.text = "xyz"
	tray.search.text_changed.emit("xyz")
	assert(tray._tiles.is_empty() and tray._nothing.visible)
	tray.search.text = ""
	tray._filter("X-Men", false)
	assert(tray._tiles.has("storm") and not tray._tiles.has("iron_man"))
	tray._tiles["storm"].starred.emit()
	tray._filter("", true)
	assert(tray._tiles.keys() == ["storm"] and tray._tiles["storm"].favorite)
	tray._filter("", false)
	assert(tray._tiles["storm"].position == Vector2(6, 6) and tray._tiles.size() == selection._db.heroes.size())
	await _frames(2)
	(tray._chips.get_node("Zufall") as Button).pressed.emit()
	assert(tray.current != "storm" and _mine().hero == tray.current and not _mine().ready)
	# Somebody else is quicker.
	tray._choose("gambit")
	other.join(session.code, "Ben", HERE)
	await _until(other.seated, "the friend")
	other.pick("gambit", true)
	await _until(func() -> bool: return tray.about.button.disabled, "the hero of the friend")
	assert(tray.about.button.text == "SCHON VERGEBEN" and tray._tiles["gambit"].owner_name == "Ben" and not _mine().ready)
	tray._take()
	assert(tray.visible and session.room.taker("gambit").name == "Ben")
	tray._choose("rogue")
	assert(not tray.about.button.disabled)
	tray._tiles["rogue"].meant.emit()
	assert(not tray.visible and _mine().hero == "rogue" and _mine().ready and OnlineProfile.hero() == "rogue" and lobby.stage.pose == LobbyStage.Pose.ROOM)
	assert(lobby.go.text == "PARTIE STARTEN" and not lobby.go.disabled and lobby.plates[0].has_node("Change") and not lobby.plates[1].has_node("Change"))
	# Looking around and going back: the hero is one's own again.
	lobby._figures[0].pressed.emit()
	assert(tray.visible and not _mine().ready)
	tray._choose("hulk")
	_press(KEY_ESCAPE)
	assert(not tray.visible and _mine().hero == "rogue" and _mine().ready)
	(lobby.plates[0].get_node("Change") as Button).pressed.emit()
	tray._choose("hulk")
	_press(KEY_ENTER)
	assert(not tray.visible and session.room.team() == ["hulk", "gambit"])
	# With a friend inside, Esc asks.
	_press(KEY_ESCAPE)
	assert(session.seated() and lobby.has_node("MenuConfirm"))
	lobby.get_node("MenuConfirm").free()
	# The friend changes his mind.
	other.pick("storm", false)
	await _until(func() -> bool: return lobby.go.disabled, "the friend to look at another one")
	assert(lobby.go.text == "PARTIE STARTEN" and lobby.go._under.text == "BEN WÄHLT NOCH")
	other.pick("storm", true)
	await _until(func() -> bool: return not lobby.go.disabled, "the friend to be ready")


## How far the code reaches, beside it. Without a frame in between nobody goes to the internet.
func _check_reach() -> void:
	var before: String = lobby._reach.text
	lobby._show_reach()
	assert(lobby._reach.text == before and before.contains("NUR WER IHN HAT"))
	Mailbox.ear = "ws://127.0.0.1:9/%s"
	lobby._show_reach()
	assert(lobby._reach.text == lobby.REACH[Rendezvous.Outlook.ASKING][0])
	session._meeting._since -= Rendezvous.CLEAR
	session._meeting._look_out()
	lobby._show_reach()
	assert(lobby._reach.text == lobby.REACH[Rendezvous.Outlook.NONE][0])
	Mailbox.ear = ""
	var copy: Button = lobby._rail.get_node("Code/Copy")
	for words: Array in lobby.REACH.values():
		lobby._reach.text = words[0]
		lobby._reach.reset_size()
		assert(lobby._reach.position.x + lobby._reach.size.x < copy.position.x, words[0])


# ---------------------------------------------------------------- bots and the opponent

func _check_bots() -> void:
	(lobby.plates[2].get_node("Bot") as Button).pressed.emit()
	await _frames(1)
	(lobby.plates[3].get_node("Bot") as Button).pressed.emit()
	await _frames(1)
	assert(session.room.places.size() == 4 and session.room.team().size() == 4 and session.room.has_room() and not lobby.go.disabled)
	assert(lobby._line.text == "ALLE PLÄTZE BESETZT" and lobby.plates.all(func(plate: PlacePlate) -> bool: return not plate.has_node("Bot")))
	# Another hero for the first of them, by a click on its figure.
	assert(not lobby._figures[2].disabled and lobby._figures[1].disabled)
	lobby._figures[2].pressed.emit()
	assert(lobby.tray.visible and lobby.tray._title.text == "HELD FÜR DEN BOT")
	lobby.tray._choose("jubilee")
	assert(session.room.places[2].hero != "jubilee")
	lobby.tray._take()
	assert(not lobby.tray.visible and session.room.places[2].hero == "jubilee")
	await _until(func() -> bool: return other.room.team() == session.room.team(), "the bots at the friend")
	await _frames(1)
	(lobby.plates[3].get_node("Away") as Button).pressed.emit()
	await _frames(1)
	assert(session.room.team() == ["hulk", "storm", "jubilee"] and lobby.plates[3].has_node("Bot"))
	# While the list is open for it, it goes: the list closes.
	lobby._figures[2].pressed.emit()
	session.remove_bot(session.room.places[2].id)
	assert(not lobby.tray.visible and session.room.places.size() == 2)


func _check_plan() -> void:
	(lobby.plan.get_node("ChangeFoe") as Button).pressed.emit()
	var tray: ActorTray = lobby.tray
	assert(tray.visible and tray.kind == "villain" and not lobby.plates[0].visible and lobby.plan.visible and not tray._tiles.has("thanos"))
	tray._choose("mysterio")
	assert(lobby.stage._foe == "mysterio" and session.plan.villain != "mysterio")
	# Only looked at.
	_press(KEY_ESCAPE)
	assert(not tray.visible and lobby.stage._foe == session.plan.villain)
	(lobby.plan.get_node("ChangeFoe") as Button).pressed.emit()
	tray._choose("mysterio")
	tray._take()
	assert(session.plan.villain == "mysterio" and lobby.stage._foe == "mysterio" and not tray.visible)
	# The rules of every opponent end above its button.
	for id: String in selection._db.villains:
		if not selection._db.villains[id].get("campaign_only", false):
			lobby.plan.show_plan({}, selection._db.villains[id], true, false)
			var key: Button = lobby.plan.get_node("ChangeFoe")
			var texts: Array = lobby.plan.get_children().filter(func(part: Node) -> bool: return part is RichTextLabel)
			assert(texts.size() == 1 and texts[0].position.y + texts[0].get_content_height() < key.position.y and key.position.y + key.size.y < 385.0, id)
	# More rules, but none for one player alone.
	lobby.refresh()
	(lobby.plan.get_node("Row1") as Button).pressed.emit()
	var screen: Control = lobby.get_node("ChallengeScreen")
	assert(screen._items.has("plan_b") and not screen._items.has("solo"))
	screen._toggle("plan_b")
	screen._toggle("hard")
	screen._apply(false)
	await _until(func() -> bool: return other.plan.get("rules") == 1 and other.plan.difficulty == 2 and other.plan.villain == "mysterio", "the rules at the friend")
	# The window with the locations fits on the screen.
	lobby.plan.places_wanted.emit()
	await _frames(3)
	var window: Window = selection._location_dialog
	assert(window.visible and window.position.y >= 0 and window.position.y + window.size.y <= 900, "%s %s" % [window.position, window.size])
	selection._close_location_pool()
	# The lobby closes.
	session.leave()
	assert(lobby.entrance.visible and not lobby.plan.visible and lobby.plates.all(func(plate: PlacePlate) -> bool: return not plate.visible))
	await _until(func() -> bool: return other.role == OnlineSession.Role.NONE, "the friend to be out")


# ---------------------------------------------------------------- as a guest

func _check_guest() -> void:
	assert(other.open_lobby("Mia", HERE))
	other.show_plan({"villain": "ultron", "difficulty": 0, "rules": 0, "places": 9, "all": 9})
	other.pick("hulk", true)
	lobby.entrance.put_code(other.code, LobbyEntrance.PASTED)
	lobby.entrance.join.pressed.emit()
	await _until(func() -> bool: return session.seated() and lobby.tray.visible, "the lobby of the friend")
	assert(session.name_of(session.me) == "Anna" and OnlineProfile.last_place().code == other.code and OnlineProfile.last_place()["pass"] == session.own_pass())
	assert(not lobby._keys.has_node("SecondWindow") and lobby._line.text == "PARTIE VON MIA" and lobby.stage._foe == "ultron")
	assert(lobby.tray._tiles["hulk"].owner_name == "Mia")
	lobby.tray._choose("storm")
	lobby.tray._take()
	await _until(func() -> bool: return not lobby.tray.visible, "the own hero")
	assert(lobby.go.text == "WARTE AUF MIA" and lobby.go.disabled and not lobby.plan.has_node("ChangeFoe") and not lobby.plan.has_node("Row0") and not lobby.plates[2].has_node("Bot"))
	# The line goes dead for a moment.
	session.lost = true
	session.changed.emit()
	assert(lobby.go.text == "VERBINDE NEU …" and lobby.go.disabled)
	session.lost = false
	session.changed.emit()
	# The host closes the lobby: the entrance says why.
	other.leave()
	await _until(func() -> bool: return lobby.entrance.visible, "the end of the lobby")
	assert(lobby.entrance._trouble.text == OnlineSession.CLOSED and lobby.stage.pose == LobbyStage.Pose.ENTRANCE)
	_press(KEY_ESCAPE)
	await _until(func() -> bool: return not is_instance_valid(lobby), "the lobby to close")
