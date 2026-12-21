class_name PhoenixVillain
extends VillainBehaviour
## What Colossus, Cyclops, Emma Frost, Magik and Namor share as the Phoenix Five
## (scripts/core/villains/<id>_phoenix.gd extend this class):
##   - Train Hope replaces the Defeat Thugs mission: a move plus an attack action in one
##     turn add one pair of tokens; three pairs complete it. Thugs can still be defeated.
##     Plan B (a challenge) brings its own missions and keeps them.
##   - A K.O. adds a face-down master plan instead of a BAM!.
##   - Campaign (scenario.phoenix, phoenix_campaign.gd): for every villain defeated before,
##     one more health, one random threat becomes a Phoenix Force card (never at the
##     heroes' start) and that villain's BAM! joins in, the latest one first.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const TRAIN := "train_hope"
const PAIRS := 3

## Villains defeated earlier in this campaign, first one first.
var defeated: Array = []
## Colossus' BAM!: the first damage of every hero turn is ignored until the next villain turn.
var armored := false


static func register_shared(library: EffectLibrary) -> void:
	library.register_action(TRAIN, _train_offers, _train, "Hope trainieren")


static func _train_offers(g: GameController) -> Array:
	if g.phase != GameController.Phase.HERO_ACTIONS or g.is_busy():
		return []
	if not g.missions.any(func(m: Dictionary) -> bool: return m.counter == TRAIN and not m.complete):
		return []
	if HeroActions.barred(g, Sym.MOVE) or HeroActions.barred(g, Sym.ATTACK):
		return []
	var missing := maxi(0, 1 - g.remaining(Sym.MOVE)) + maxi(0, 1 - g.remaining(Sym.ATTACK))
	if missing > g.remaining(Sym.WILD):
		return []
	return [{"kind": TRAIN, "symbol": Sym.ATTACK, "label": "Hope trainieren · Bewegung + Angriff"}]


static func _train(g: GameController, _action: Dictionary) -> void:
	if _train_offers(g).is_empty():
		return
	# A saved marker pays before a printed joker, so no joker is wasted.
	HeroActions._pay(g, Sym.MOVE, false, true)
	HeroActions._pay(g, Sym.ATTACK, false, true)
	g.log_msg("  %s trainiert Hope." % g.active_hero().name)
	g._mission_progress(TRAIN, g.active_hero().location, -1)


func setup(g: GameController, _threats: Array, start: int) -> void:
	for m: Dictionary in g.missions:
		if m.counter == Sym.THUG and not g.challenges.plan_b:
			m.merge({"id": TRAIN, "name": "Hope trainieren", "counter": TRAIN, "slots": PAIRS}, true)
	if not PhoenixCampaign.active(g):
		return
	defeated = PhoenixCampaign.defeated(g.scenario.phoenix).duplicate()
	g.log_msg("Phoenix Five · Kampf %d von 5." % PhoenixCampaign.battle(g))
	if defeated.is_empty():
		return
	g.villain.max_health += defeated.size()
	g.villain.health = g.villain.max_health
	for id: String in defeated:
		# The only special rule that stays with the heroes: how crisis tokens are played.
		if g.villain.hero_crisis_play.is_empty():
			g.villain.hero_crisis_play = str(g.db.villains[id].get("hero_crisis_play", ""))
	_place_force(g, start)


## One random threat per defeated villain becomes a random Phoenix Force card. At the
## heroes' start it swaps places with the next regular threat clockwise.
func _place_force(g: GameController, start: int) -> void:
	var force := PhoenixCampaign.force_cards(g.db).duplicate()
	g._shuffle(force)
	var places: Array = range(g.locations.size())
	g._shuffle(places)
	var burning := places.slice(0, defeated.size())
	for i in burning.size():
		g.locations[burning[i]].threat = ThreatCard.from_dict(force[i], g.heroes.size())
	if burning.has(start):
		var step := Rules.next_location(g, start, func(l: LocationState) -> bool: return l.index not in burning)
		var other: LocationState = g.locations[(start + step) % g.locations.size()]
		var fire: ThreatCard = g.locations[start].threat
		g.locations[start].threat = other.threat
		other.threat = fire
	g.log_msg("  Phoenix Force · %d Bedrohung(en) ersetzt." % burning.size())


## The BAM! lines of the villains defeated before, latest first.
func inherited_bams(g: GameController) -> Array:
	var result := []
	for i in range(defeated.size() - 1, -1, -1):
		var data: Dictionary = g.db.villains[defeated[i]]
		result.append({"id": defeated[i], "name": data.name, "text": data.bam.text, "effects": data.bam.effects})
	return result


func on_knock_out(g: GameController, _hero: HeroState) -> bool:
	g.blind_plan()
	return true


func on_villain_turn(_g: GameController) -> void:
	armored = false


func ignores_first_damage(_g: GameController) -> bool:
	return armored


func henchmen_ignore_first_damage(_g: GameController) -> bool:
	return false


func has_hud_counter() -> bool:
	return true


func hud_counter(g: GameController) -> String:
	var parts := PackedStringArray()
	if armored:
		parts.append("SCHILD")
	if g.villain.ko_limit > 0:
		parts.append("K.O. %d/%d" % [g.villain.ko_count, g.villain.ko_limit])
	if PhoenixCampaign.active(g):
		parts.append("KAMPF %d/5" % PhoenixCampaign.battle(g))
	return "  ·  ".join(parts)


## More health than at the start is allowed.
static func gain_health(g: GameController, amount: int, reason: String) -> void:
	if amount <= 0:
		return
	g.villain.health += amount
	g.villain.max_health = maxi(g.villain.max_health, g.villain.health)
	var message := "%s erhält %d Leben (%d)." % [g.villain.name, amount, g.villain.health]
	g.log_msg("  %s · %s" % [reason, message])
	g.cue({"kind": "notice", "title": reason, "message": message})
