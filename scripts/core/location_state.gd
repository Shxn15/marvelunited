class_name LocationState
extends RefCounted
## Ein Ort im Ring. Index steigt im Uhrzeigersinn.

var index := 0
var id := ""
var name := ""
var slots := 4
var extra_slots := 0
var start_tokens: Array = []
var tokens: Array = []  # Sym.CIVILIAN / Sym.THUG / Sym.DOOMBOT
var threat: ThreatCard = null
var plan_number := 0
## Bomb tokens that go off at the start of the next villain turn.
var bombs := 0
## Spider-Bots of Superior Spider-Man, as a hero or as the villain.
var spider_bots := 0
## Heroic tokens lying here (Sims Tower): each stops 1 damage to a hero here.
var shelter := 0
## A rule that holds here all the time, beside the end-of-turn effect.
var permanent_text := ""
## What it does to a hero who starts the turn here: {"rule":"ignore_symbol"} or
## {"rule":"skip_draw", "hand": from this many cards on} (multiverse_locations.gd).
var hero_starts: Dictionary = {}
var marked_slots: Array[int] = []
var blocked_slots := 0
var end_blocked := false
var occupied := false
var hidden_threat: ThreatCard
var armor := 0
var mandatory := false
var exchange_after := 0
var end_of_turn_text := ""
var end_of_turn_effects: Array = []
var texture := ""
var model := ""


static func from_dict(d: Dictionary, p_index: int) -> LocationState:
	var l := LocationState.new()
	l.index = p_index
	l.id = str(d.get("id", ""))
	l.name = str(d.get("name", l.id))
	l.slots = int(d.get("slots", 4))
	l.start_tokens = d.get("start", []).duplicate()
	var eot: Dictionary = d.get("end_of_turn", {})
	l.armor = int(d.get("armor", 0))
	l.exchange_after = int(d.get("exchange_after", 0))
	l.mandatory = bool(eot.get("mandatory", false))
	l.end_of_turn_text = str(eot.get("text", ""))
	l.end_of_turn_effects = eot.get("effects", []).duplicate(true)
	l.shelter = int(d.get("shelter", 0))
	l.permanent_text = str(d.get("permanent_text", ""))
	l.hero_starts = d.get("hero_starts", {}).duplicate()
	l.texture = str(d.get("texture", ""))
	l.model = str(d.get("model", ""))
	return l


func count(token: String) -> int:
	return tokens.count(token) + (tokens.count(Sym.DOOMBOT) if token == Sym.THUG else 0)


## Keep the actual piece for art and supply. A rule asking for a thug accepts both.
func matches(slot: int, token: String) -> bool:
	return slot >= 0 and slot < tokens.size() and (tokens[slot] == token or (token == Sym.THUG and tokens[slot] == Sym.DOOMBOT))


func find_token(token: String) -> int:
	var slot := tokens.find(token)
	if slot < 0 and token == Sym.THUG:
		slot = tokens.find(Sym.DOOMBOT)
		# One without a crisis token is the easier one.
		for i in tokens.size():
			if tokens[i] == Sym.DOOMBOT and i not in marked_slots:
				return i
	return slot


## The people under a crisis token, as the windows name them.
func marked_text() -> String:
	var bots := marked_slots.filter(func(slot: int) -> bool: return matches(slot, Sym.DOOMBOT)).size()
	var parts := []
	if bots < marked_slots.size():
		parts.append("Markierte Zivilisten ×%d" % (marked_slots.size() - bots))
	if bots > 0:
		parts.append("Gepanzerte Doombots ×%d" % bots)
	return " · ".join(parts)


func free_slots() -> int:
	return slots - tokens.size() - blocked_slots


## Platziert einen Marker. false = kein Platz (Ueberlauf).
func add_token(token: String) -> bool:
	if free_slots() <= 0:
		return false
	tokens.append(Sym.THUG if token == Sym.CIVILIAN and has_passive("corrupt") else token)
	return true


func remove_token(token: String, slot := -1) -> bool:
	var i := find_token(token) if slot < 0 else slot
	if not matches(i, token):
		return false
	tokens.remove_at(i)
	marked_slots.erase(i)
	for k in marked_slots.size():
		if marked_slots[k] > i:
			marked_slots[k] -= 1
	return true


func has_active_threat() -> bool:
	return threat != null and threat.is_active()


func has_passive(p: String) -> bool:
	return has_active_threat() and threat.passives.has(p)


## Der Zugende-Effekt ist nur nutzbar, wenn keine aktive Bedrohung ihn verdeckt.
func end_of_turn_available() -> bool:
	return not occupied and hidden_threat == null and not end_blocked and not has_active_threat() and not end_of_turn_effects.is_empty()


func convert_civilians() -> void:
	if has_passive("corrupt"):
		for slot in tokens.size():
			if tokens[slot] == Sym.CIVILIAN:
				tokens[slot] = Sym.THUG
