extends RefCounted
## A projection of the current menu or match. Every enabled control gets a
## server-side Callable valid only until the next revision. Never deserialize
## rules, costs, card ids, filenames or target dictionaries from the phone.
const Media := preload("res://scripts/tv/media.gd")
const EndTurnGuard := preload("res://scripts/view/end_turn_guard.gd")
const Selection := preload("res://scripts/view/hero_selection.gd")
const CampaignMenu := preload("res://scripts/view/gauntlet_menu.gd")

var media := Media.new()
var selection: Selection
var hud: Hud
var playback: BoardPlayback
var revision := 1
## True while a paired phone steers the match. One player then plays every hero,
## so a new hero's turn banner does not wait for a click at the PC.
var remote := false:
	set(value):
		remote = value
		_hand_over()
var _choices: Array[Callable] = []
var _body := PackedByteArray()
var _blocked := false


func attach(menu: Selection, display: Hud, stage: BoardPlayback = null) -> void:
	if is_instance_valid(selection) and selection.roster_changed.is_connected(invalidate):
		selection.roster_changed.disconnect(invalidate)
	if is_instance_valid(hud) and hud.game.changed.is_connected(invalidate):
		hud.game.changed.disconnect(invalidate)
	selection = menu
	hud = display
	playback = stage
	if menu:
		menu.roster_changed.connect(invalidate)
	if display:
		display.game.changed.connect(invalidate)
	_hand_over()
	invalidate()


func _hand_over() -> void:
	if is_instance_valid(hud):
		hud.banner.hand_over = not remote
		if remote:
			hud.banner.release()


func invalidate() -> void:
	revision += 1
	_choices.clear()
	_body.clear()
	media.begin()


func check_dialog() -> void:
	var blocked := false
	var parent: CanvasLayer = selection if is_instance_valid(selection) else hud
	if is_instance_valid(parent):
		for child in parent.get_children():
			if (child is Window or child is CampaignMenu) and child.visible:
				blocked = true
				break
		if is_instance_valid(selection) and is_instance_valid(selection._gallery):
			blocked = true
	if blocked != _blocked:
		_blocked = blocked
		invalidate()


func body() -> PackedByteArray:
	if _body.is_empty():
		var state := {"page":"loading"}
		if _blocked:
			state.page = "paused"
		elif is_instance_valid(selection):
			if not selection._launching:
				state = _roster()
		elif is_instance_valid(hud):
			state = _match(hud.game)
		state.rev = revision
		_body = JSON.stringify(state).to_utf8_buffer()
	return _body


func choose(expected: int, index: int) -> bool:
	check_dialog()
	if revision != expected or index < 0 or index >= _choices.size():
		return false
	var apply := _choices[index]
	if not apply.is_valid() or (is_instance_valid(selection) and selection._launching):
		return false
	invalidate()
	# A choice on the phone means the players are picking: leave the main menu.
	if is_instance_valid(selection) and selection.has_node("MainMenu") and selection.get_node("MainMenu").visible:
		selection.enter_mode("play")
		selection.get_node("MainMenu").hide()
	apply.call()
	return true


func _offer(action: Callable) -> int:
	_choices.append(action)
	return _choices.size()-1


func _roster() -> Dictionary:
	var s := selection
	var villains := s._choosing_foe
	var db := s._db
	var actors := db.villains if villains else db.heroes
	var kind := "villain" if villains else "hero"
	var state := {"page":"foes" if villains else "heroes", "items":[], "team":[], "size":s._count,
		"sizes":[], "next":-1, "random":-1, "back":-1, "selected":s._villain}
	for id: String in s._selected:
		state.team.append({"name":db.heroes[id].name, "image":media.portrait(id),
			"cmd":-1 if villains else _offer(s._toggle.bind(id))})
	for id: String in s._catalog.sorted_ids(actors, kind, "", "", "", false, 0):
		if not villains and id in s._hidden_heroes:
			continue
		var actor: Dictionary = actors[id]
		var item := {"name":actor.name, "id":id, "image":media.portrait(id),
			"alias":actor.get("aliases", []),
			"favorite":s._catalog.is_favorite(kind, id), "order":s._selected.find(id)+1, "cmd":-1}
		if villains:
			item.cmd = _offer(s._choose_villain.bind(id))
		elif item.order > 0 or s._selected.size() < s._count:
			item.cmd = _offer(s._toggle.bind(id))
		state.items.append(item)
	if villains:
		# A mode selected on the PC need not be a standalone villain in the grid.
		var foe: Dictionary = db.villains[s._villain]
		state.info = {"name":foe.name, "image":media.portrait(s._villain), "health":s._foe_health.text,
			"text":foe.description, "bam":foe.bam.text}
		var mode := s._foe_page.get_node_or_null("SinisterSix") as Button
		if mode and not mode.disabled:
			state.mode = {"name":mode.text, "cmd":_offer(mode.emit_signal.bind("pressed"))}
		state.back = _offer(s._show_hero_page)
		if not s._play.disabled:
			state.next = _offer(s._launch)
	else:
		for count in [2,3,4]:
			state.sizes.append(_offer(_team_size.bind(count)))
		if not s._next.disabled:
			state.next = _offer(s._show_foe_page)
		if not s._random.disabled:
			state.random = _offer(s._choose_random)
	return state


