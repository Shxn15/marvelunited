class_name MatchLog
extends RefCounted
## WIP "Protokoll zum Mitlesen": turns the log lines of the rules into turns with short
## sentences. It only reads; the lines themselves stay as the rules wrote them (saves, replays
## and the match history compare them). A line it does not know is shown cleaned up.

const NUMBERS := ["null", "ein", "zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht", "neun", "zehn", "elf", "zwölf"]
const TIMES := ["", "", "zweimal", "dreimal", "viermal", "fünfmal", "sechsmal"]
const SYMBOLS := {"Bewegung": Sym.MOVE, "Angriff": Sym.ATTACK, "Heldentat": Sym.HEROIC, "Joker": Sym.WILD}

static var _patterns := {}


## One line of the readable log. Equal ones next to each other become one with a number.
class Entry extends RefCounted:
	var icon := ""
	var text := ""
	## "", "bam", "bad", "good", "warn" or "quiet"
	var tone := ""
	## Symbols of a played card, shown as pictures behind the text.
	var symbols: Array[String] = []
	## How many of them, at the end, come from the card before.
	var shared := 0
	## The same in a few words, without the actor, and where ("" with a text that stands alone).
	var brief := ""
	var where := ""
	## What the played card or plan brings, for one line per turn: symbol or token -> amount.
	var gives := {}
	var kind := ""
	var place := ""
	var amount := 1

	func stamp() -> String:
		return "%s|%s|%s|%s|%s" % [icon, text, tone, ",".join(symbols), shared]


class Section extends RefCounted:
	## "setup", "hero", "villain" or "end"
	var kind := "setup"
	var title := "Spielaufbau"
	var actor := ""
	var number := 0
	var entries: Array[Entry] = []

	func stamp() -> String:
		var parts := PackedStringArray([kind, title, str(number)])
		for entry in entries:
			parts.append(entry.stamp())
		return "\n".join(parts)


## The turns of the match, oldest first.
static func sections(lines: Array) -> Array[Section]:
	var result: Array[Section] = [Section.new()]
	var turns := 0
	for raw: String in lines:
		var text := _strip(raw).strip_edges()
		if text.is_empty():
			continue
		var next := _header(text)
		if next != null:
			if next.kind != "end":
				turns += 1
				next.number = turns
			result.append(next)
			if next.kind == "hero":
				continue
		_read(result.back(), text)
	if result[0].entries.is_empty():
		result.remove_at(0)
	return result


static func _header(text: String) -> Section:
	var section := Section.new()
	var found := _match("^Zug von (.+)$", text)
	if found == null:
		found = _match("^(.+) handelt\\.$", text)
	if found != null:
		section.kind = "hero"
	else:
		found = _match("^Schurkenzug: (.+) spielt \"(.*)\"\\.$", text)
		if found != null:
			section.kind = "villain"
	if found != null:
		section.actor = found.get_string(1)
		section.title = section.actor
		return section
	found = _match("^(SIEG|NIEDERLAGE|WERTUNG):? (.*)$", text)
	if found == null:
		return null
	section.kind = "end"
	section.title = {"SIEG": "Sieg", "NIEDERLAGE": "Niederlage", "WERTUNG": "Wertung"}[found.get_string(1)]
	return section


