extends VillainBehaviour
## Mystique hunts Senator Kelly. He starts at the heroes' location, is affected by what
## affects heroes (here: damage at his location), may move along with a hero and is
## shielded by any hero at his location. If he takes damage, the heroes lose.
## A K.O. and an overflow move him one location counter-clockwise and add a face-down
## master plan; Master Assassination brings Mystique to him. Hiding in Plain Sight and
## Metamorph pass damage to Mystique on to the next henchman clockwise.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")

var kelly := 0
var metamorph := false


func setup(g: GameController, _threats: Array, start: int) -> void:
	kelly = start
	g.log_msg("  Senator Kelly steht in %s." % g.locations[kelly].name)


func movement_target(_g: GameController, _card: MasterPlanCard) -> int:
	return kelly


func on_villain_turn(_g: GameController) -> void:
	metamorph = false


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.log_msg("  K.O. · kein BAM!")
	_move_kelly(g)
	g.blind_plan()
	return true


func _move_kelly(g: GameController) -> void:
	kelly = posmod(kelly - 1, g.locations.size())
	g.log_msg("  Senator Kelly geht gegen den Uhrzeigersinn nach %s." % g.locations[kelly].name)
	g.cue({"kind":"notice", "title":"Senator Kelly", "message":"Senator Kelly geht nach %s." % g.locations[kelly].name})


## `amount` damage to one target at `index`: a hero there takes it; Kelly alone is hit.
func hit(g: GameController, index: int, amount: int) -> void:
	var heroes := Rules.present(g, index)
	if not heroes.is_empty():
		Kit.choose(g, heroes, amount)
	elif kelly == index and amount > 0:
		g._lose("Senator Kelly hat Schaden erlitten.")


func on_hero_moved(g: GameController, hero: HeroState, origin: int, destination: int) -> void:
	if origin == kelly and origin != destination and g.phase in [GameController.Phase.HERO_PLAY, GameController.Phase.HERO_ACTIONS]:
		g._add_steps([_escort.bind(g, hero, origin, destination)])


func _escort(g: GameController, hero: HeroState, origin: int, destination: int) -> void:
	if kelly != origin or hero.location != destination or hero.ko:
		return
	var take := func(yes: bool) -> void:
		if yes:
			kelly = destination
			g.log_msg("  %s nimmt Senator Kelly mit nach %s." % [hero.name, g.locations[destination].name])
	g.ask("Senator Kelly mit %s nach %s mitnehmen?" % [hero.name, g.locations[destination].name],
		[{"label":"Mitnehmen","value":true},{"label":"Zurücklassen","value":false}], take, hero, "option")


## Damage to Mystique goes to the next henchman clockwise while hidden.
func redirect_villain_damage(g: GameController, amount: int) -> bool:
	if not metamorph and not g.has_threat_rule("hiding_in_plain_sight"):
		return false
	var n := g.locations.size()
	for offset in n:
		var loc: LocationState = g.locations[(g.villain.location + offset) % n]
		if loc.has_active_threat() and loc.threat.henchman:
			g.log_msg("  Der Schaden an Mystique trifft %s." % loc.threat.name)
			var left := amount
			while left > 0 and loc.has_active_threat():
				left -= 1
				if g.contribute_threat(loc, Sym.ATTACK):
					g._threat_cleared(loc)
			if left > 0:
				g.damage_villain(left)
			return true
	return false


func bam_targets(g: GameController) -> Array:
	return BamHits.only(Rules.present(g, g.villain.location))


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var loc: LocationState = Kit.location(g, ctx)
	match key:
		"bam":
			hit(g, g.villain.location, 2)
		"overflow":
			_move_kelly(g)
			g.blind_plan()
		"metamorph":
			metamorph = true
			for place: LocationState in g.locations:
				if place.count(Sym.CIVILIAN) == 0:
					g.place_token(place.index, Sym.CIVILIAN)
			g.log_msg("  Metamorph · Schaden an Mystique trifft bis zum nächsten Schurkenzug den nächsten Schergen.")
		"avalanche":
			for i in [loc.index] + g.neighbors(loc.index):
				var place: LocationState = g.locations[i]
				if place.count(Sym.CIVILIAN) > 0:
					Kit.discard_civilians(g, place, 1)
				else:
					g._add_steps([hit.bind(g, i, 1)])
		"destiny":
			var choose := func(prevent: bool) -> void:
				if prevent:
					g.blind_plan()
				else:
					_move_kelly(g)
			g.ask("Destiny · Senator Kelly zieht weiter", [{"label":"Senator Kelly bewegen lassen","value":false},
				{"label":"Masterplan verdeckt anlegen","value":true}], choose, null, "option")
		"pyro":
			for i in [loc.index] + g.neighbors(loc.index):
				g._add_steps([hit.bind(g, i, 1)])
		"toad":
			var toad := loc.threat
			var distance := Rules.next_location(g, loc.index, func(l: LocationState) -> bool: return not l.has_active_threat())
			var place := loc
			if distance > 0 and distance < g.locations.size():
				place = g.locations[(loc.index + distance) % g.locations.size()]
				loc.threat = null
				place.threat = toad
				g.log_msg("  Toad springt nach %s." % place.name)
			g._add_steps([hit.bind(g, place.index, 1)])


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	return "KELLY  %s" % g.locations[kelly].name.to_upper()


func board_markers(_g: GameController) -> Array:
	return [{"location": kelly, "art": "senator_kelly"}]
