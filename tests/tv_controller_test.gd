extends SceneTree
## The real menu and HUD, with exactly the serialized action ids seen on a phone.
const Fixture := preload("res://tests/base_match.gd")
const Server := preload("res://scripts/tv/local_server.gd")
const Qr := preload("res://scripts/tv/pairing_qr.gd")
const View := preload("res://scripts/tv/controller_view.gd")
var view: View


func _initialize() -> void:
	run.call_deferred()


func _state() -> Dictionary:
	var json := view.body().get_string_from_utf8()
	assert(not json.contains("res://") and not json.contains("callback") and not json.contains("initial_seed"))
	return JSON.parse_string(json)


func _press(state: Dictionary, cmd: int) -> void:
	assert(view.choose(int(state.rev), cmd))
	assert(not view.choose(int(state.rev), cmd), "Double tap must not apply twice")


func _server() -> void:
	assert(Server.private_ipv4("192.168.1.3") and Server.private_ipv4("172.31.0.4") and Server.private_ipv4("10.0.0.2"))
	for bad in ["0.0.0.0", "127.0.0.1", "172.32.0.1", "::", "example.org", "203.0.113.1"]:
		assert(not Server.private_ipv4(bad))
	var image := Qr.render("http://192.168.123.123:65535/#abcdef1234567890abcdef1234567890", 1)
	assert(image.get_size() == Vector2i(41,41))
	assert(image.get_pixel(3,3) == Color.WHITE and image.get_pixel(4,4) == Color.BLACK)
	assert(image.get_pixel(5,5) == Color.WHITE and image.get_pixel(6,6) == Color.BLACK)
	var server := Server.new()
	server.memory = "user://tv_controller_test.cfg"
	server.forget()
	assert(not server.knows_phone())
	assert(server.open("127.0.0.1", view.body, view.choose, view.media.serve))
	var origin := "http://" + server.authority
	var pair := "POST /pair HTTP/1.1\r\nHost: %s\r\nOrigin: %s\r\nX-TV: 1\r\nX-Ticket: %s" % [server.authority,origin,server.ticket]
	var read := "GET /state/-1 HTTP/1.1\r\nHost: " + server.authority
	for bad in [read, pair + "bad", pair.replace(origin,"http://example.org"), pair.replace("X-TV: 1","X-TV: 0")]:
		assert(_response(server, bad).begins_with("HTTP/1.1 403"))
	assert(_response(server, pair).begins_with("HTTP/1.1 200"))
	assert(server.ticket.is_empty() and _response(server, pair).begins_with("HTTP/1.1 403"))
	assert(_response(server, read + "\r\nCookie: " + server._cookie).begins_with("HTTP/1.1 200"))
	assert(view.media.serve("../../project.godot").is_empty())
	for key in ["title.ttf","body.ttf"]:
		var bytes: PackedByteArray = view.media.serve(key)[0]
		assert(bytes.size() > 1024 and bytes.slice(0,4) == PackedByteArray([0,1,0,0]))
	# The page on the home screen of the same phone has no cookie, only its key.
	var key := server._key
	var again := pair.replace("X-Ticket: " + pair.get_slice("X-Ticket: ", 1), "X-Ticket: " + key)
	var cookie := server._cookie
	assert(key.length() == 32 and again.ends_with(key))
	assert(_response(server, again).begins_with("HTTP/1.1 200") and server._cookie == cookie)
	assert(_response(server, "GET /?k=%s HTTP/1.1\r\nHost: %s" % [key, server.authority]).begins_with("HTTP/1.1 200"))
	assert(_response(server, "GET /icon.png HTTP/1.1\r\nHost: " + server.authority).begins_with("HTTP/1.1 200"))
	server.stop()
	assert(server._cookie.is_empty() and not server.listener.is_listening())
	# The next start of the game: at the same place, and the key opens it without a new code.
	var later := Server.new()
	later.memory = server.memory
	assert(later.knows_phone() and later.last_address() == "127.0.0.1")
	assert(later.open("127.0.0.1", view.body, view.choose, view.media.serve))
	var back := again.replace(origin, "http://" + later.authority).replace("Host: " + origin.trim_prefix("http://"), "Host: " + later.authority)
	assert(_response(later, back.replace(key, key.reverse())).begins_with("HTTP/1.1 403"))
	assert(_response(later, back).begins_with("HTTP/1.1 200") and later.ticket.is_empty())
	# Pairing anew locks it out.
	later.forget()
	assert(later.open("127.0.0.1", view.body, view.choose, view.media.serve))
	assert(not later.knows_phone() and _response(later, back).begins_with("HTTP/1.1 403"))
	later.stop()


