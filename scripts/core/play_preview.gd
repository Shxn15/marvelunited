class_name PlayPreview
extends RefCounted
## What playing a hand card would give, without playing it: the card's symbols, the
## symbols shared from the previous hero card and the actions this pool allows. The
## actions come from the engine's own get_actions() on a hypothetical turn, so the
## preview follows the same rules as the real play. Read-only: the controller's turn
## and phase are restored before returning, nothing is logged, cued or drawn.
## Not included: effects a card starts on play (turn abilities) and the symbol an
## Ultron virus removes; `ignore_one` flags that last case.


## {"card", "own", "shared", "pool", "facedown", "ignore_one", "actions"}; empty outside the
## active hero's card choice.
static func preview(g: GameController, index: int) -> Dictionary:
	if g.phase != GameController.Phase.HERO_PLAY or g.is_busy():
		return {}
	var hero := g.active_hero()
	if hero == null or index < 0 or index >= hero.hand.size():
		return {}
	var card: HeroCard = hero.hand[index]
	if g.solo_mode():
		# Solo: the card decides which hero would act.
		var owner := preload("res://scripts/core/solo_mode.gd").owner_index(g, card)
		if owner >= 0:
			hero = g.heroes[owner]
	var loc: LocationState = g.locations[hero.location]
	var entry := {"type": "hero", "card": card, "hero": hero}
	var facedown := g.challenges.concealed.has(hero) or loc.has_passive("face_down") or (g.villain.hero_crisis_play == "face_down" and g.crisis_tokens.has(hero))
	if facedown:
		entry.facedown = true
	var own := GameController.story_symbols(entry)
	var shared: Array = []
	var no_sharing := bool(g.turn.get("no_sharing", false))
	var previous := g.previous_hero_entry(g.storyline.size())
	if not no_sharing and not previous.is_empty() and not previous.get("facedown", false):
		shared = GameController.story_symbols(previous)
	var pool := {Sym.MOVE: 0, Sym.ATTACK: 0, Sym.HEROIC: 0, Sym.WILD: 0}
	for sym in own + shared:
		pool[sym] = int(pool.get(sym, 0)) + 1
	var turn := {"hero": hero, "card": card, "entry": entry, "pool": pool.duplicate(), "spent": {},
		"pool_spent": {}, "special_used": facedown or not card.has_special() or g.specials_blank(hero), "no_sharing": no_sharing,
		"barred": HeroTurn.barred_symbols(loc)}
	return {"card": card, "own": own, "shared": shared, "pool": pool, "facedown": facedown,
		"ignore_one": (loc.has_passive("ignore_symbol") or g.turn.get("ignore_symbol", false)) and not facedown, "actions": actions_for(g, turn)}


## The legal actions if `turn` were the current turn. Restores turn and phase.
static func actions_for(g: GameController, turn: Dictionary) -> Array:
	var saved_turn := g.turn
	var saved_phase := g.phase
	var saved_hero := g.current_hero
	g.turn = turn
	g.phase = GameController.Phase.HERO_ACTIONS
	if turn.get("hero") is HeroState:
		g.current_hero = (turn.hero as HeroState).index
	var actions := HeroActions.get_actions(g)
	g.turn = saved_turn
	g.phase = saved_phase
	g.current_hero = saved_hero
	return actions


## Symbols of `actions` that have at least one target (wild counts for every action).
static func usable_symbols(actions: Array) -> Array:
	var result := []
	for action in actions:
		var sym := _symbol(action)
		if not sym.is_empty() and sym not in result:
			result.append(sym)
	if result.any(func(sym: String) -> bool: return sym in Sym.ACTIONS) and Sym.WILD not in result:
		result.append(Sym.WILD)
	return result


static func _symbol(action: Dictionary) -> String:
	match str(action.get("kind", "")):
		"move":
			return Sym.MOVE
		"attack_thug", "attack_villain":
			return Sym.ATTACK
		"rescue", "free_hostage", "journalist", "heroic_hit":
			return Sym.HEROIC
		"threat", "weak_spot", "six_attack", "reveal_threat", "clear_crisis", "power_up", "remote_action":
			return str(action.get("symbol", ""))
		"special":
			return "special"
	# Extra actions of single heroes (EffectLibrary.register_action) name their symbol.
	return str(action.get("symbol", ""))
