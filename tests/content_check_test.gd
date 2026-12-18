extends SceneTree
## Checks all content in data/ before it reaches a match, so a new hero, villain,
## location or map fails here with a readable message instead of in play:
## ids, card counts, symbols, art paths, registered effect ops, health per team
## size, location slots and start tokens, map scenes, that every hero rule file in
## scripts/core/heroes/ is listed in HeroEffects.HERO_RULES and every villain rule
## file with ops in VillainEffects.VILLAIN_RULES, and that data and code name only
## the passives listed in scripts/core/passives.gd.

var db := ContentDB.new()
var library := EffectLibrary.new()
var errors: Array = []


func _init() -> void:
	db.load_all()
	_heroes()
	_villains()
	_locations()
	_maps()
	_rule_files()
	_passives_in_code("res://scripts")
	for e in errors:
		printerr("INHALT: ", e)
	print("Geprüft: %d Helden, %d Schurken, %d Orte, %d Karten" % [db.heroes.size(), db.villains.size(), db.locations.size(), db.maps.size()])
	if errors.is_empty():
		print("CONTENT_CHECK_OK")
	quit(0 if errors.is_empty() else 1)


func _fail(text: String) -> void:
	errors.append(text)


func _ops(owner: String, effects: Array) -> void:
	for e in effects:
		if not e is Dictionary or not library.has_op(str(e.get("op", ""))):
			_fail("%s: unbekannter Effekt %s" % [owner, e])
		elif e.has("if_none"):
			_ops(owner, e.if_none)


func _art(owner: String, path: String) -> void:
	if path.is_empty() or not ResourceLoader.exists(path):
		_fail("%s: Bild fehlt (%s)" % [owner, path])


func _heroes() -> void:
	var card_ids := {}
	for id: String in db.heroes:
		var h: Dictionary = db.heroes[id]
		for key in ["name", "deck"]:
			if not h.has(key):
				_fail("Held %s: Feld \"%s\" fehlt" % [id, key])
		if TableStyle.selection_portrait_path(id).is_empty():
			_fail("Held %s: kein Porträt" % id)
		if h.has("season") and not str(h.season).begins_with("Season "):
			_fail("Held %s: season sollte \"Season N\" heißen" % id)
		var total := 0
		for c: Dictionary in h.get("deck", []):
			var cid := str(c.get("id", ""))
			total += int(c.get("count", 1))
			if cid.is_empty() or card_ids.has(cid):
				_fail("Held %s: Karten-ID leer oder doppelt (%s)" % [id, cid])
			card_ids[cid] = true
			for s in c.get("symbols", []):
				if not s in Sym.ALL:
					_fail("Karte %s: unbekanntes Symbol %s" % [cid, s])
			_art("Karte " + cid, str(c.get("art", "")))
			if c.has("special"):
				if str(c.special.get("text", "")).is_empty():
					_fail("Karte %s: Spezialtext fehlt" % cid)
				_ops("Karte " + cid, c.special.get("effects", []))
		if total != 12:
			_fail("Held %s: %d statt 12 Karten" % [id, total])


func _villains() -> void:
	for id: String in db.villains:
		var v: Dictionary = db.villains[id]
		var hp: Dictionary = v.get("health", {})
		if not hp.has("default"):
			for n in ["2", "3", "4"]:
				if not hp.has(n):
					_fail("Schurke %s: Lebenspunkte für %s Helden fehlen" % [id, n])
		var plans: Array = v.get("master_plan", [])
		if plans.size() < 12:
			_fail("Schurke %s: nur %d Masterpläne" % [id, plans.size()])
		var plan_ids := {}
		for p: Dictionary in plans:
			var pid := str(p.get("id", ""))
			if plan_ids.has(pid):
				_fail("Schurke %s: Masterplan-ID doppelt (%s)" % [id, pid])
			plan_ids[pid] = true
			_art("Masterplan " + pid, str(p.get("art", "")))
			_ops("Masterplan " + pid, p.get("special", {}).get("effects", []))
		if not v.has("mode") and v.get("threats", []).size() != 6:
			_fail("Schurke %s: %d statt 6 Bedrohungen" % [id, v.get("threats", []).size()])
		for t: Dictionary in v.get("threats", []):
			_art("Bedrohung " + str(t.get("id", "")), str(t.get("art", "")))
			_ops("Bedrohung " + str(t.get("id", "")), t.get("effects", []))
			for passive in t.get("passives", []):
				if not Passives.known(str(passive)):
					_fail("Bedrohung %s: Passiv %s fehlt in scripts/core/passives.gd" % [t.get("id"), passive])
			for s in t.get("requirements", {}):
				if not s in Sym.ACTIONS + ["crisis"]:
					_fail("Bedrohung %s: unbekannte Kosten %s" % [t.get("id"), s])
		_ops("BAM! " + id, v.get("bam", {}).get("effects", []))
		_ops("Überlauf " + id, v.get("overflow", {}).get("effects", []))


