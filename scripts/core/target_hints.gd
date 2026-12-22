class_name TargetHints
extends RefCounted
## Where the active hero can still use an attack or a heroic action this turn: at the
## current location and at every location the remaining movement reaches (a wild pays
## for either). Each location is asked through the engine's own get_actions(), as if
## the hero already stood there and had paid the move; the hero's location, markers
## and the turn are restored before returning. Read-only, for the view's target hints.

const ActionRules := preload("res://scripts/core/action_rules.gd")
## Target kinds per symbol, for filtering descriptions.
const FOR_SYMBOL := {
	Sym.ATTACK: ["thug", "villain", "sentinel", "henchman", "threat", "crisis"],
	Sym.HEROIC: ["civilian", "henchman", "threat", "hostage", "crisis"],
}
const KINDS := {
	"attack_thug": "thug", "rescue": "civilian", "attack_villain": "villain", "heroic_hit": "villain",
	"attack_rider": "henchman", "attack_companion": "villain", "six_attack": "villain", "weak_spot": "villain", "free_hostage": "hostage",
	"clear_crisis": "crisis", "reveal_threat": "threat",
}


## {location_index: {"cost": move cost (0 here), "targets": ["thug", "civilian",
## "villain", "henchman", "threat", "crisis", "hostage"]}}; empty without attacks and
## heroic actions left, or outside the active hero's actions.
static func reachable(g: GameController) -> Dictionary:
	var result := {}
	if g.phase != GameController.Phase.HERO_ACTIONS or g.is_busy() or g.active_hero() == null:
		return result
	if g.remaining(Sym.ATTACK) + g.remaining(Sym.HEROIC) + g.remaining(Sym.WILD) <= 0:
		return result
	var hero := g.active_hero()
	var home := hero.location
	var costs := {home: 0}
	var moves := HeroActions.move_targets(g)
	for index in moves:
		costs[index] = int(moves[index])
	var saved_turn := g.turn
	var saved_tokens := hero.tokens
	for index: int in costs:
		var turn := saved_turn.duplicate(true)
		var tokens := saved_tokens.duplicate()
		for step in int(costs[index]):
			ActionRules.pay(turn, tokens, Sym.MOVE)
		g.turn = turn
		hero.tokens = tokens
		hero.location = index
		var targets := _targets(g, HeroActions.get_actions(g), g.locations[index])
		g.turn = saved_turn
		hero.tokens = saved_tokens
		hero.location = home
		if not targets.is_empty():
			result[index] = {"cost": int(costs[index]), "targets": targets}
	return result


static func _targets(g: GameController, actions: Array, loc: LocationState) -> Array:
	var kinds := []
	for action in actions:
		var kind: String = KINDS.get(action.kind, "")
		if action.kind == "attack_companion" and g.sentinels and g.sentinels.units.any(func(u): return u.id == action.id):
			kind = "sentinel"
		if action.kind == "threat" and int(action.get("location", loc.index)) == loc.index:
			kind = "henchman" if loc.threat != null and loc.threat.henchman else "threat"
		if action.kind == "attack_villain" and int(action.get("location", loc.index)) != loc.index:
			kind = ""
		if not kind.is_empty() and kind not in kinds:
			kinds.append(kind)
	return kinds


## Readable list, e.g. "Central Park (1 Bewegung): Handlanger, Zivilist". With a
## symbol, only the targets that symbol can use (a wild uses all of them).
static func describe(g: GameController, hints: Dictionary, symbol := "", skip_home := true) -> PackedStringArray:
	var names := {"thug": "Handlanger", "civilian": "Zivilist", "villain": g.villain.name, "sentinel": "Sentinel",
		"henchman": "Scherge", "threat": "Bedrohung", "crisis": "Krise", "hostage": "Entführter"}
	var lines := PackedStringArray()
	for index in hints:
		var cost := int(hints[index].cost)
		if cost == 0 and skip_home:
			continue
		var kinds := PackedStringArray()
		for kind in hints[index].targets:
			if kind in FOR_SYMBOL.get(symbol, [kind]) or (symbol == Sym.HEROIC and kind == "villain" and g.villain.behaviour.heroic_damage()):
				kinds.append(str(names.get(kind, kind)))
		if kinds.is_empty():
			continue
		var way := "hier" if cost == 0 else "%d Bewegung" % cost
		lines.append("%s (%s): %s" % [g.locations[index].name, way, ", ".join(kinds)])
	return lines


## The turn's symbols that still have a legal action now, with how many are left, and
## "special": 1 while the card's special is unused and usable. For the end-of-turn
## warning: symbols without any target do not count.
static func unused(g: GameController) -> Dictionary:
	var result := {}
	if g.phase != GameController.Phase.HERO_ACTIONS or g.is_busy():
		return result
	var actions := HeroActions.get_actions(g)
	var usable := PlayPreview.usable_symbols(actions)
	for sym in Sym.ALL:
		if g.remaining(sym) > 0 and sym in usable:
			result[sym] = g.remaining(sym)
	if "special" in usable:
		result["special"] = 1
	return result
