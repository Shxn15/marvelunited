class_name Rehearsal
extends RefCounted
## Training room, "Dev Tools": brings one window or one event of the game onto the table at
## once. start() remembers the whole match (StateSnapshot) and sets the table up for it,
## run() asks the real question or plays the real effect, finish() puts everything back exactly
## as it was, with journal and log. So a rehearsal is never saved, replayed or taken back.
## The view plays it (scripts/view/training/dev_stage.gd); nothing here knows about it.

## What can be rehearsed, in the order of the page: questions for the player and events.
const CHOICES := ["location", "hero", "question", "token", "threat", "enemy", "crisis", "discard",
	"swap", "prevent", "end_turn"]
const EVENTS := ["hero_banner", "villain_banner", "plan", "bam", "overflow", "knock_out", "mission",
	"final_blow", "win", "loss"]
## These meet the heroes in the villain's turn, never in their own.
const HOSTILE := ["crisis", "discard", "prevent", "villain_banner", "bam", "overflow", "knock_out"]
const Places := preload("res://scripts/core/expansion_location_effects.gd")
const Solo := preload("res://scripts/core/solo_mode.gd")

var kind := ""
var _snapshot: StateSnapshot
var _undo: Array = []


## Why this cannot be shown in this match; empty when it can.
static func blocked(g: GameController, what: String) -> String:
	var villain_here := g.villain.in_play and not g.six
	match what:
		"hero", "crisis":
			if _standing(g).size() < 2:
				return "Dafür müssen zwei Helden stehen."
		"threat":
			if Places._threats(g).size() < 2:
				return "Dafür müssen zwei Bedrohungen offen liegen."
		"swap":
			if g.active_hero().deck.size() < 2:
				return "Dafür braucht der Held am Zug zwei Karten im Deck."
		"villain_banner", "plan":
			if g.hunting():
				return "Solange nur die Sentinels jagen, hat der Schurke keinen Zug."
		"bam":
			if not villain_here:
				return "Dafür muss der Schurke auf dem Tisch stehen."
		"final_blow":
			if not villain_here:
				return "Dafür muss ein einzelner Schurke auf dem Tisch stehen."
		"mission":
			if g.missions.is_empty():
				return "Gegen diesen Schurken gibt es keine Missionen."
	return ""


## Remembers the match and lays out what the rehearsal needs; null if it is not possible now.
static func start(g: GameController, what: String) -> Rehearsal:
	if not g.training_mode() or g.is_busy() or what not in CHOICES + EVENTS or not blocked(g, what).is_empty():
		return null
	g.interrupted.emit()
	var made := Rehearsal.new()
	made.kind = what
	made._undo = g.undo_stack
	g.undo_stack = []
	made._snapshot = StateSnapshot.capture(g)
	g._exec_step(_prepare.bind(g, what))
	g.process()
	return made


## Asks the question or plays the event on the table start() has laid out.
func run(g: GameController) -> void:
	g._exec_step(_play.bind(g, kind))
	g.process()


## Nothing may follow what is shown right now: a question goes, waiting steps are dropped, and
## it is nobody's turn.
static func halt(g: GameController) -> void:
	g.phase = GameController.Phase.VILLAIN
	g.pending = {}
	g._queue.clear()
	g._staging.clear()
	g._placement_cues.clear()
	g._collecting_placements = false
	g._clear_rapid_attacks()


## The match goes on where it was before start().
func finish(g: GameController) -> void:
	g.interrupted.emit()
	halt(g)
	g.waiting = false
	g.flow_open = false
	_snapshot.restore(g)
	g.undo_stack = _undo
	g.changed.emit()


static func _standing(g: GameController) -> Array:
	return g.heroes.filter(func(h: HeroState) -> bool: return not h.ko and not h.eliminated)


static func _hero_options(g: GameController) -> Array:
	return _standing(g).map(func(h: HeroState) -> Dictionary: return {"label": h.name, "value": h})


## A free slot at `loc`: the last marker leaves a full row.
static func _make_room(loc: LocationState) -> void:
	while loc.free_slots() <= 0 and not loc.tokens.is_empty():
		loc.remove_token(loc.tokens.back())


