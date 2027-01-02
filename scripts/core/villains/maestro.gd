extends VillainBehaviour
## Maestro ignores the first 2 damage of every turn unless Rick Jones stands at his location. Rick
## appears with the second mission, walks along with the heroes or is sent next door. Cleared threats
## go to the threat deck (data: cleared_threats), from where Unleash the Dogs brings them back.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const KIND := "send_rick_jones"
const TOUGH := 2

var rick := -1
## Damage ignored in this turn.
var soaked := 0


static func register_into(library: EffectLibrary) -> void:
	library.register_action(KIND, _offers, _send, "Rick Jones schicken")


func on_mission(g: GameController) -> void:
	if rick >= 0 or g.missions_completed < 2:
		return
	var n := g.locations.size()
	rick = (g.villain.location + n / 2) % n
	g.log_msg("  Rick Jones steht in %s." % g.locations[rick].name)
	g.cue({"kind":"notice", "title":"Rick Jones", "message":"Rick Jones steht in %s." % g.locations[rick].name})


func board_markers(_g: GameController) -> Array:
	return [] if rick < 0 else [{"location":rick, "art":"rick_jones", "name":"Rick Jones",
		"text":"Ist er an Maestros Ort, ignoriert Maestro keinen Schaden mehr. Helden nehmen ihn mit oder schicken ihn für 1 Heldentat an einen Nachbarort."}]


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "" if rick < 0 else "RICK  %s" % g.locations[rick].name.to_upper()


# ---------------------------------------------------------------- damage

func limit_villain_damage(g: GameController, amount: int) -> int:
	if rick == g.villain.location or g.turn.get("precision_shot", false):
		return amount
	var ignored := mini(amount, TOUGH - soaked)
	if ignored > 0:
		soaked += ignored
		g.log_msg("  Maestro ignoriert %d Schaden." % ignored)
	return amount - ignored


func after_hero_turn(_g: GameController, _hero: HeroState) -> void:
	soaked = 0


func on_villain_turn_end(_g: GameController) -> void:
	soaked = 0


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	_grow(g)
	return true


static func _grow(g: GameController) -> void:
	g.villain.health += 1
	g.log_msg("  Maestro erhält 1 Leben (%d)." % g.villain.health)


# ---------------------------------------------------------------- Rick Jones

func on_hero_moved(g: GameController, hero: HeroState, origin: int, destination: int) -> void:
	if origin == rick and origin != destination:
		g._add_steps([_escort.bind(g, hero, origin, destination)])


func _escort(g: GameController, hero: HeroState, origin: int, destination: int) -> void:
	if rick != origin or hero.location != destination or hero.ko:
		return
	var take := func(yes: bool) -> void:
		if yes:
			rick = destination
			g.log_msg("  %s nimmt Rick Jones mit nach %s." % [hero.name, g.locations[destination].name])
	g.ask("Rick Jones mit %s nach %s mitnehmen?" % [hero.name, g.locations[destination].name],
		[{"label":"Mitnehmen", "value":true}, {"label":"Zurücklassen", "value":false}], take, hero, "option")


static func _offers(g: GameController) -> Array:
	if g.villain.behaviour.get("rick") != g.active_hero().location or not g._pool_has(Sym.HEROIC):
		return []
	return [{"kind":KIND, "symbol":Sym.HEROIC, "label":"Rick Jones an einen Nachbarort schicken · 1 Heldentat"}]


static func _send(g: GameController, action: Dictionary) -> void:
	if _offers(g).is_empty():
		return
	HeroActions._pay(g, Sym.HEROIC, action.get("use_wild", false))
	var h := g.active_hero()
	var options := g.neighbors(h.location).map(func(i: int) -> Dictionary: return {"label":g.locations[i].name, "value":i, "location":i})
	var go := func(i: int) -> void:
		g.villain.behaviour.rick = i
		g.log_msg("  %s schickt Rick Jones nach %s." % [h.name, g.locations[i].name])
	g.ask("Wohin geht Rick Jones?", options, go, h, "location", ChoiceSpots.move())


# ---------------------------------------------------------------- his turn

func bam_targets(g: GameController) -> Array:
	return BamHits.only(Rules.present(g, g.villain.location))


func effect(g: GameController, key: String, _ctx: Dictionary) -> void:
	match key:
		"bam":
			Kit.choose(g, Rules.present(g, g.villain.location), 3)
		"heal":
			_grow(g)
		"unleash":
			for n in 2:
				Kit.place_threat(g, g.villain.location)
		"dystopia":
			if g.villain_interval > 2:
				g.villain_delay -= 1
				g.log_msg("  Der nächste Schurkenzug kommt 1 Karte früher.")
				return
			for plan: MasterPlanCard in g.villain.deck.cards:
				if not g.gauntlet.marker(plan):
					g.villain.deck.cards.erase(plan)
					g.log_msg("  Der oberste Masterplan verlässt das Spiel.")
					break
