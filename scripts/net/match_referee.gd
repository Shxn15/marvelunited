class_name MatchReferee
extends RefCounted
## An online match as the host's computer knows it: a table without a view, on which every
## decision of every player is made first. It knows whose decision is next, refuses what the
## rules do not allow and so gives all screens one order of events. Every screen plays the same
## match on a table of its own at its own pace, because the rules are deterministic; mark()
## tells whether they still agree.

var table: GameController
## Hero index -> player.
var seats := {}
## Decides for heroes without a player, and what is asked between the turns.
var host := 0


func _init(db: ContentDB, scenario: Dictionary, seed_value: int, p_seats: Dictionary, p_host: int) -> void:
	seats = p_seats
	host = p_host
	# The content is the same, but this match has a scenario of its own.
	var content := ContentDB.new()
	for part: String in ["heroes", "villains", "locations", "maps", "chaos"]:
		content.set(part, db.get(part))
	content.scenario = scenario.duplicate(true)
	table = GameController.new()
	table.undo_enabled = true
	table.setup(content, seed_value)


## Training, tutorial and the solo mode are for one person.
static func suits(scenario: Dictionary) -> bool:
	return not (scenario.get("heroes", []).is_empty() or scenario.get("training", false) or scenario.get("tutorial", false) \
		or scenario.get("solo", false) or scenario.get("challenges", {}).get("solo", false) or CommanderMode.chosen(scenario) or SuperVillain.chosen(scenario))


## The player whose decision is next.
func decider() -> int:
	var hero := table.decider()
	return seats.get(hero.index, host) if hero != null else host


## Makes the decision `entry` of `player` (an entry of the journal, or {"undo": true}). False: it
## is not this player's or the rules do not allow it, and nothing has happened.
func take(player: int, entry: Dictionary) -> bool:
	if table.game_over or player != decider():
		return false
	if entry.get("undo") is bool:
		return TurnUndo.undo(table)
	var known := table.journal.size()
	if entry.get("choice") is int:
		table.resolve_choice(entry.choice)
	elif entry.get("action") is Dictionary and _plain(entry.action):
		table.perform(entry.action)
	return table.journal.size() > known


## Everything another table needs to come to this point of the match, in the form of a save.
func record() -> Dictionary:
	return {"seed": table.initial_seed, "scenario": MatchHistory.replay_scenario(table), "journal": table.journal.duplicate(true)}


## The same on two tables that agree: all that has happened, the dice, and what is asked now. Only
## while the table rests; a question with a single answer is asked at a real table alone.
static func mark(g: GameController) -> String:
	var hero := g.active_hero()
	var asked: Array = [] if g.pending.is_empty() else [g.pending.prompt] + g.pending.options.map(func(o: Dictionary) -> String: return str(o.label))
	return (str([g.rng.state, g.journal.size(), g.phase, hero.index if hero != null else -1, asked]) + "\n".join(g.log_lines)).md5_text()


## Whether an action from another computer has only the plain values the rules expect. What a click
## adds to an offered action (`action.slot = 2`) has a StringName for a key.
static func _plain(action: Dictionary) -> bool:
	for key: Variant in action:
		var value: Variant = action[key]
		if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or typeof(value) not in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME]:
			return false
		if str(key) in ["index", "to", "slot", "field", "location"] and not value is int:
			return false
	return action.get("kind") is String
