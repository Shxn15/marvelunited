extends RefCounted
## Peni Parker: special abilities (effect ops in data/heroes/peni_parker.json). Her Batteries
## (Equipment) switch on the second half of the card she has just played. Metal Armor is a shared op.


static func register_into(library: EffectLibrary) -> void:
	library.register("battery", func(_g: GameController, _p: Dictionary, _ctx: Dictionary) -> void: pass)
	library.register("safety_net", _safety_net)
	library.register_blocker("safety_net", func(g: GameController, _p: Dictionary, h: HeroState) -> String:
		return "An deinem Ort ist kein Zivilist." if g.locations[h.location].count(Sym.CIVILIAN) == 0 else "")
	library.register_action("battery", _offers, _use, "Batterie verwenden")


static func _safety_net(g: GameController, _p: Dictionary, ctx: Dictionary) -> void:
	g.rescue_civilian(ctx.hero.location)


## What the battery would do with the card in play: "wild", "rescue", "damage" or "".
static func _power(g: GameController) -> String:
	var card: HeroCard = g.turn.get("card")
	if card == null or g.turn.get("battery_used", false) or g.specials_blank() or g.turn.entry.get("facedown", false):
		return ""
	for effect: Dictionary in card.special_effects:
		if effect.op == "battery":
			return str(effect.power)
	return ""


static func _offers(g: GameController) -> Array:
	var h := g.active_hero()
	if Equipment.faceup(h, "battery").is_empty():
		return []
	var label := ""
	match _power(g):
		"wild":
			label = "1 Joker-Aktion"
		"rescue":
			label = "1 weiteren Zivilisten retten" if not _civilians(g, h).is_empty() else ""
		"damage":
			label = "1 zusätzlicher Schaden" if not _hurt(g).is_empty() else ""
	return [] if label.is_empty() else [{"kind":"battery", "symbol":Equipment.KIND, "name":"Batterie", "label":"Batterie · " + label}]


static func _use(g: GameController, _action: Dictionary) -> void:
	if _offers(g).is_empty():
		return
	var h := g.active_hero()
	var power := _power(g)
	g.turn["battery_used"] = true
	Equipment.spend(g, h, Equipment.faceup(h, "battery").front())
	match power:
		"wild":
			HeroEffects._bonus_actions(g, {"tokens":{Sym.WILD:1}}, {})
		"rescue":
			g.ask("Safety Net · Wo rettest du 1 weiteren Zivilisten?", _civilians(g, h), g.rescue_civilian, h, "location", ChoiceSpots.help("1 Zivilisten retten"))
		"damage":
			var hit := func(target: Dictionary) -> void:
				HeroEffects._hit(g, target.location, target.kind, 1)
			g.ask("Robot Strength · Wer erleidet 1 zusätzlichen Schaden?", _hurt(g), hit, h, "option", ChoiceSpots.harm("1 Schaden"))


static func _civilians(g: GameController, h: HeroState) -> Array:
	var options := []
	for i: int in [h.location] + g.neighbors(h.location):
		if g.locations[i].count(Sym.CIVILIAN) > 0:
			options.append({"label":g.locations[i].name, "value":i, "location":i})
	return options


## The enemies she has dealt damage to this turn (HeroEffects.note_hit) and who still stand.
static func _hurt(g: GameController) -> Array:
	var options := []
	for i in g.locations.size():
		for target: Dictionary in HeroEffects._targets(g, i, 1):
			if target.value != "thug" and HeroEffects.hit_key(g, i, target.value) in g.turn.get("hurt", []):
				options.append({"label":target.label, "value":{"location":i, "kind":target.value}, "location":i})
	return options
