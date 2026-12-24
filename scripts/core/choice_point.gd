class_name ChoicePoint
extends RefCounted
## A waiting choice cannot be copied: its callback reaches into the live table. It can
## be rebuilt, though, because the rules are deterministic: the table as it was at the
## last idle moment (a StateSnapshot, safe there) plus the moves made since (the
## journal) gives back exactly the same choice with fresh callbacks.
##
##   var point := ChoicePoint.mark(game)        # while game.get_actions() is offered
##   ... game.perform(action) leads to a choice ...
##   var moves := point.moves_since(game)
##   point.rebuild(game, moves)                 # the same choice again, as often as needed
##
## Used by the bot (BotMind) to try every option; a network host can do the same to
## send a choice to another player.

var _snapshot: StateSnapshot
var _from := 0


## Marks the idle table `g` (no choice, nothing queued).
static func mark(g: GameController) -> ChoicePoint:
	assert(not g.is_busy() or g.game_over, "ChoicePoint.mark needs an idle table")
	var point := ChoicePoint.new()
	point._snapshot = StateSnapshot.capture(g)
	point._from = g.journal.size()
	return point


## The journal entries since the mark (copy them before rebuilding).
func moves_since(g: GameController) -> Array:
	return g.journal.slice(_from).duplicate(true)


## Puts the table back to the mark and plays `moves` again. Can be called again.
func rebuild(g: GameController, moves: Array) -> void:
	_snapshot.restore(g)
	g._queue.clear()
	g._staging.clear()
	g.waiting = false
	# A snapshot is restored once; keep a fresh one of the same idle table.
	_snapshot = StateSnapshot.capture(g)
	for entry: Dictionary in moves:
		play(g, entry)


## Plays one entry of a journal on `g`, as saves, the training room and the bot do.
static func play(g: GameController, entry: Dictionary) -> void:
	if entry.has("action"):
		g.perform(entry.action)
	elif entry.has("choice"):
		g.resolve_choice(int(entry.choice))
	elif entry.has("training"):
		g.training_command(entry.training)
