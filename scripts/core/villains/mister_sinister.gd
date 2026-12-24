extends VillainBehaviour
## Mister Sinister collects DNA samples. The heroes share 12 at the start; a hero without
## any has blank specials. BAM!, overflow and Genius Geneticist take samples from heroes;
## at 9 collected samples the heroes lose. Master Manipulator shrinks big hands.

const Kit := preload("res://scripts/core/expansion_villain_effects.gd")
const Rules := preload("res://scripts/core/villain_rules.gd")
const TOTAL := 12
const PLOT := 9

var dna := {}
var collected := 0


func setup(g: GameController, _threats: Array, _start: int) -> void:
	var share := int(TOTAL / maxi(1, g.heroes.size()))
	for h: HeroState in g.heroes:
		dna[h] = share
	g.log_msg("  Jeder Held erhält %d DNA-Proben." % share)


func samples(h: HeroState) -> int:
	return int(dna.get(h, 0))


func blocks_specials(_g: GameController, hero: HeroState) -> bool:
	return hero != null and samples(hero) == 0


## Mister Sinister takes one sample from `h`.
func take(g: GameController, h: HeroState) -> void:
	if g.game_over or samples(h) <= 0:
		return
	dna[h] = samples(h) - 1
	collected += 1
	g.log_msg("  Mister Sinister nimmt %s eine DNA-Probe ab (%d/%d)." % [h.name, collected, PLOT])
	g.cue({"kind":"notice", "title":"DNA-Probe", "message":"%s verliert eine DNA-Probe (%d/%d)." % [h.name, collected, PLOT]})
	if collected >= PLOT:
		g._lose("Mister Sinister hat %d DNA-Proben gesammelt." % PLOT)


## One hero at `index` (with samples) gives one up; the players choose who.
func take_one(g: GameController, index: int) -> void:
	var options := []
	for h: HeroState in Rules.present(g, index):
		if samples(h) > 0:
			options.append({"label":"%s · %d DNA" % [h.name, samples(h)], "value":h})
	g.ask("Mister Sinister · Wer gibt eine DNA-Probe ab?", options, func(h: HeroState) -> void: take(g, h), null, "hero", ChoiceSpots.harm())


func movement_target(g: GameController, _card: MasterPlanCard) -> int:
	var has_dna := func(l: LocationState) -> bool:
		return Rules.present(g, l.index).any(func(h: HeroState) -> bool: return samples(h) > 0)
	var distance := Rules.next_location(g, g.villain.location, has_dna)
	return -1 if distance == 0 else posmod(g.villain.location + distance, g.locations.size())


func effect(g: GameController, key: String, ctx: Dictionary) -> void:
	var loc: LocationState = Kit.location(g, ctx)
	match key:
		"bam":
			for h: HeroState in g.heroes:
				if not h.ko and not h.eliminated:
					g._add_steps([_closer.bind(g, h)])
			g._add_steps([take_one.bind(g, g.villain.location)])
		"overflow":
			take_one(g, loc.index)
		"genius":
			for h: HeroState in Rules.present(g, g.villain.location):
				take(g, h)
		"manipulator":
			var done: Array = []
			for h: HeroState in g.heroes:
				# Solo heroes share one hand: it is discarded once.
				if h.ko or h.eliminated or h.hand.size() < 2 or done.any(func(hand: Array) -> bool: return is_same(hand, h.hand)):
					continue
				done.append(h.hand)
				var count := h.hand.size()
				for card in h.hand:
					h.deck.put_bottom(card)
				h.hand.clear()
				h.draw_cards(count - 1)
				g.log_msg("  Master Manipulator · %s legt %d Karten ab und zieht %d." % [h.name, count, h.hand.size()])


## BAM!: the hero moves one location closer to Mister Sinister (players pick on a tie).
func _closer(g: GameController, h: HeroState) -> void:
	if h.ko or Rules.bam_shielded(g, h):
		return
	var n := g.locations.size()
	var ahead := posmod(g.villain.location - h.location, n)
	if ahead == 0:
		return
	if ahead * 2 == n:
		var options := []
		for i in g.neighbors(h.location):
			options.append({"label":g.locations[i].name, "value":i, "location":i})
		g.ask("Mister Sinister · Wohin geht %s?" % h.name, options, func(i: int) -> void: g.move_hero(h, i), null, "location")
	else:
		g.move_hero(h, posmod(h.location + (1 if ahead * 2 < n else -1), n))


func has_hud_counter() -> bool:
	return true


func hud_counter(_g: GameController) -> String:
	return "DNA  %d/%d" % [collected, PLOT]


func board_markers(g: GameController) -> Array:
	var markers := []
	for h: HeroState in g.heroes:
		if samples(h) > 0:
			markers.append({"hero": h.index, "art": "dna", "amount": "×%d" % samples(h)})
	return markers
