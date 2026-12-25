class_name TurnUndo
extends RefCounted
## Undo inside the active hero's own turn ("Rückgängig", WIP). Before each action
## GameController.perform() calls before_action(), which keeps a StateSnapshot; undo()
## restores the latest one, journal and log included, so a save made afterwards
## replays to the same state. Undo stops as soon as something random or hidden came
## out after that snapshot: a card drawn or searched, a master plan or threat
## revealed, the top plan shown, or any use of the random number generator. Ending
## the turn clears it. Off unless the view sets GameState.undo_enabled, and never an
## action of get_actions(), so bots and replays are unaffected.

const TURN := [GameController.Phase.HERO_PLAY, GameController.Phase.HERO_ACTIONS]


static func before_action(g: GameController, action: Dictionary) -> void:
	if not g.undo_enabled:
		return
	var hero := g.active_hero()
	if action.get("kind") == "end_turn" or hero == null or g.phase not in TURN:
		g.undo_stack.clear()
		return
	if not g.undo_stack.is_empty() and g.undo_stack.back().hero != hero.index:
		g.undo_stack.clear()
	g.undo_stack.append({"hero": hero.index, "seen": _seen(g), "snapshot": StateSnapshot.capture(g)})


## Why the last action cannot be undone; empty when it can.
static func blocked_reason(g: GameController) -> String:
	if not g.undo_enabled or g.undo_stack.is_empty():
		return "Noch keine Aktion in diesem Zug."
	if g.is_busy():
		return "Erst die laufende Aktion abschließen."
	if g.refuses():
		return "Der Bot spielt diesen Zug." if g.bot_decides() else "Das ist der Zug eines Mitspielers."
	var last: Dictionary = g.undo_stack.back()
	if g.active_hero() == null or last.hero != g.active_hero().index or g.phase not in TURN:
		return "Nur im eigenen Zug."
	return _revealed(g, last.seen)


static func can_undo(g: GameController) -> bool:
	return blocked_reason(g).is_empty()


static func undo(g: GameController) -> bool:
	if not can_undo(g):
		return false
	g.interrupted.emit()
	var last: Dictionary = g.undo_stack.pop_back()
	last.snapshot.restore(g)
	g.decided.emit({"undo": true})
	g.changed.emit()
	return true


## Where the turn that is still open begins in this journal. A table that is set up from it has to
## have undo_enabled from there on, or it cannot take back what was done before.
static func open_turn(journal: Array) -> int:
	return journal.rfind_custom(func(entry: Dictionary) -> bool: return entry.get("action", {}).get("kind") == "end_turn") + 1


## Everything that would tell a player something new: deck contents and order, hidden
## threats, the revealed top plan and the random number generator.
static func _seen(g: GameController) -> Dictionary:
	var decks := []
	for hero in g.heroes:
		decks.append([hero.deck, hero.deck.cards.duplicate(), "Eine Karte wurde gezogen."])
	decks.append([g.villain.deck, g.villain.deck.cards.duplicate(), "Ein Masterplan wurde aufgedeckt."])
	var threats := g.villain.threat_deck.duplicate()
	var hidden := []
	for loc in g.locations:
		if loc.hidden_threat != null:
			hidden.append([loc, loc.hidden_threat])
	return {"chaos":g.chaos.draws, "rng": g.rng.state, "decks": decks, "threats": threats, "hidden": hidden, "top": g.revealed_top_plan()}


static func _revealed(g: GameController, seen: Dictionary) -> String:
	if g.chaos.draws != int(seen.chaos):
		return "Eine Chaoskarte wurde aufgedeckt."
	if g.rng.state != int(seen.rng):
		return "Der Zufall hat entschieden (z. B. gemischt)."
	for entry in seen.decks:
		var deck: Deck = entry[0]
		var owner_deck := deck == g.villain.deck or g.heroes.any(func(h: HeroState) -> bool: return h.deck == deck)
		if not owner_deck or entry[1].any(func(card: Variant) -> bool: return card not in deck.cards):
			return entry[2]
	if seen.threats.any(func(card: Variant) -> bool: return card not in g.villain.threat_deck):
		return "Eine Bedrohung wurde aufgedeckt."
	for pair in seen.hidden:
		if pair[0].hidden_threat != pair[1]:
			return "Eine Gefahr wurde aufgedeckt."
	if seen.top == null and g.revealed_top_plan() != null:
		return "Der oberste Masterplan wurde gezeigt."
	return ""