static func _need(loc: LocationState, token: String) -> void:
	if loc.count(token) == 0:
		_make_room(loc)
		loc.add_token(token)


static func _need_cards(h: HeroState, count: int) -> void:
	h.draw_cards(maxi(0, count - h.hand.size()))


static func _open_mission(g: GameController) -> Dictionary:
	for m: Dictionary in g.missions:
		if not m.complete and not g.has_threat_rule("block_" + str(m.counter)):
			return m
	return g.missions[0]


## For villains who cannot be hit yet: the thugs anywhere.
static func _thugs(g: GameController) -> Array:
	var result := []
	for loc: LocationState in g.locations:
		if loc.count(Sym.THUG) > 0:
			result.append({"label": loc.name + " · Handlanger", "value": loc.index, "location": loc.index, "target": Sym.THUG})
	return result


static func _overflow_piece(g: GameController) -> String:
	return Sym.THUG if g.villain.overflow_only.is_empty() else g.villain.overflow_only


static func _prepare(g: GameController, what: String) -> void:
	var hero := g.active_hero()
	var here: LocationState = g.locations[hero.location]
	var next: LocationState = g.locations[(hero.location + 1) % g.locations.size()]
	var opposite: LocationState = g.locations[(hero.location + 3) % g.locations.size()]
	match what:
		"location":
			_make_room(next)
			_make_room(opposite)
		"token":
			_make_room(next)
			_make_room(opposite)
			_need(here, Sym.CIVILIAN)
			if here.count(Sym.THUG) == 0:
				if here.free_slots() <= 0 and here.count(Sym.CIVILIAN) > 1:
					here.remove_token(Sym.CIVILIAN)
				here.add_token(Sym.THUG)
		"enemy":
			_need(here, Sym.THUG)
			if g.villain.in_play and not g.six:
				g.villain.location = here.index
				g.villain_damageable = true
			if HeroEffects._targets(g, here.index, 2).size() < 2:
				_need(next, Sym.THUG)
		"discard":
			_need_cards(hero, 3)
		"swap":
			_need_cards(hero, 1)
			if LocationEffects._own_cards(g, hero).is_empty():
				g.storyline.append({"type": "hero", "card": hero.deck.draw(), "hero": hero})
		"prevent":
			_make_room(here)
		"end_turn":
			if g.phase != GameController.Phase.HERO_ACTIONS:
				_need_cards(hero, 1)
				var plain := hero.hand.find_custom(func(c: HeroCard) -> bool: return not c.has_special())
				if g.solo_mode():
					Solo.choose_hero(g, maxi(0, plain))
				g._play_card(maxi(0, plain))
				# A card or a threat may ask something about this play.
				g.pending = {}
				g._staging.clear()
			hero = g.active_hero()
			hero.tokens[Sym.WILD] = int(hero.tokens.get(Sym.WILD, 0)) + 1
			_need(g.locations[hero.location], Sym.CIVILIAN)
		"overflow":
			while here.add_token(_overflow_piece(g)):
				pass
		"knock_out":
			while hero.hand.size() > 1:
				hero.deck.put_bottom(hero.hand.pop_back())
			_need_cards(hero, 1)
		"mission":
			var m := _open_mission(g)
			if m.complete:
				m.complete = false
				g.missions_completed -= 1
			m.progress = int(m.slots) - 1
			if m.counter in [Sym.CIVILIAN, Sym.THUG]:
				_need(here, m.counter)
		"final_blow":
			g.villain.location = here.index


