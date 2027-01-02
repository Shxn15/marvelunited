extends RefCounted
## Hope Summers: Denying (the next master plan is played face down without effect, then
## the top master plan leaves the game and Hope's card turns face down) and Embracing
## Destiny (hand cards clear the threat at her location; the first copy costs two).

const Expansion := preload("res://scripts/core/expansion_location_effects.gd")


static func register_into(library: EffectLibrary) -> void:
	library.register("denying", _denying)
	library.register("embracing_destiny", _embracing_destiny)
	library.register_hook("plan_skipped", _plan_skipped)


static func _denying(g: GameController, _p: Dictionary, _ctx: Dictionary) -> void:
	g.skip_next_plan = true
	g.effect_titles["skip_next_plan"] = "Denying"
	g.turn.entry["denying"] = true
	g.log_msg("  Denying · Der nächste Masterplan wird verdeckt und ohne Effekt gespielt.")


static func _plan_skipped(g: GameController) -> void:
	for entry: Dictionary in g.storyline:
		if not entry.get("denying", false):
			continue
		entry.erase("denying")
		for plan: MasterPlanCard in g.villain.deck.cards:
			if not g.gauntlet.marker(plan):
				g.villain.deck.cards.erase(plan)
				g.log_msg("  Denying · Der oberste Masterplan verlässt das Spiel.")
				break
		entry.facedown = true
		g.villain.behaviour.on_card_turned(g, entry.card)
		entry.erase("covered")
		g.villain.behaviour.on_storyline_flipped(g)


## Hand cards this use costs: two for the first face-up copy in the storyline, else one.
static func destiny_cost(g: GameController) -> int:
	var copies := 0
	for entry: Dictionary in g.storyline:
		if entry.type == "hero" and not entry.get("facedown", false):
			copies += int(entry.card.special_effects.any(func(e: Dictionary) -> bool: return e.get("op") == "embracing_destiny"))
	return 2 if copies <= 1 else 1


## Why Embracing Destiny cannot be used now; empty when it can.
static func destiny_blocked(g: GameController, hero: HeroState) -> String:
	if not g.locations[hero.location].has_active_threat() or g.threat_kept(g.locations[hero.location]) or g.riders:
		return "Hier kann keine Bedrohung direkt beseitigt werden."
	var cost := destiny_cost(g)
	return "Du brauchst %d Handkarte(n) zum Ablegen." % cost if hero.hand.size() < cost else ""


static func _embracing_destiny(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	var hero: HeroState = ctx.hero
	if not destiny_blocked(g, hero).is_empty():
		return
	var loc: LocationState = g.locations[hero.location]
	Expansion._pay_cards(g, hero, destiny_cost(g), func() -> void:
		loc.threat.cleared = true
		g._threat_cleared(loc), false)