func _team_size(count: int) -> void:
	selection._sizes[count].button_pressed = true
	selection._set_count(count)


func _back() -> void:
	hud.emit_signal.call_deferred("menu_requested")


func _match(g: GameController) -> Dictionary:
	var hero := g.active_hero()
	var villain := g.villain
	var result := {"page":"wait", "foe":{"name":villain.name, "image":media.portrait(villain.id),
		"hp":villain.health, "plans":villain.deck.size(), "six":g.six != null, "immortal":villain.invulnerable},
		"locations":[], "missions":[], "hand":[], "actions":[], "options":[], "symbols":{},
		"prompt":"", "undo":-1, "end":-1, "local":-1, "warning":"", "log":[],
		"villainTurn":g.phase == GameController.Phase.VILLAIN}
	if not g.score.is_empty():
		result.points = g.points()
		result.rank = g.score_rank()
	for line: String in g.log_lines.slice(maxi(0, g.log_lines.size()-6)):
		result.log.append(line.strip_edges())
	for loc: LocationState in g.locations:
		result.locations.append(_place(g, loc))
	for mission: Dictionary in g.missions:
		result.missions.append({"name":mission.name, "symbol":mission.counter,
			"done":mission.progress, "total":mission.slots})
	if g.six:
		for member: SixEncounter.Member in g.six.members.values():
			result.missions.append({"name":member.name,"symbol":"threat","done":member.covered.count(true),"total":3})
	if g.game_over and not g.waiting:
		result.page = "end"
		result.won = g.won
		result.prompt = g.game_over_reason
		result.back = _offer(_back)
		return result
	if g.waiting or g.locked():
		if g.waiting and is_instance_valid(playback) and playback.can_skip() and g.pending.is_empty():
			result.skip = _offer(playback.skip_step)
		return result
	if g.pending.get("chooser") is HeroState:
		hero = g.pending.chooser
	if hero:
		result.hero = {"name":hero.name, "image":media.portrait(hero.id), "deck":hero.deck.size(),
			"hand":hero.hand.size(), "location":hero.location, "color":"#" + hero.color.to_html(false), "warm":hero.warm_frame}
	if not g.pending.is_empty():
		_decision(g, hero, result)
	elif hero and g.phase in [GameController.Phase.HERO_PLAY, GameController.Phase.HERO_ACTIONS]:
		result.page = "hand" if g.phase == GameController.Phase.HERO_PLAY else "board"
		for card: HeroCard in hero.hand:
			result.hand.append(_card(card))
		_actions(g, hero, result)
	return result