static func _play(g: GameController, what: String) -> void:
	var hero := g.active_hero()
	var here: LocationState = g.locations[hero.location]
	if what in HOSTILE:
		g.phase = GameController.Phase.VILLAIN
	match what:
		"location":
			g.ask("Wo einen Zivilisten hinzufügen?", Places._places(g, -1, true),
				func(i: int) -> void: g.place_token(i, Sym.CIVILIAN), hero, "location", ChoiceSpots.help("+1 Zivilist"))
		"hero":
			g.ask("Welcher Held zieht 1 Karte?", _hero_options(g), func(h: HeroState) -> void: h.draw_cards(1), hero, "hero")
		"question":
			g.ask("Was möchtest du tun?", [{"label": "1 Karte ziehen", "value": "card"},
				{"label": "1 Joker-Marker nehmen", "value": "wild"}, {"label": "Nichts davon", "value": ""}],
				_answer.bind(hero), hero)
		"token":
			LocationEffects._relocate_tokens(g, {"amount": 1}, {"hero": hero, "location": here.index})
		"threat":
			g.ask("Welche Bedrohung sofort beseitigen?", Places._threats(g), _clear_threat.bind(g), hero, "location",
				ChoiceSpots.help("Sofort beseitigen"))
		"enemy":
			if HeroEffects._targets(g, here.index, 2).size() > 1:
				HeroEffects._attack(g, hero, here.index, 2)
			else:
				g.ask("Welchen Handlanger besiegen?", _thugs(g), g.defeat_thug, hero)
		"crisis":
			g.ask("Wer erhält einen Krisenmarker?", _hero_options(g), g.add_crisis, null, "hero", ChoiceSpots.harm().merged({"crisis": 1}))
		"discard":
			g.damage_hero(hero, 2)
		"swap":
			LocationEffects._swap_storyline(g, {}, {"hero": hero})
		"prevent":
			var present := g.heroes_at(here.index).filter(func(h: HeroState) -> bool: return not h.ko)
			g.ask("%s · %s" % [g.villain.name, here.name], [{"label": "Handlanger platzieren", "value": false},
				{"label": "Jeder Held hier erleidet 1 Schaden", "value": true}], _prevent.bind(g, here.index, present), null,
				"option", {"prevent_spawn": {"location": here.index, "token": Sym.THUG, "heroes": present}})
		"hero_banner":
			g.current_hero = posmod(g.current_hero + g.turn_direction, g.heroes.size())
			g._start_hero_turn()
		"villain_banner":
			g.turn_started.emit(g.villain.id, g.villain.name)
		"plan":
			TrainingTools.TrainingTable.villain_turn(g)
		"bam":
			g.trigger_bam(true)
		"overflow":
			g.place_token(here.index, _overflow_piece(g))
		"knock_out":
			g.damage_hero(hero, 1)
		"mission":
			var counter := str(_open_mission(g).counter)
			if counter == Sym.CIVILIAN and here.count(counter) > 0:
				g.rescue_civilian(here.index)
			elif counter == Sym.THUG and here.count(counter) > 0:
				g.defeat_thug(here.index)
			else:
				g._mission_progress(counter, here.index, -1)
		"final_blow":
			g.cue({"kind": "damage", "actor": g.villain, "amount": maxi(1, g.villain.health)})
			g.villain.health = 0
			_end(g, true, "%s wurde besiegt!" % g.villain.name)
		"win":
			g.villain.health = 0
			_end(g, true, "%s wurde besiegt!" % g.villain.name)
		"loss":
			_end(g, false, "%s hat seinen Plan vollendet." % g.villain.name)


## The end of the match without game_ended: nobody may take it for a real one.
static func _end(g: GameController, won: bool, reason: String) -> void:
	g.game_over = true
	g.won = won
	g.game_over_reason = reason
	g.phase = GameController.Phase.GAME_OVER


static func _answer(what: String, hero: HeroState) -> void:
	if what == "card":
		hero.draw_cards(1)
	elif what == "wild":
		hero.tokens[Sym.WILD] = int(hero.tokens.get(Sym.WILD, 0)) + 1


static func _clear_threat(target: Variant, g: GameController) -> void:
	if target is ThreatCard:
		g.riders.defeat(g, target)
		return
	var loc: LocationState = g.locations[target]
	loc.threat.cleared = true
	g._threat_cleared(loc)


static func _prevent(block: bool, g: GameController, location: int, present: Array) -> void:
	if block:
		for h: HeroState in present:
			g.damage_hero(h, 1)
	else:
		g.place_token(location, Sym.THUG)
