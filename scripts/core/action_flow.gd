class_name ActionFlow
extends RefCounted
## WIP "Aktionen ohne Wartezeit": in a hero's own turn the rules do not wait for the
## animation of an attack, a rescue or a symbol on a threat. The cue of such a result runs
## along: the view plays it while the next action is already possible, and nothing of it is
## left out. Every other cue still stops the rules until it has been shown, and so does each
## point where the rules themselves wait: a decision, the end of the turn and the end of the
## match come after all that still runs (barrier()). Off unless the view sets
## GameState.flowing, so bots, saves and replays never see a different cue.

const KINDS := ["thug_hit", "henchman_hit", "rescue", "transfer", "heroic_drop", "weak_spot",
	"six_defeat", "damage"]


static func runs_along(g: GameController, event: Dictionary) -> bool:
	return g.flowing and not g.waiting and not g.game_over and g.phase == GameController.Phase.HERO_ACTIONS \
		and not g.villain.resolving and event.kind in KINDS and not _stops(g, event)


## Damage to a hero can cost cards or knock out, and a hit that may decide the match gets
## the whole table to itself.
static func _stops(g: GameController, event: Dictionary) -> bool:
	if event.kind != "damage":
		return false
	if event.actor is HeroState:
		return true
	if g.six:
		return g.six.members.values().all(func(m: SixEncounter.Member) -> bool: return m.health <= 0)
	if health_after(event) > 0:
		return false
	return not g.sentinels or event.actor == g.villain or g.sentinels.living().size() <= 1


## Health of an enemy once this hit is through. One of the Six has already lost it when the
## cue comes; the villain and further figures lose it right after.
static func health_after(event: Dictionary) -> int:
	var spent := 0 if event.actor is SixEncounter.Member else int(event.amount)
	return maxi(0, int(event.actor.health) - spent)


## From here on the rules wait until everything that runs along has been shown.
static func barrier(g: GameController) -> void:
	if g.flow_open:
		g.cue({"kind": "settle"})


## The view: a figure has still to follow to its new place.
static func started(g: GameController) -> void:
	g.flow_open = not g.waiting


## The view: nothing runs along any more.
static func landed(g: GameController) -> void:
	g.flow_open = false
