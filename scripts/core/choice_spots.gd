class_name ChoiceSpots
extends RefCounted
## Where on the table the options of a question lie, so that a view can let the player click
## the thing itself instead of a line in a list. No rule reads any of this.
##
## The place follows from the value of an option. A rule file only helps where the value does
## not tell: `location` in the option (which location a "thug" stands on) and `target` (the
## threat there is meant, not the location). The question itself may carry `deed`, what the
## answer does to the place (move, harm, help), `effect`, the same in a few words, and
## `question`, how to ask while the player sees where the answers are.

const MOVE := "move"
const HARM := "harm"
const HELP := "help"
## Targets that are no figure: the location itself, a token, the threat card, the crisis.
const PLACE := "place"
const THREAT := "threat"
const CRISIS := "crisis"
const VILLAIN := "villain"
## In the picture of an answer: drawing cards, and a civilian with a crisis token.
const CARD := "card"
const MARKED := "marked"
const PICTURES := [Sym.MOVE, Sym.ATTACK, Sym.HEROIC, Sym.WILD, Sym.CIVILIAN, Sym.THUG, Sym.DOOMBOT, MARKED, THREAT, CARD]
## Kinds of targets and actions in the rule files and what stands for them on the table.
const PIECES := {
	"thug": Sym.THUG, "attack_thug": Sym.THUG, "rescue": Sym.CIVILIAN,
	"henchman": THREAT, "threat": THREAT, "crisis": CRISIS, "clear_crisis": CRISIS,
	"villain": VILLAIN, "attack_villain": VILLAIN, "heroic_hit": VILLAIN, "hostage": VILLAIN, "free_hostage": VILLAIN,
}
## Figures by id, "six/kraven"; an open weak spot of the Sinister Six is on its figure.
const FIGURES := {"six": "six", "weak": "six", "six_attack": "six", "weak_spot": "six",
	"rider": "rider", "attack_rider": "rider", "companion": "companion", "attack_companion": "companion"}
## Done to the villain, but for somebody he holds.
const KIND := ["hostage", "free_hostage"]


static func harm(effect := "") -> Dictionary:
	return {"deed": HARM, "effect": effect}


static func help(effect := "") -> Dictionary:
	return {"deed": HELP, "effect": effect}


## Somebody is moved; `question` as in special_attack().
static func move(question := "") -> Dictionary:
	return {"deed": MOVE} if question.is_empty() else {"deed": MOVE, "question": question}


static func attacks(amount: int) -> Dictionary:
	return harm("1 Angriff" if amount == 1 else "%d Angriffe" % amount)


static func heroics(amount: int) -> Dictionary:
	return help("1 Heldentat" if amount == 1 else "%d Heldentaten" % amount)


## A special attack of the active hero, dealt one hit after the other or (`single`) at once.
static func special_attack(amount: int, single := false) -> Dictionary:
	return attacks(amount if single else 1).merged({"question": _rest("Wen greifst du an?", 1 if single else amount)})


static func special_heroic(amount: int) -> Dictionary:
	return {"question": _rest("Wofür nutzt du die Heldentat?", amount)}


static func _rest(question: String, amount: int) -> String:
	return question if amount <= 1 else "%s Noch %d" % [question, amount]


## `target` of an option whose value does not tell which hero it means.
static func hero(h: HeroState) -> String:
	return "hero/%d" % h.index


## Marks options whose values name pieces ("thug", "villain", "six/kraven") with the location.
static func at(location: int, options: Array) -> Array:
	for option: Dictionary in options:
		option.location = location
	return options


## For every option of the open question {"location", "target", "slot", "deed"}, or {} for one
## that has no place on the table ("Fertig"). `slot` is -1 unless one certain token is meant.
static func read(g: GameController) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	for option: Dictionary in g.pending.get("options", []):
		var spot := _find(g, option)
		if not spot.is_empty():
			spot.deed = _deed(g, option, spot)
		spots.append(spot)
	return spots


## What an answer without a place is about: a hero, one of PICTURES, or null for anything
## else. An option names it (`picture`) where its value does not.
static func picture(g: GameController, option: Dictionary) -> Variant:
	var value: Variant = option.get("picture", option.value)
	if value is HeroState:
		return value
	var target := str(option.get("target", ""))
	if target.begins_with("hero/"):
		return g.heroes[int(target.get_slice("/", 1))]
	return value if value is String and value in PICTURES else null


