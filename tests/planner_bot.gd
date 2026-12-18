extends RefCounted
## Stronger test bot for balance measurements (tests/balance_report.gd). tests/bot.gd
## stays as it is: the replay digests depend on it.
##
## Card choice looks ahead: each card in hand is played on the real table, the turn is
## played out with the greedy action rule below, the end position is scored with
## value(), and StateSnapshot puts the table back. Actions then follow the same greedy
## rule, so the real turn repeats the best plan; choices are tried the same way. The look-ahead stops at
## the end of the turn: villain cards stay unknown. Specials that draw inside the turn
## are seen in advance, a small edge a human player does not have.

const LOOKAHEAD_STEPS := 16
const WIN := 100000.0
## The last idle table per match, for choose_option().
static var _points := {}
## What a location's end-of-turn effect is worth when the turn ends on it.
const END_BONUS := 4.0
## Worth of one fulfilled mission in value().
const MISSION := 150.0


static func choose(game: GameController, actions: Array, _rng: RandomNumberGenerator) -> Dictionary:
	var action: Dictionary
	if actions[0].kind == "play":
		action = _best_card(game, actions) if actions.size() > 1 else actions[0]
	else:
		action = _best_action(game, actions)
	# The idle table before this action, for choices it may lead to.
	_points[game.get_instance_id()] = ChoicePoint.mark(game)
	return action


