extends RefCounted
## Superior Spider-Man: special abilities (effect ops in data/heroes/superior_spider_man_hero.json).
## The Spider-Bots lie on locations (LocationState.spider_bots); HeroActions lets him act beside
## one of them once per turn. Parker Industries is a shared op.


static func register_into(library: EffectLibrary) -> void:
	library.register("spider_bots", HeroEffects.SharedOps.ongoing, true)
	library.register("spider_bot_decoys", HeroEffects.SharedOps.ongoing, true)
	library.register_action("place_spider_bot", _offers, _place, "Spider-Bot legen")
	library.register_guard("spider_bot_decoys", "dodge", 16, _decoy)
	library.register("tokens_as_wild", _genius)
	library.register("final_understanding", _final)
	library.register_hook("turn_end", _farewell)


## Each of the two cards lays one per turn.
static func _offers(g: GameController) -> Array:
	var h := g.active_hero()
	var cards := int(not g.ongoing(h, "spider_bots").is_empty()) + int(not g.ongoing(h, "spider_bot_decoys").is_empty())
	if int(g.turn.get("bots_placed", 0)) >= cards or g.locations[h.location].spider_bots > 0:
		return []
	return [{"kind":"place_spider_bot", "label":"1 Spider-Bot an diesen Ort legen"}]


static func _place(g: GameController, _action: Dictionary) -> void:
	if _offers(g).is_empty():
		return
	var loc: LocationState = g.locations[g.active_hero().location]
	loc.spider_bots = 1
	g.turn["bots_placed"] = int(g.turn.get("bots_placed", 0)) + 1
	g.log_msg("  1 Spider-Bot liegt jetzt in %s." % loc.name)


static func _decoy(g: GameController, h: HeroState, amount: int) -> bool:
	var loc: LocationState = g.locations[h.location]
	if not g.villain.resolving or loc.spider_bots <= 0 or h.has_guard("decoy_used") or g.ongoing(h, "spider_bot_decoys").is_empty():
		return false
	var choose := func(ignore: bool) -> void:
		if ignore:
			h.guards["decoy_used"] = true
			loc.spider_bots -= 1
			g.log_msg("  Spider-Bot Decoys · %s ignoriert 1 Schaden." % h.name)
		HeroDamage.reduced(g, h, amount - int(ignore), "spider_bot_decoys")
	g.ask("Spider-Bot Decoys · 1 Spider-Bot ablegen, um 1 Schaden zu ignorieren?", [
		{"label":"Spider-Bot ablegen", "value":true}, {"label":"Behalten", "value":false}], choose, h)
	return true


## Read by ActionRules while this turn lasts.
static func _genius(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	g.turn["tokens_as_wild"] = true
	g.log_msg("  Genius Intellect · Alle Aktionsmarker von %s gelten als Joker." % ctx.hero.name)


static func _final(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	g.turn["final_understanding"] = true
	g.log_msg("  Final Understanding · %s geht am Ende dieses Zugs K.O." % ctx.hero.name)


static func _farewell(g: GameController, h: HeroState, _played: bool) -> void:
	if g.turn.get("final_understanding", false):
		if not h.ko:
			g._knock_out(h)
		g._add_steps([_offer_exit.bind(g, h)])


static func _offer_exit(g: GameController, h: HeroState) -> void:
	if h.eliminated or HeroReplacement.candidates(g, HeroReplacement.SPIDER_MAN).is_empty():
		return
	var leave := func(yes: bool) -> void:
		if yes:
			HeroReplacement.remove(g, h, HeroReplacement.SPIDER_MAN)
	g.ask("Final Understanding · %s aus dem Spiel entfernen?" % h.name, [
		{"label":"Ja, ein anderer Spider-Man kommt", "value":true}, {"label":"Nein, er bleibt", "value":false}], leave, h)