## "Fertig", "Kein Tausch": the answer that chooses nothing.
static func declines(option: Dictionary) -> bool:
	var value: Variant = option.value
	if value is String or value is Dictionary:
		return value.is_empty()
	return value == null or (value is int and value < 0)


static func _find(g: GameController, option: Dictionary) -> Dictionary:
	var value: Variant = option.value
	var kind := str(g.pending.kind)
	if option.has("target"):
		return _spot(int(option.location), str(option.target))
	if value is HeroState:
		# "Dr. Strange nimmt 2 Krisen" is a yes to a question, not the choice of a figure.
		return _hero(value) if kind in ["hero", "crisis"] else {}
	if value is Object:
		return _of_piece(g, value)
	if value is Dictionary:
		return _of_target(g, value)
	if value is String:
		if value == "self" and g.pending.get("chooser") is HeroState:
			return _hero(g.pending.chooser)
		var target := {"kind": value}
		if option.has("location"):
			target.location = option.location
		return _of_target(g, target)
	if value is int and (kind == "location" or option.has("location")):
		var index := int(option.get("location", value))
		return _spot(index, PLACE) if index >= 0 else {}
	return {}


static func _spot(location: int, target: String, slot := -1) -> Dictionary:
	return {"location": location, "target": target, "slot": slot}


static func _hero(h: HeroState) -> Dictionary:
	return _spot(h.location, hero(h))


static func _of_piece(g: GameController, piece: Object) -> Dictionary:
	if piece is LocationState:
		return _spot(piece.index, CRISIS if g.pending.kind == "crisis" else PLACE)
	if piece is VillainState:
		return _spot(piece.location, VILLAIN) if piece.in_play else {}
	if piece is VillainCompanion:
		return _spot(piece.location, "companion/" + piece.id)
	if piece is SixEncounter.Member:
		return _spot(piece.location, "six/" + piece.id)
	if piece is ThreatCard:
		if g.riders and g.riders.pawns.has(piece.id):
			return _spot(int(g.riders.pawns[piece.id]), "rider/" + piece.id)
		for loc: LocationState in g.locations:
			if loc.threat == piece:
				return _spot(loc.index, THREAT)
	return {}


## {"kind", "location", "id", "slot"}: a target of an effect or a whole action.
static func _of_target(g: GameController, value: Dictionary) -> Dictionary:
	if value.get("loc") is LocationState:
		return _spot(value.loc.index, Sym.CIVILIAN, int(value.slot))
	var kind := str(value.get("kind", ""))
	var group := str(FIGURES.get(kind.get_slice("/", 0), ""))
	if kind == "henchman" and g.riders:
		group = "rider"
	if not group.is_empty():
		var id := kind.get_slice("/", 1) if "/" in kind else str(value.get("id", ""))
		return _of_figure(g, group, id, int(value.get("location", -1)))
	if not PIECES.has(kind):
		return {}
	if not value.has("location"):
		return _of_piece(g, g.villain) if PIECES[kind] == VILLAIN else {}
	return _spot(int(value.location), PIECES[kind], int(value.get("slot", -1))).merged({"deed": HELP} if kind in KIND else {})


static func _of_figure(g: GameController, group: String, id: String, location: int) -> Dictionary:
	if group == "six" and g.six and g.six.members.has(id):
		location = g.six.members[id].location
	elif group == "rider" and g.riders:
		if id.is_empty() and location >= 0:
			# "Reiter" stands for all of them there; the next question asks which one.
			for rider: ThreatCard in g.riders.at(location):
				id = rider.id
				break
		location = int(g.riders.pawns.get(id, -1))
	return _spot(location, "%s/%s" % [group, id]) if location >= 0 and not id.is_empty() else {}


## What the answer does there: as the rule file says, otherwise what is usual for the target.
static func _deed(g: GameController, option: Dictionary, spot: Dictionary) -> String:
	for source: Dictionary in [option, g.pending, spot]:
		if source.has("deed"):
			return str(source.deed)
	match str(spot.target):
		PLACE:
			return MOVE
		Sym.CIVILIAN, CRISIS:
			return HELP
		THREAT:
			var threat: ThreatCard = g.locations[spot.location].threat
			return HARM if threat != null and threat.henchman else HELP
	return HELP if str(spot.target).begins_with("hero/") else HARM