func _response(server: Server, header: String) -> String:
	var req := Server.Request.new()
	server._route(req, header, view.revision)
	return req.output.get_string_from_ascii().left(12)


func run() -> void:
	WipSettings.use_defaults()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var menu: Node = main._selection
	view = main._tv.view
	assert(not main._tv.server.listener.is_listening())
	_server()
	Fixture.select(menu)
	menu._hidden_heroes = ["thor"]
	menu._apply_hero_filters()
	var state := _state()
	assert(state.page == "heroes" and state.next < 0 and state.team.is_empty())
	assert(not state.items.any(func(item: Dictionary) -> bool: return item.id == "thor"))
	assert(not view.choose(int(state.rev), -1) and not view.choose(int(state.rev), 999999))
	_press(state, int(state.sizes[1]))
	assert(menu._count == 3 and menu._sizes[3].button_pressed)
	menu._set_count(2)
	state = _state()
	assert(state.size == 2)
	for id in ["iron_man", "black_widow"]:
		var item: Dictionary = state.items.filter(func(a: Dictionary) -> bool: return a.id == id).front()
		_press(state, int(item.cmd))
		state = _state()
	assert(state.team.size() == 2 and state.next >= 0)
	_press(state, int(state.next))
	state = _state()
	assert(state.page == "foes" and menu._foe_page.visible)
	for foe in state.items:
		assert(not menu._db.villains[foe.id].get("campaign_only", false))
	_press(state, int(state.mode.cmd))
	state = _state()
	assert(state.info.name == menu._db.villains[menu._villain].name)
	menu._preview_villain("dormammu")
	assert(menu._foe_profile.actor_id == "dormammu" and menu._villain == "sinister_six")
	assert(_state().info.health == state.info.health and _state().rev == state.rev)
	_press(state, int(state.items.filter(func(a: Dictionary) -> bool: return a.id == "ultron").front().cmd))
	state = _state()
	assert(menu._foe_profile.actor_id == "ultron" and state.info.health == menu._foe_health.text)
	main.animate_turns = false
	main.setup_seed = 16
	_press(state, int(state.next))
	await process_frame
	await process_frame
	await process_frame
	var g: GameController = main.game
	var hud: Hud = main.hud
	hud.banner.finish()
	state = _state()
	var hero := g.active_hero()
	assert(state.page == "hand" and state.hand.size() == hero.hand.size())
	assert(state.hero.deck == hero.deck.size() and state.locations.size() == g.locations.size())
	var card: HeroCard = hero.hand[0]
	assert(state.hand[0].name == card.name and view.media.visible.has(state.hand[0].image))
	var old_state := state
	g.changed.emit()
	assert(not view.choose(int(old_state.rev), int(old_state.hand[0].cmd)))
	state = _state()
	_press(state, int(state.hand[0].cmd))
	assert(g.storyline.back().card == card and hud.flights.busy())
	hud.flights.finish_all()
	hero.tokens[Sym.MOVE] = 1
	hero.tokens[Sym.WILD] = 1
	g.process()
	state = _state()
	assert(state.page == "board" and state.end >= 0 and not state.warning.is_empty())
	var move: Dictionary = state.actions.filter(func(a: Dictionary) -> bool: return a.kind == "move" and a.cost == 1).front()
	var origin := hero.location
	_press(state, int(move.wild))
	assert(hero.location == int(move.at) and g.journal.back().action.use_wild)
	state = _state()
	_press(state, int(state.undo))
	assert(hero.location == origin)
	g.damage_hero(hero,1)
	g.process()
	state = _state()
	assert(state.page == "discard" and state.hand.size() == hero.hand.size())
	var discarded: HeroCard = hero.hand[0]
	_press(state, int(state.hand[0].cmd))
	assert(not hero.hand.has(discarded))
	var chosen := []
	g.ask("Ort", [{"label":"A","value":2},{"label":"B","value":3}], chosen.append, hero, "location")
	g.changed.emit()
	state = _state()
	assert(state.page == "choice" and state.options[1].at == 3)
	_press(state, int(state.options[1].cmd))
	assert(chosen == [3])
	g.waiting = true
	g.changed.emit()
	state = _state()
	assert(state.page == "wait" and not view.choose(int(state.rev), 0))
	main.playback.villain_turn = true
	g.changed.emit()
	state = _state()
	assert(state.skip >= 0 and state.actions.is_empty())
	_press(state, int(state.skip))
	assert(main.playback.skipping and g.waiting)
	g.waiting = false
	main.queue_free()
	await process_frame
	assert(_state().page == "loading")
	print("TV_CONTROLLER_OK")
	quit()