func _place(g: GameController, loc: LocationState) -> Dictionary:
	var tile := {"name":loc.name, "image":media.location(loc), "people":[], "threat":"",
		"detail":loc.end_of_turn_text, "progress":"", "civilian":loc.count(Sym.CIVILIAN),
		"thug":loc.count(Sym.THUG), "crisis":int(g.crisis_tokens.get(loc, 0)), "slots":loc.slots}
	if g.chaos.at(g, loc.index):
		tile.chaos = true
	if loc.has_active_threat():
		tile.threat = loc.threat.name
		tile.detail = loc.threat.trigger_text() + " · " + loc.threat.text
		tile.progress = loc.threat.progress_text()
	elif loc.hidden_threat != null:
		tile.threat = "Verdeckte Gefahr"
		tile.detail = ""
	for h: HeroState in g.heroes_at(loc.index):
		tile.people.append({"name":h.name, "image":media.portrait(h.id), "foe":false, "ko":h.ko})
	if g.six:
		for m: SixEncounter.Member in g.six.at(loc.index):
			tile.people.append({"name":m.name, "image":media.portrait(m.id), "foe":true, "hp":m.health})
	elif g.villain_at(loc.index):
		tile.people.append({"name":g.villain.name, "image":media.portrait(g.villain.id), "foe":true, "hp":g.villain.health})
	return tile


func _card(card: HeroCard) -> Dictionary:
	return {"name":card.name, "image":media.front(card), "symbols":card.symbols, "text":card.special_text, "cmd":-1}


func _decision(g: GameController, hero: HeroState, result: Dictionary) -> void:
	var p := g.pending
	result.prompt = p.prompt
	result.page = "choice"
	var use_cards: bool = p.kind in ["hand", "discard"] and hero != null and p.options.all(
		func(o: Dictionary) -> bool: return o.has("card_index") and int(o.card_index) >= 0 and int(o.card_index) < hero.hand.size())
	if use_cards:
		result.page = p.kind
		result.picking = true
		if p.kind == "discard":
			var outlook := HeroDamage.discard_outlook(g)
			result.danger = outlook.get("knock_out", false)
			result.step = "%d / %d" % [outlook.get("step", 1), outlook.get("steps", 1)]
	for i in p.options.size():
		var option: Dictionary = p.options[i]
		if use_cards:
			var card := _card(hero.hand[option.card_index])
			card.cmd = _offer(hud._discard_index.bind(int(option.card_index)))
			result.hand.append(card)
		else:
			var at := -1
			if p.kind == "location" and option.value is int:
				at = int(option.value)
			elif option.value is Dictionary and option.value.has("location") and option.value.location is int:
				at = int(option.value.location)
			result.options.append({"name":option.label, "details":option.get("details", ""),
				"at":at, "cmd":_offer(hud.choose_option.bind(i))})


func _actions(g: GameController, hero: HeroState, result: Dictionary) -> void:
	if TurnUndo.can_undo(g):
		result.undo = _offer(hud.undo_last)
	if result.page == "board":
		for sym in Sym.ALL:
			result.symbols[sym] = {"left":g.remaining(sym), "spent":int(g.turn.spent.get(sym,0))}
		if WipSettings.enabled(WipSettings.END_WARNING):
			var left := TargetHints.unused(g)
			if not left.is_empty():
				result.warning = EndTurnGuard.message(g, left)
		var played: HeroCard = g.turn.card
		if played.has_special() and not g.turn.get("entry", {}).get("facedown", false):
			result.symbols.special = {"left":int(not g.turn.special_used), "spent":int(g.turn.special_used)}
			result.special = played.special_text
			result.reason = g.special_unavailable_reason()
	for action: Dictionary in g.get_actions():
		match action.kind:
			"play":
				var card: Dictionary = result.hand[action.index]
				card.cmd = _offer(hud._play_index.bind(action.index))
				var preview := PlayPreview.preview(g, action.index)
				card.shared = preview.get("shared", [])
				card.down = preview.get("facedown", false)
				card.minus = preview.get("ignore_one", false)
			"end_turn":
				if action.use_location:
					result.local = _offer(g.perform.bind(action))
					result.localText = action.label
				else:
					result.end = _offer(g.perform.bind(action))
			_:
				var symbol := ActionArt.action_symbol(action)
				var target := int(action.get("to", action.get("location", hero.location)))
				if action.kind in ["special","journalist","remote_action","power_up"] or g.effects.is_extra_action(action.kind):
					target = -1
				var item := {"name":action.label, "kind":action.kind, "symbol":symbol, "at":target,
					"cost":action.get("cost",1), "cmd":_offer(g.perform.bind(action)), "wild":-1}
				if symbol in Sym.ACTIONS and g.remaining(Sym.WILD) > 0:
					var wild := action.duplicate()
					wild.use_wild = true
					item.wild = _offer(g.perform.bind(wild))
				result.actions.append(item)