func _locations() -> void:
	for id: String in db.locations:
		var l: Dictionary = db.locations[id]
		_art("Ort " + id, str(l.get("texture", "")))
		var slots := int(l.get("slots", 0))
		if slots < 1 or slots > 6:
			_fail("Ort %s: %d Plätze" % [id, slots])
		for t in l.get("start", []):
			if not t in [Sym.CIVILIAN, Sym.THUG]:
				_fail("Ort %s: unbekannter Startmarker %s" % [id, t])
		if l.get("start", []).size() > slots:
			_fail("Ort %s: mehr Startmarker als Plätze" % id)
		var end: Dictionary = l.get("end_of_turn", {})
		if not end.is_empty() and str(end.get("text", "")).is_empty():
			_fail("Ort %s: Ortseffekt ohne Text" % id)
		_ops("Ort " + id, end.get("effects", []))


func _maps() -> void:
	if db.maps.is_empty():
		_fail("Keine Karte in data/maps")
	for id: String in db.maps:
		var m: Dictionary = db.maps[id]
		for key in ["name", "scene", "sky_shader", "panorama"]:
			if not m.has(key):
				_fail("Karte %s: Feld \"%s\" fehlt" % [id, key])
			elif key != "name" and not ResourceLoader.exists(str(m[key])):
				_fail("Karte %s: %s fehlt (%s)" % [id, key, m[key]])


func _rule_files() -> void:
	var listed := {}
	for rules: Script in HeroEffects.HERO_RULES:
		listed[rules.resource_path.get_file().get_basename()] = true
	var dir := DirAccess.open("res://scripts/core/heroes")
	for f in dir.get_files():
		if f.ends_with(".gd"):
			var hid := f.get_basename()
			if not listed.has(hid):
				_fail("scripts/core/heroes/%s fehlt in HeroEffects.HERO_RULES" % f)
			if not db.heroes.has(hid):
				_fail("scripts/core/heroes/%s gehört zu keinem Helden in data/heroes" % f)
	for hid in listed:
		if not FileAccess.file_exists("res://scripts/core/heroes/%s.gd" % hid):
			_fail("HERO_RULES nennt %s, die Datei fehlt" % hid)
	var villains := DirAccess.open("res://scripts/core/villains")
	for f in villains.get_files():
		if f.ends_with(".gd") and f != "villain_behaviour.gd" and not db.villains.has(f.get_basename()):
			_fail("scripts/core/villains/%s gehört zu keinem Schurken in data/villains" % f)
	var villain_listed := {}
	for rules: Script in VillainEffects.VILLAIN_RULES:
		villain_listed[rules.resource_path.get_file()] = true
	for f in villains.get_files():
		if f.ends_with(".gd") and FileAccess.get_file_as_string("res://scripts/core/villains/" + f).contains("static func register_into") \
				and not villain_listed.has(f):
			_fail("scripts/core/villains/%s registriert Effekte, fehlt aber in VillainEffects.VILLAIN_RULES" % f)


## Every passive the rule code asks for is listed in Passives.RULES (typos fail here).
func _passives_in_code(path: String) -> void:
	var dir := DirAccess.open(path)
	for sub in dir.get_directories():
		_passives_in_code(path.path_join(sub))
	var pattern := RegEx.create_from_string("has_(?:passive|threat_rule)\\(\"([a-z_0-9]+)\"")
	for f in dir.get_files():
		if not f.ends_with(".gd"):
			continue
		for m in pattern.search_all(FileAccess.get_file_as_string(path.path_join(f))):
			# A prefix such as "block_" + counter is completed by the data.
			if not m.get_string(1).ends_with("_") and not Passives.known(m.get_string(1)):
				_fail("%s fragt nach Passiv %s, das in scripts/core/passives.gd fehlt" % [f, m.get_string(1)])
