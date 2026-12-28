extends RefCounted
## What all phones see of the table: the places with everything on them, the villain, the missions and
## who stands where. What a place does at the end of a turn stays a secret here as well as on the TV
## (EndSecrets).

const Media := preload("res://scripts/tv/media.gd")
const ICONS := {"train_hope": "move_sticker"}
const LINES := 26

var _media: Media
## Picture -> where the head is on it, for all that are named.
var faces := {}


func _init(media: Media) -> void:
	_media = media


## Somebody with a face; remembers where that is on his picture.
func person(id: String, foe := false) -> Dictionary:
	var name := _media.figure(id)
	if not faces.has(name):
		faces[name] = VillainFaces.box(id).slice(0, 4) if foe and VillainFaces.box(id) != VillainFaces.USUAL else Media.head_box(id)
	return {"fig": name, "foe": foe}


func state(g: GameController) -> Dictionary:
	var result := {"places": [], "missions": [], "heroes": [], "foe": _foe(g), "turned": _turned(g)}
	for loc: LocationState in g.locations:
		result.places.append(_place(g, loc))
	for hero: HeroState in g.heroes:
		var one := person(hero.id)
		one.merge({"i": hero.index, "name": hero.name, "at": hero.location, "cards": hero.hand.size(), "deck": hero.deck.size(), "ko": hero.knocked_out(), "out": hero.eliminated, "away": hero.away})
		result.heroes.append(one)
	for mission: Dictionary in g.missions:
		result.missions.append({"name": mission.name, "icon": ICONS.get(mission.counter, mission.counter), "done": mission.progress, "of": mission.slots})
	return result


## How far the ring is turned on the TV, in places (BoardView._angle()).
static func _turned(g: GameController) -> float:
	return -float(g.sentinels.origin) if g.sentinels and not g.sentinels.challenge else 0.5


func _foe(g: GameController) -> Dictionary:
	var v := g.villain
	var id := v.id
	if g.six != null:
		id = g.six.members.keys()[0]
	elif g.prelude != null:
		id = "horsemen/" + str(g.prelude.stages[g.prelude.current].id)
	var foe := person(id, true)
	foe.merge({"name": v.name, "plans": v.deck.size(), "at": v.location if v.in_play and g.six == null else -1})
	if g.six != null:
		foe.life = [v.health, 6]
	elif not v.invulnerable:
		foe.life = [v.health, v.max_health]
	if v.plot_max > 0:
		foe.plot = [v.plot_name, v.plot_value, v.plot_max]
	elif v.ko_limit > 0:
		foe.plot = ["K.O.", v.ko_count, v.ko_limit]
	foe.next = [g.hero_cards_since_villain, g.effective_villain_interval()]
	foe.bam = v.bam_text
	foe.overflow = v.overflow_text
	return foe


# ---------------------------------------------------------------- a place

func _place(g: GameController, loc: LocationState) -> Dictionary:
	var place := {"id": loc.id, "name": loc.name, "img": _media.place(loc), "things": things(g, loc), "heads": [],
		"free": loc.free_slots(), "end": "", "secret": EndSecrets.hides(loc)}
	if not place.secret:
		place.end = loc.end_of_turn_text
		place.open = loc.end_of_turn_available()
	if g.chaos.at(g, loc.index):
		place.chaos = true
	if loc.has_active_threat():
		place.threat = _threat(loc.threat)
	for foe: Dictionary in foes_at(g, loc.index):
		place.heads.append(foe)
	for hero: HeroState in g.heroes_at(loc.index):
		if not hero.eliminated:
			var head := person(hero.id)
			head.i = hero.index
			head.ko = hero.ko
			place.heads.append(head)
	return place


func _threat(threat: ThreatCard) -> Dictionary:
	var told := {"name": threat.name, "when": threat.trigger_text(), "text": threat.text}
	if threat.henchman:
		told.life = [threat.remaining_health(), int(threat.requirements.get(Sym.ATTACK, 0))]
	else:
		told.need = []
		for symbol: String in threat.requirements:
			told.need.append([symbol, int(threat.progress.get(symbol, 0)), int(threat.requirements[symbol])])
	return told


## Every enemy figure at a place, with the name of it that actions use ("villain", "six/kraven").
func foes_at(g: GameController, index: int) -> Array:
	var found := []
	if g.six != null:
		for member: SixEncounter.Member in g.six.at(index):
			found.append(_figure(member.id, "six/" + member.id, member.name, member.health))
		return found
	if g.villain.in_play and g.villain.location == index:
		var id: String = "horsemen/" + str(g.prelude.stages[g.prelude.current].id) if g.prelude != null else g.villain.id
		found.append(_figure(id, "villain", g.villain.name, -1 if g.villain.invulnerable else g.villain.health))
	for c: VillainCompanion in g.figures_at(index):
		found.append(_figure(c.art, "companion/" + c.id, c.name, c.health))
	if g.riders != null:
		for rider: ThreatCard in g.riders.at(index):
			found.append(_figure("horsemen/" + rider.id, "rider/" + rider.id, rider.name, rider.remaining_health()))
	return found


func _figure(id: String, on: String, name: String, life: int) -> Dictionary:
	var one := person(id, true)
	one.merge({"on": on, "name": name})
	if life >= 0:
		one.life = life
	return one


## What lies at a place and can be aimed at: people, the threat, a crisis. The figures are in "heads".
func things(g: GameController, loc: LocationState) -> Array:
	var found := []
	for slot in loc.tokens.size():
		var thing := {"on": "slot/%d" % slot, "pic": loc.tokens[slot], "name": Sym.label(loc.tokens[slot])}
		if slot in loc.marked_slots:
			thing.marked = true
		found.append(thing)
	if loc.has_active_threat():
		var threat := {"on": "threat", "name": loc.threat.name, "pic": _media.henchman(loc.threat) if loc.threat.henchman else "threat"}
		if loc.threat.henchman:
			threat.life = loc.threat.remaining_health()
		found.append(threat)
	elif loc.hidden_threat != null:
		found.append({"on": "hidden", "name": "Verdeckte Gefahr", "pic": "threat"})
	var crises := int(g.crisis_tokens.get(loc, 0))
	if crises > 0:
		found.append({"on": "crisis", "name": "Krise", "pic": "crisis", "many": crises})
	for token: Dictionary in PlaceTokens.at(g, loc):
		found.append({"on": "token/" + str(token.key), "name": token.name, "pic": token.art if not token.art.is_empty() else "heroic_sticker", "many": token.count})
	return found


# ---------------------------------------------------------------- the log

## The last turns as short sentences, the newest first.
func story(g: GameController) -> Array:
	var turns := []
	var lines := 0
	var sections := MatchLog.sections(g.log_lines)
	for i in range(sections.size() - 1, -1, -1):
		var section: MatchLog.Section = sections[i]
		var turn := {"title": section.title, "kind": section.kind, "lines": []}
		for hero: HeroState in g.heroes:
			if section.actor == hero.name:
				turn.merge(person(hero.id))
		if section.kind == "villain":
			turn.fig = _foe(g).fig
			turn.foe = true
		for entry: MatchLog.Entry in section.entries:
			turn.lines.append([entry.text, entry.tone, entry.symbols])
		lines += turn.lines.size()
		turns.append(turn)
		if lines > LINES:
			break
	return turns
