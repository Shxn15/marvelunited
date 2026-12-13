class_name LocationState
extends RefCounted
## Ein Ort im Ring. Index steigt im Uhrzeigersinn.

var index := 0
var id := ""
var name := ""
var slots := 4
var start_tokens: Array = []
var tokens: Array = []  # Sym.CIVILIAN / Sym.THUG
var threat: ThreatCard = null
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
	l.end_of_turn_text = str(eot.get("text", ""))
	l.end_of_turn_effects = eot.get("effects", []).duplicate(true)
	l.texture = str(d.get("texture", ""))
	l.model = str(d.get("model", ""))
	return l


func count(token: String) -> int:
	return tokens.count(token)


func free_slots() -> int:
	return slots - tokens.size()


## Platziert einen Marker. false = kein Platz (Ueberlauf).
func add_token(token: String) -> bool:
	if free_slots() <= 0:
		return false
	tokens.append(token)
	return true


func remove_token(token: String, slot := -1) -> bool:
	var i := tokens.find(token) if slot < 0 else slot
	if i < 0 or i >= tokens.size() or tokens[i] != token:
		return false
	tokens.remove_at(i)
	return true


func has_active_threat() -> bool:
	return threat != null and threat.is_active()


func has_passive(p: String) -> bool:
	return has_active_threat() and threat.passives.has(p)


## Der Zugende-Effekt ist nur nutzbar, wenn keine aktive Bedrohung ihn verdeckt.
func end_of_turn_available() -> bool:
	return not has_active_threat() and not end_of_turn_effects.is_empty()
