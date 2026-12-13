extends SceneTree
## Headless-Test: spielt viele Partien mit zufaelligen Entscheidungen durch.
## Aufruf: godot --headless --script res://tests/sim_test.gd

const GAMES := 200
const MAX_STEPS := 3000


func _init() -> void:
	var db := ContentDB.new()
	db.load_all()
	# Optional einen anderen Schurken mit demselben Satz von 200 Seeds prüfen.
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		db.scenario.villain = args[0]
	assert(db.heroes.size() >= 2, "Helden fehlen")
	assert(db.villains.has(db.scenario.villain), "Schurke fehlt")
	for hid in db.heroes:
		var count := 0
		for e in db.heroes[hid]["deck"]:
			count += int(e.get("count", 1))
		assert(count == 12, "%s hat %d statt 12 Karten" % [hid, count])

	var wins := 0
	var reasons := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var total_turns := 0
	var overflow := 0
	var bam_empty := 0
	var missions_done := 0
	for g in GAMES:
		var game := GameController.new()
		game.setup(db, g + 1)
		var steps := 0
		while not game.game_over and steps < MAX_STEPS:
			steps += 1
			if not game.pending.is_empty():
				game.resolve_choice(rng.randi_range(0, game.pending["options"].size() - 1))
				continue
			var actions := game.get_actions()
			assert(not actions.is_empty(), "Keine Aktionen verfuegbar (Partie %d)" % g)
			game.perform(_greedy(game, actions, rng))
		assert(game.game_over, "Partie %d endet nicht (Schritte: %d)" % [g, steps])
		total_turns += game.storyline.size()
		if game.won:
			wins += 1
		var key := game.game_over_reason.split(" ")[0] + "..." + game.game_over_reason.right(30)
		reasons[key] = reasons.get(key, 0) + 1
		_check_invariants(game)
		for line in game.log_lines:
			if "Überlauf" in line or "Ueberlauf" in line: overflow += 1
			if "Kein Held betroffen" in line: bam_empty += 1
			if line.begins_with("[color=#81c784][b]Mission"): missions_done += 1

	print("Partien: %d, Siege (Bot): %d, mittlere Storyline-Laenge: %.1f" % [GAMES, wins, float(total_turns) / GAMES])
	print("  pro Partie: Ueberlauf %.1f, BAM ohne Held %.1f, Missionen %.2f" % [float(overflow) / GAMES, float(bam_empty) / GAMES, float(missions_done) / GAMES])
	for r in reasons:
		print("  ", reasons[r], "x ", r)
	print("SIM_TEST_OK")
	quit(0)


## Einfacher Bot: bevorzugt Schurke > Bedrohung > Handlanger/Zivilisten > Spezial > sinnvolle Bewegung.
func _greedy(game: GameController, actions: Array, rng: RandomNumberGenerator) -> Dictionary:
	var best: Dictionary = actions[0]
	var best_score := -1000.0
	for a in actions:
		var score := rng.randf()
		match a["kind"]:
			"play":
				var c: HeroCard = game.active_hero().hand[a["index"]]
				score += c.symbols.size() * 2 + (1 if c.has_special() else 0)
			"attack_villain":
				score += 100
			"clear_crisis":
				score += 80
			"threat":
				score += 60
			"attack_thug", "rescue":
				score += 50
			"special":
				score += 40
			"move":
				var l: LocationState = game.locations[a["to"]]
				score += 10 + l.tokens.size() * 3 + (8 if l.has_active_threat() else 0)
				if game.can_damage_villain():
					var n := game.locations.size()
					var d_now: int = absi(game.active_hero().location - game.villain.location)
					var d_new: int = absi(int(a["to"]) - game.villain.location)
					d_now = mini(d_now, n - d_now)
					d_new = mini(d_new, n - d_new)
					if d_new < d_now:
						score += 70
			"end_turn":
				score += 5 if a["use_location"] else 0
		if score > best_score:
			best_score = score
			best = a
	return best


func _check_invariants(game: GameController) -> void:
	for loc in game.locations:
		assert(loc.tokens.size() <= loc.slots, "Ort ueberfuellt")
	for h in game.heroes:
		var total: int = h.hand.size() + h.deck.size()
		for e in game.storyline:
			if e["type"] == "hero" and e["hero"] == h:
				total += 1
		assert(total == 12, "%s: Kartenanzahl inkonsistent (%d)" % [h.name, total])