static func _read(section: Section, text: String) -> void:
	var entry := Entry.new()
	var actor := section.actor if section.kind == "hero" else ""
	# What an action has paid says nothing the action itself does not say.
	if _match("^(\\d+ × )?(Bewegung|Angriff|Heldentat)( \\(Joker\\))*:?$", text) != null:
		return
	var last: Entry = section.entries.back() if not section.entries.is_empty() else null
	var m := _match("^Schurkenzug: (.+) spielt \"(.*)\"\\.$", text)
	if m != null:
		entry.icon = "masterplan"
		var nameless := m.get_string(2).begins_with("Masterplan ") or m.get_string(2) == m.get_string(1)
		entry.text = "%s spielt %s." % [m.get_string(1), "eine Masterplankarte" if nameless else "„%s“" % m.get_string(2)]
		entry.brief = "Spielt einen Masterplan" if nameless else "Spielt [b]„%s“[/b]" % m.get_string(2)
		section.entries.append(entry)
		return
	m = _match("^(SIEG|NIEDERLAGE|WERTUNG):? (.*)$", text)
	if m != null:
		entry.text = _tidy(m.get_string(2))
		entry.tone = "bad" if m.get_string(1) == "NIEDERLAGE" else "good"
		section.entries.append(entry)
		return
	m = _match("^(Handlanger|Doombot) in (.+) besiegt\\.$", text)
	if m != null:
		_count(section, last, "beat " + m.get_string(1), m.get_string(2), 1, "attack", "", func(n: int) -> String:
			var whom := _people(m.get_string(1), n, true)
			return "%s besiegt %s in %s." % [actor, whom, m.get_string(2)] if not actor.is_empty() \
				else "%s in %s %s besiegt." % [_upper(_people(m.get_string(1), n)), m.get_string(2), "wird" if n == 1 else "werden"])
		return
	m = _match("^Zivilist in (.+) gerettet\\.$", text)
	if m != null:
		_count(section, last, "rescue", m.get_string(1), 1, "heroic", "good", func(n: int) -> String:
			return "%s rettet %s in %s." % [actor, _people("Zivilist", n, true), m.get_string(1)] if not actor.is_empty() \
				else "%s in %s %s gerettet." % [_upper(_people("Zivilist", n)), m.get_string(1), "wird" if n == 1 else "werden"])
		return
	m = _match("^\\+(\\d+) (Handlanger|Zivilist|Doombot) in (.+)\\.$", text)
	if m != null:
		var who := m.get_string(2)
		_count(section, last, "add " + who, m.get_string(3), int(m.get_string(1)), "civilian" if who == "Zivilist" else "thug", "", func(n: int) -> String:
			return "%s %s in %s." % [_upper(_people(who, n)), "erscheint" if n == 1 else "erscheinen", m.get_string(3)])
		return
	m = _match("^Überlauf in (.+) → (.+)\\.$", text)
	if m != null:
		_count(section, last, "overflow " + m.get_string(1), m.get_string(2), 1, "overflow", "warn", func(n: int) -> String:
			return "%s ist voll. %s nach %s." % [m.get_string(1), "Es geht weiter" if n == 1 else "%s geht es weiter" % _upper(_times(n)), m.get_string(2)])
		return
	m = _match("^(Bewegung|Angriff|Heldentat)( \\(Joker\\))* auf \"(.+)\" \\((.+)\\)\\.$", text)
	if m != null:
		var symbol: String = SYMBOLS[m.get_string(1)]
		var life := _match("^LP (\\d+)/(\\d+)$", m.get_string(4))
		var rest := ""
		if life != null:
			rest = " Noch %s von %s Leben." % [life.get_string(1), life.get_string(2)] if int(life.get_string(1)) > 0 else ""
		else:
			var step := _match("(\\d+)/(\\d+)", m.get_string(4))
			rest = " %s von %s." % [step.get_string(1), step.get_string(2)] if step != null else ""
		_count(section, last, "threat " + symbol, m.get_string(3), 1, symbol, "", func(n: int) -> String:
			var often := (" " + _times(n)) if n > 1 else ""
			if life != null:
				return ("%s trifft „%s“%s." % [actor, m.get_string(3), often] if not actor.is_empty() else "„%s“ wird%s getroffen." % [m.get_string(3), often]) + rest
			return "%s auf „%s“%s." % [m.get_string(1), m.get_string(3), often] + rest)
		return
	_sentence(entry, text)
	section.entries.append(entry)


## Lines that stand for themselves.
static func _sentence(entry: Entry, text: String) -> void:
	var m := _match("^(.+) spielt \"(.*?)\" \\((.*?)\\)(?: \\+ Symbole von \"(.*)\" \\((.*?)\\))?\\.$", text)
	if m != null:
		entry.icon = "card"
		var plain := SYMBOLS.keys().any(func(word: String) -> bool: return m.get_string(2) == word) or " + " in m.get_string(2)
		entry.text = "%s spielt %s." % [m.get_string(1), "eine Karte" if plain else "„%s“" % m.get_string(2)]
		for list: String in [m.get_string(3), m.get_string(5)]:
			entry.shared = 0
			for word in list.split(" + "):
				if SYMBOLS.has(word):
					entry.symbols.append(SYMBOLS[word])
					entry.shared += 1
		for symbol in entry.symbols.slice(0, entry.symbols.size() - entry.shared):
			entry.gives[symbol] = int(entry.gives.get(symbol, 0)) + 1
		return
	m = _match("^BAM! auf Bedrohung \"(.+)\" \\((.+)\\)\\.$", text)
	if m != null:
		entry.icon = "bam"
		entry.tone = "warn"
		entry.text = "BAM! bei „%s“ in %s." % [m.get_string(1), m.get_string(2)]
		return
	m = _match("^BAM! ?(.*)$", text)
	if m != null:
		entry.icon = "bam"
		entry.tone = "bam"
		entry.text = "BAM! " + _tidy(m.get_string(1))
		return
	m = _match("^Bedrohung \"(.+)\" beseitigt! Ortseffekt von (.+) ist frei\\.$", text)
	if m != null:
		entry.icon = "check"
		entry.tone = "good"
		entry.text = "Bedrohung „%s“ ist beseitigt. %s ist wieder frei." % [m.get_string(1), m.get_string(2)]
		return
	m = _match("^Mission erfuellt: (.+)!$", text)
	if m != null:
		entry.icon = "check"
		entry.tone = "good"
		entry.text = "Mission geschafft: %s!" % m.get_string(1)
		return
	m = _match("^(.+) bewegt sich(?: \\d+ Ort\\(e\\))? nach (.+?)( \\(Joker\\))*\\.$", text)
	if m != null:
		entry.icon = "move"
		entry.text = "%s geht nach %s." % [m.get_string(1), m.get_string(2)]
		entry.brief = "Geht nach [b]%s[/b]" % m.get_string(2)
		return
	m = _match("^(.+) erleidet (\\d+) Schaden(?: \\((\\d+)/(\\d+)\\))?\\.$", text)
	if m != null:
		entry.icon = "life"
		entry.tone = "bad" if m.get_string(3).is_empty() else ""
		entry.text = "%s erleidet %s Schaden.%s" % [m.get_string(1), m.get_string(2),
			" Noch %s von %s Leben." % [m.get_string(3), m.get_string(4)] if not m.get_string(3).is_empty() else ""]
		return
	m = _match("^Spezialeffekt: (.+)$", text)
	if m != null:
		entry.icon = "special"
		entry.text = _tidy(m.get_string(1))
		return
	entry.text = _tidy(text)
	if text.begins_with("Ortseffekt"):
		entry.icon = "place"
	elif text.begins_with("Überlauf"):
		entry.icon = "overflow"
		entry.tone = "warn"
	elif "Krise" in text:
		entry.icon = "crisis"
	elif "K.O." in text or "scheidet aus" in text:
		entry.icon = "life"
		entry.tone = "bad"
	elif text.begins_with("Kein Held"):
		entry.tone = "quiet"
	elif " zieht " in text or " legt " in text or "Handkarte" in text:
		entry.icon = "card"


