extends "res://tests/wip_scene.gd"
## WIP "Protokoll zum Mitlesen": the lines of the rules become turns with short sentences.
## The lines themselves stay untouched, no line gets lost in whole matches, and the view shows
## the newest turn on top, also after an undo.

const Bot := preload("res://tests/bot.gd")
const MATCHES := [["ultron", ["iron_man", "black_widow"], 77], ["magneto", ["captain_america", "hulk", "wasp"], 78],
	["red_skull", ["iron_man", "hulk"], 79]]


func run() -> void:
	root.size = Vector2i(1600, 900)
	_check_sentences()
	_check_matches()
	await _start()
	hud.banner.finish()
	await process_frame
	# LogGlass has its own test (glass_hud_test); here the list with whole sentences.
	WipSettings.set_enabled(WipSettings.GLASS_HUD, false)
	await _check_view()
	await _stop()
	print("MATCH_LOG_OK")
	quit()


func _texts(lines: Array) -> Array:
	return MatchLog.sections(lines).back().entries.map(func(entry: MatchLog.Entry) -> String: return entry.text)


func _check_sentences() -> void:
	var head := "[color=#52caff][b]Zug von Iron Man[/b][/color]"
	var paid := "  1 × Angriff (Joker)"
	var beaten := "  Handlanger in Stark Labs besiegt."
	assert(_texts([head, paid, beaten]) == ["Iron Man besiegt einen Handlanger in Stark Labs."])
	assert(_texts([head, paid, beaten, paid, beaten]) == ["Iron Man besiegt zwei Handlanger in Stark Labs."])
	assert(_texts([head, "  Zivilist in Hala gerettet."]) == ["Iron Man rettet einen Zivilisten in Hala."])
	assert(_texts([head, "  Iron Man bewegt sich nach Hala (Joker) (Joker)."]) == ["Iron Man geht nach Hala."])
	assert(_texts([head, "  Angriff auf \"Blob\" (LP 3/4).", "  Angriff auf \"Blob\" (LP 2/4)."]) \
		== ["Iron Man trifft „Blob“ zweimal. Noch 2 von 4 Leben."])
	assert(_texts([head, "  Heldentat (Joker) auf \"Ultron Virus\" (Heldentat 2/3)."]) == ["Heldentat auf „Ultron Virus“. 2 von 3."])
	assert(_texts([head, "  Iron Man zieht 1 Karte(n).", "  Iron Man zieht 2 Karte(n)."]) \
		== ["Iron Man zieht 1 Karte.", "Iron Man zieht 2 Karten."])
	var played := MatchLog.sections([head, "  Iron Man spielt \"Angriff + Angriff\" (Angriff + Angriff) + Symbole von \"Aufladen\" (Heldentat)."])
	assert(played[0].entries[0].text == "Iron Man spielt eine Karte." and played[0].entries[0].symbols == [Sym.ATTACK, Sym.ATTACK, Sym.HEROIC])
	var villain := MatchLog.sections(["[color=#ff8a80][b]Schurkenzug:[/b] Ultron spielt \"Encephalo-Ray\".[/color]",
		"  +1 Handlanger in Hala.", "  +1 Handlanger in Hala.", "  Überlauf in Hala → Asgard.",
		"  [color=#ffd54f][b]BAM![/b][/color] Jeder Held erleidet 1 Schaden."])
	assert(villain.size() == 1 and villain[0].kind == "villain" and villain[0].actor == "Ultron" and villain[0].number == 1)
	assert(villain[0].entries.map(func(e: MatchLog.Entry) -> String: return e.text) == ["Ultron spielt „Encephalo-Ray“.",
		"Zwei Handlanger erscheinen in Hala.", "Hala ist voll. Es geht weiter nach Asgard.", "BAM! Jeder Held erleidet 1 Schaden."])
	assert(villain[0].entries.back().tone == "bam")
	# What it does not know stays readable.
	assert(_texts([head, "  Etwas ganz Neues \"passiert\"."]) == ["Etwas ganz Neues „passiert“."])


## Whole matches: every turn of the log is a turn here, nothing technical is left.
func _check_matches() -> void:
	var db := ContentDB.new()
	db.load_all()
	for setup: Array in MATCHES:
		db.scenario.villain = setup[0]
		db.scenario.heroes = setup[1]
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var game := GameController.new()
		game.setup(db, setup[2])
		for step in 300:
			if game.game_over:
				break
			if not game.pending.is_empty():
				game.resolve_choice(rng.randi() % game.pending.options.size())
			else:
				game.perform(Bot.choose(game, game.get_actions(), rng))
		var before := game.log_lines.duplicate()
		var sections := MatchLog.sections(game.log_lines)
		assert(before == game.log_lines)
		var turns := game.log_lines.filter(func(line: String) -> bool: return "Zug von " in line or "Schurkenzug:" in line).size()
		assert(sections.filter(func(s: MatchLog.Section) -> bool: return s.number > 0).size() == turns, setup[0])
		for section in sections:
			for entry in section.entries:
				assert(not entry.text.is_empty() and entry.amount > 0)
				for rest: String in ["[", "(e)", "(n)", "\"", "(Joker)", "erhaelt"]:
					assert(not rest in entry.text, entry.text)


func _title(index: int) -> String:
	return hud.log_view._list.get_child(index).get_child(0).get_children().filter(
		func(n: Node) -> bool: return n is Label).front().text


func _check_view() -> void:
	assert(hud.log_view._list.get_child_count() == 0)
	hud._summary.button_pressed = true
	await process_frame
	var view := hud.log_view
	assert(view.visible and not hud._log.visible)
	var hero := g.active_hero()
	assert(_title(0) == hero.name.to_upper())
	var oldest := view._list.get_child(-1)
	var turns := view._list.get_child_count()
	_play_card(0)
	await _settle()
	await process_frame
	# Only the running turn is built anew.
	assert(view._list.get_child_count() == turns and is_same(view._list.get_child(-1), oldest))
	assert(view._list.get_child(0).get_child_count() > 2)
	var size_before: int = view._list.get_child(0).get_child_count()
	if TurnUndo.can_undo(g):
		hud.undo_last()
		await process_frame
		assert(view._list.get_child(0).get_child_count() < size_before and _title(0) == hero.name.to_upper())
		_play_card(0)
		await _settle()
	WipSettings.set_enabled(WipSettings.END_WARNING, false)
	# The buttons find their place a little after the refresh.
	await create_timer(0.2).timeout
	_click(_end_button().get_global_rect().get_center())
	await _settle()
	await process_frame
	assert(view._list.get_child_count() > turns and _title(0) != hero.name.to_upper() or g.heroes.size() == 1)
	WipSettings.set_enabled(WipSettings.READABLE_LOG, false)
	hud.refresh()
	assert(hud._log.visible and not view.visible and hud._log.text == "\n".join(g.log_lines))
	WipSettings.set_enabled(WipSettings.READABLE_LOG, true)
	hud.refresh()
	assert(view.visible and not hud._log.visible)
