class_name PlaceTokens
extends RefCounted
## The special tokens that lie at a location (time bombs, Spider-Bots, letters of a villain …) and
## the markers on the enemies there: one list for the table, the windows and the phones.

const TOKENS := "res://assets/textures/tokens/%s.svg"
## The sign beside the permanent rule of a location (LocationState.hero_starts).
const RULE_SIGNS := {"ignore_symbol":"crisis", "skip_draw":"random_card"}


## The picture of a token: most are drawn, some are photographs.
static func path(token: String) -> String:
	if token.begins_with("res://"):
		return token
	var drawn := TOKENS % token
	return drawn if ResourceLoader.exists(drawn) else drawn.get_basename() + ".webp"


static func art(token: String) -> Texture2D:
	return load(path(token))


## [{key, art (name of the token), icon, count, name, text, alarm}]; "table" with the ones that lie on the board.
static func at(g: GameController, loc: LocationState) -> Array:
	var found := []
	if loc.bombs > 0:
		found.append(_token("Bomb", "bomb", loc.bombs, "Zeitbombe" if loc.bombs == 1 else "%d Zeitbomben" % loc.bombs,
			"1 Schaden für alles hier zu Beginn des nächsten Schurkenzugs.", true))
	if loc.spider_bots > 0:
		found.append(_token("SpiderBot", "spider_bot", loc.spider_bots, "Spider-Bot", g.villain.behaviour.spider_bot_text(), false))
	if not loc.hero_starts.is_empty():
		found.append(_token("", str(RULE_SIGNS[loc.hero_starts.rule]), 1, "Zugbeginn hier", loc.permanent_text, false))
	elif not loc.permanent_text.is_empty():
		var one := _token("Shelter", "", loc.shelter, "%d Heldentatmarker" % loc.shelter, loc.permanent_text, false)
		one.icon = ActionArt.ICONS[Sym.HEROIC]
		found.append(one)
	for marker: Dictionary in g.villain.behaviour.board_markers(g):
		if marker.has("name") and int(marker.get("location", -1)) == loc.index:
			found.append(_token("", str(marker.art), 1, str(marker.name), str(marker.text), false))
	return found


static func _token(key: String, picture: String, count: int, name: String, text: String, alarm: bool) -> Dictionary:
	return {"key":key, "art":picture, "icon":art(picture) if not picture.is_empty() else null, "count":count, "name":name, "text":text, "alarm":alarm}


## Markers on the enemies at `loc`: [{icon, text}].
static func on_enemies(g: GameController, loc: LocationState) -> Array:
	var found := []
	for who: Object in g.target_tokens:
		if place_of(g, who) == loc.index:
			var count := int(g.target_tokens[who])
			found.append({"icon":load(TOKENS % "target"), "text":"%s trägt %s." % [who.name, "1 Zielmarker" if count == 1 else "%d Zielmarker" % count]})
	for who: Object in g.stunned:
		if place_of(g, who) == loc.index:
			found.append({"icon":load(TOKENS % "stunned"), "text":"%s ist betäubt: kein BAM! im nächsten Schurkenzug." % who.name})
	return found


## Where an enemy with a marker stands, -1 if nowhere.
static func place_of(g: GameController, who: Object) -> int:
	if who is ThreatCard:
		for loc: LocationState in g.locations:
			if loc.threat == who:
				return loc.index
		return -1
	if who == g.villain and not g.villain.in_play:
		return -1
	return int(who.get("location")) if "location" in who else -1