## Each action is tried and the turn played out greedily; ending the turn is scored as
## the table now (its villain turn is not looked at).
static func _best_action(game: GameController, actions: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_value := -INF
	var tried := {}
	for a: Dictionary in actions:
		var v := 0.0
		if a.kind == "end_turn":
			v = value(game) + (END_BONUS if a.use_location else 0.0)
		else:
			var key := str(a.kind) + str(a.get("to", "")) + str(a.get("symbol", "")) + str(a.get("slot", ""))
			if tried.has(key):
				continue
			tried[key] = true
			v = _try(game, a)
		if v > best_value:
			best_value = v
			best = a
	return best


## The value after `a` and a greedy rest of the turn; the table is put back.
static func _try(game: GameController, a: Dictionary) -> float:
	var snapshot := StateSnapshot.capture(game)
	game.perform(a)
	_play_out(game)
	var v := value(game)
	snapshot.restore(game)
	# The step queue is not part of a snapshot; it is empty between actions.
	game._queue.clear()
	game._staging.clear()
	return v


## Choice prompts: every option is tried on a table rebuilt from the last idle moment
## (ChoicePoint, marked by choose()), played out like a card, and the best kept. The
## table is rebuilt once more for the real answer. Without a mark: at random.
static func choose_option(game: GameController, rng: RandomNumberGenerator) -> int:
	var options: Array = game.pending.get("options", [])
	var point: ChoicePoint = _points.get(game.get_instance_id())
	if options.size() < 2 or point == null:
		return rng.randi_range(0, maxi(0, options.size() - 1))
	var moves := point.moves_since(game)
	var best := 0
	var best_value := -INF
	for i in options.size():
		point.rebuild(game, moves)
		game.resolve_choice(i)
		_play_out(game)
		var v := value(game)
		if v > best_value:
			best_value = v
			best = i
	point.rebuild(game, moves)
	return best


## Drops the mark of a finished match.
static func forget(game: GameController) -> void:
	_points.erase(game.get_instance_id())


static func _best_card(game: GameController, actions: Array) -> Dictionary:
	var best: Dictionary = actions[0]
	var best_value := -INF
	var tried := {}
	for a: Dictionary in actions:
		var card: HeroCard = game.active_hero().hand[a.index]
		var key := "%s|%s|%s" % [card.name, card.symbols, card.special_text]
		if tried.has(key):
			continue
		tried[key] = true
		var v := _try(game, a)
		if v > best_value:
			best_value = v
			best = a
	return best


## Spends the turn with greedy() and quick choices, without ending it.
static func _play_out(game: GameController) -> void:
	for step in LOOKAHEAD_STEPS:
		if game.game_over or game.waiting:
			return
		if not game.pending.is_empty():
			game.resolve_choice(0)
			continue
		var actions := game.get_actions()
		if actions.is_empty():
			return
		var a := greedy(game, actions)
		if a.kind == "end_turn":
			return
		game.perform(a)


## The action with the best fixed score: villain damage, then crisis, hostages and
## threats, then the thugs and civilians a mission still needs, then a move that lets
## the remaining symbols act, then the end of the turn.
static func greedy(game: GameController, actions: Array) -> Dictionary:
	var best: Dictionary = actions[0]
	var best_score := -INF
	for a: Dictionary in actions:
		var score := _score(game, a)
		if score > best_score:
			best_score = score
			best = a
	return best


static func _score(game: GameController, a: Dictionary) -> float:
	match str(a.kind):
		"attack_villain", "heroic_hit", "six_attack":
			return 200.0
		"clear_crisis":
			return 120.0
		"free_hostage":
			return 110.0
		"threat":
			return 95.0
		"reveal_threat":
			return 85.0
		"attack_thug":
			return 70.0 + (20.0 if _mission_open(game, Sym.THUG) else 0.0)
		"rescue":
			return 70.0 + (20.0 if _mission_open(game, Sym.CIVILIAN) else 0.0)
		"special":
			return 60.0
		"remote_action", "journalist":
			return 50.0
		"marksman_convert":
			return 15.0
		"move":
			return _move_score(game, a)
		"end_turn":
			return 6.0 if a.use_location else 4.0
	return 30.0


static func _mission_open(game: GameController, counter: String) -> bool:
	for m: Dictionary in game.missions:
		if str(m.get("counter", "")) == counter and not m.get("complete", false):
			return true
	return false


## What the symbols left after the move can do at the target, compared with here,
## plus a small pull towards busy places for the next turn.
static func _move_score(game: GameController, a: Dictionary) -> float:
	var hero := game.active_hero()
	var cost := maxi(1, int(a.get("cost", 1)))
	var moves := game.remaining(Sym.MOVE)
	var wild_after := game.remaining(Sym.WILD) - maxi(0, cost - moves)
	if wild_after < 0:
		return -1.0
	var here := _reach_value(game, game.locations[hero.location], wild_after + maxi(0, cost - moves))
	var there := _reach_value(game, game.locations[a.to], wild_after)
	var gain := there - here
	if gain > 0.0:
		return 20.0 + gain
	return _position(game, game.locations[a.to]) - _position(game, game.locations[hero.location])


## Score of the actions the hero's attacks, heroics and wilds could take at `loc`.
static func _reach_value(game: GameController, loc: LocationState, wild: int) -> float:
	var attacks := game.remaining(Sym.ATTACK)
	var heroics := game.remaining(Sym.HEROIC)
	var thugs := loc.tokens.count(Sym.THUG)
	var civilians := loc.tokens.count(Sym.CIVILIAN)
	var v := 0.0
	if game.can_damage_villain() and game.villain.location == loc.index and attacks + wild > 0:
		v += 200.0
	if loc.has_active_threat():
		v += 40.0 if attacks + heroics + wild > 0 else 0.0
	var hit := mini(thugs, attacks + wild)
	wild -= maxi(0, hit - attacks)
	v += hit * (35.0 if _mission_open(game, Sym.THUG) else 15.0)
	var saved := mini(civilians, heroics + maxi(0, wild))
	v += saved * (35.0 if _mission_open(game, Sym.CIVILIAN) else 15.0)
	return v


## Where to stand at the end of the turn: near work, away from a villain that
## cannot be hurt yet.
static func _position(game: GameController, loc: LocationState) -> float:
	var v := loc.tokens.size() * 0.5 + (1.5 if loc.has_active_threat() else 0.0)
	if game.villain.location == loc.index:
		v += 2.0 if game.can_damage_villain() else -1.0
	return v


## How good the table is for the heroes. Missions and villain damage count most,
## crisis, threats, crowded locations and short hands count against them.
static func value(game: GameController) -> float:
	if game.game_over:
		return WIN if game.won else -WIN
	var v := 0.0
	# Convex in progress: finishing one mission beats spreading over all three.
	for m: Dictionary in game.missions:
		var share := float(m.get("progress", 0)) / maxf(1.0, float(m.get("slots", 1)))
		v += MISSION if m.get("complete", false) else MISSION * pow(share, 1.5)
		if str(m.get("counter", "")) == "threat" and not m.get("complete", false):
			v += _threat_progress(game) * MISSION / maxf(1.0, float(m.get("slots", 1))) * 0.6
	if game.can_damage_villain():
		v += 150.0 + float(game.villain.max_health - game.villain.health) * 60.0
		# Heroes close to the villain can hit it next turn.
		var n := game.locations.size()
		for hero: HeroState in game.heroes:
			if not hero.ko and game.villain.in_play:
				var d := absi(hero.location - game.villain.location)
				v -= mini(d, n - d) * 8.0
	v -= game.crisis_tokens.size() * 30.0
	for loc: LocationState in game.locations:
		v -= loc.tokens.count(Sym.THUG) * 3.0 + loc.tokens.count(Sym.CIVILIAN) * 2.0
		if loc.has_active_threat():
			v -= 12.0
		if loc.free_slots() <= 1:
			v -= 6.0
	for hero: HeroState in game.heroes:
		v += mini(hero.hand.size(), 4) * 5.0
		if hero.ko:
			v -= 40.0
	return v


## Sum over active threats of the share of their symbols already placed.
static func _threat_progress(game: GameController) -> float:
	var total := 0.0
	for loc: LocationState in game.locations:
		if not loc.has_active_threat():
			continue
		var need := 0
		var done := 0
		for symbol: String in loc.threat.requirements:
			need += int(loc.threat.requirements[symbol])
			done += int(loc.threat.progress.get(symbol, 0))
		total += float(done) / maxf(1.0, float(need))
	return total