## Adds to the entry before when it says the same of the same place.
static func _count(section: Section, last: Entry, kind: String, place: String, amount: int, icon: String, tone: String, wording: Callable) -> void:
	var entry := last
	if last != null and last.kind == kind and last.place == place:
		last.amount += amount
	else:
		entry = Entry.new()
		entry.kind = kind
		entry.place = place
		entry.amount = amount
		entry.icon = icon
		entry.tone = tone
		section.entries.append(entry)
	entry.text = wording.call(entry.amount)
	entry.brief = brief_of(kind, entry.amount)
	entry.where = place if not entry.brief.is_empty() else ""
	if kind.begins_with("add "):
		entry.gives = {{"Handlanger": Sym.THUG, "Zivilist": Sym.CIVILIAN, "Doombot": Sym.DOOMBOT}[kind.get_slice(" ", 1)]: entry.amount}


static func brief_of(kind: String, amount: int) -> String:
	var who := kind.get_slice(" ", 1)
	match kind.get_slice(" ", 0):
		"beat":
			return "[b]%d %s[/b] besiegt" % [amount, _plural(who, amount)]
		"rescue":
			return "[b]%d %s[/b] gerettet" % [amount, _plural("Zivilist", amount)]
		"add":
			return "[b]%d %s[/b] %s" % [amount, _plural(who, amount), "erscheint" if amount == 1 else "erscheinen"]
	return ""


static func _plural(who: String, n: int) -> String:
	return who if n == 1 else {"Zivilist": "Zivilisten", "Doombot": "Doombots"}.get(who, who)


## "zwei Zivilisten"; `whom` for the one something is done to ("einen Zivilisten").
static func _people(who: String, n: int, whom := false) -> String:
	var number: String = NUMBERS[n] if n < NUMBERS.size() else str(n)
	if n == 1:
		return ("einen " if whom else "ein ") + ("Zivilisten" if whom and who == "Zivilist" else who)
	return "%s %s" % [number, {"Zivilist": "Zivilisten", "Doombot": "Doombots"}.get(who, who)]


static func _times(n: int) -> String:
	return TIMES[n] if n < TIMES.size() else "%d Mal" % n


static func _upper(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## Endings in brackets, straight quotes and old spellings of the rule texts.
static func _tidy(text: String) -> String:
	var result := text
	for found in _regex("\\b(\\d+) (\\p{L}+)\\((\\p{L}+)\\)").search_all(text):
		var word := found.get_string(2) + (found.get_string(3) if int(found.get_string(1)) != 1 else "")
		result = result.replace(found.get_string(0), "%s %s" % [found.get_string(1), word])
	result = _regex("\"([^\"]*)\"").sub(result, "„$1“", true)
	for pair: Array in [["erhaelt", "erhält"], ["naechst", "nächst"], ["erfuellt", "erfüllt"]]:
		result = result.replace(pair[0], pair[1])
	return _upper(result)


static func _strip(text: String) -> String:
	return _regex("\\[/?(?:b|i|color)(?:=[^\\]]*)?\\]").sub(text, "", true)


static func _match(pattern: String, text: String) -> RegExMatch:
	return _regex(pattern).search(text)


static func _regex(pattern: String) -> RegEx:
	if not _patterns.has(pattern):
		_patterns[pattern] = RegEx.create_from_string(pattern)
	return _patterns[pattern]
