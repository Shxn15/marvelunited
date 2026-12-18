extends RefCounted
## Short explanations of game terms (data/rules.json "terms") for the text a player
## is reading: a threat, a location, a special card. found() returns the terms that
## occur in a text; a term may list extra spellings in "match" (lower case).

const RULES := "res://data/rules.json"
const LIMIT := 3

static var _terms: Array = []


static func terms() -> Array:
	if _terms.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RULES))
		if parsed is Dictionary:
			for t: Dictionary in parsed.get("terms", []):
				var keys: Array = [str(t.term).to_lower()]
				keys.append_array(t.get("match", []))
				_terms.append({"term": str(t.term), "text": str(t.text), "keys": keys})
	return _terms


## Terms in `text`, in the order they appear, at most `limit`; `skip` names terms to leave out.
## A term found only inside a longer one ("Joker" in "Joker-Marker") is left out.
static func found(text: String, limit := LIMIT, skip: Array = []) -> Array:
	var lower := text.to_lower()
	var hits: Array = []
	for t: Dictionary in terms():
		if t.term in skip:
			continue
		var at := -1
		var length := 0
		for key: String in t.keys:
			var i := lower.find(key)
			if i >= 0 and (at < 0 or i < at or (i == at and key.length() > length)):
				at = i
				length = key.length()
		if at >= 0:
			hits.append({"term": t.term, "text": t.text, "at": at, "end": at + length})
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.at < b.at or (a.at == b.at and a.end > b.end))
	var kept: Array = []
	for hit: Dictionary in hits:
		if kept.is_empty() or hit.at >= kept[-1].end or hit.end > kept[-1].end:
			kept.append(hit)
	return kept.slice(0, limit)


## "Term: explanation" lines for the terms in `text`, or "".
static func lines(text: String, limit := LIMIT, skip: Array = []) -> String:
	return "\n".join(found(text, limit, skip).map(func(t: Dictionary) -> String: return "%s: %s" % [t.term, t.text]))


## The explanation of one term, or "".
static func explain(term: String) -> String:
	for t: Dictionary in terms():
		if t.term == term:
			return t.text
	return ""
