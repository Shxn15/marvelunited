class_name GalleryBook
extends RefCounted
## What there is to see of a hero or an opponent in the gallery, page by page, out of the data: his
## cards, his boards, his story. How it hangs on the wall is up to gallery_screen.gd.

const WORDS := {"cards": "KARTEN", "team": "TEAMKARTE", "equipment": "AUSRÜSTUNG", "plans": "MASTERPLAN", "threats": "GEFAHREN", "weak": "SCHWACHSTELLEN",
	"board": "TAFEL", "setup": "AUFBAU", "biography": "BIOGRAFIE", "strategy": "STRATEGIE"}
const PROFILES := "res://data/hero_profiles.json"
const TEAMWORK := "Führe die Aktionen der ausliegenden Marker aus. Lege danach den auf deiner Teamwork-Karte gezeigten Marker dazu."
const GEAR := "Mit der Zusatzregel „Ausrüstung“ gibt der Held seine Karte mit 2 Jokern ab und bekommt dafür diese Karten. Eine benutzte Karte liegt danach verdeckt."
const DOOMBOTS := "Doombots zählen als Handlanger. Ist der Vorrat leer, nimm einen normalen Handlanger."
const SUPER := "Die sechs Aktionsmarker unter „Super Villain“ gelten nur für diese Spielvariante."
const Sentinels := preload("res://scripts/view/sentinels/print.gd")
const Breakdown := preload("res://scripts/view/hero_breakdown.gd")

static var _profiles := {}


## Story and advice of an actor, as far as somebody has written them.
static func profile(id: String) -> Dictionary:
	if _profiles.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILES))
		if data is Dictionary:
			_profiles = data
	return _profiles.get(id, {})


## The names of the pages, the cards first. A page without anything on it is not there.
static func pages(actor: Dictionary, hero: bool) -> Array[String]:
	var all: Array[String] = []
	if hero:
		all.append("cards")
		if actor.has("team_card"):
			all.append("team")
		if actor.has("equipment"):
			all.append("equipment")
	else:
		all.append("plans")
		if not actor.get("threats", []).is_empty():
			all.append("threats")
		if actor.has("members"):
			all.append("weak")
		all.append("board")
		if actor.has("dashboard_back"):
			all.append("setup")
	for page: String in ["biography", "strategy"]:
		if not str(profile(str(actor.id)).get(page, "")).is_empty():
			all.append(page)
	return all


## What can be taken off the wall on this page: key, path, title, text and maybe symbols, maker; `wide`: a
## board whose shape is only known once it is there, `cut_out`: with an outline of its own.
static func things(actor: Dictionary, page: String, team: int) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	match page:
		"cards":
			for card: HeroCard in HeroState.from_dict(actor, 0).deck.cards:
				all.append(_card(card, all.size()))
		"strategy":
			var names := []
			# Under the same keys as among his cards.
			var cards: Array = HeroState.from_dict(actor, 0).deck.cards
			for i in cards.size():
				if cards[i].has_special() and cards[i].name not in names:
					names.append(cards[i].name)
					all.append(_card(cards[i], i))
		"plans":
			for card: MasterPlanCard in VillainState.from_dict(actor, team).deck.cards:
				var lines := card.describe().split("\n", true, 1)
				all.append({"key": "plan%d" % all.size(), "path": card.art, "title": card.name, "text": lines[1] if lines.size() > 1 else ""})
		"threats":
			for threat: Dictionary in actor.threats:
				all.append({"key": "threat%d" % all.size(), "path": str(threat.art), "title": str(threat.name),
					"text": ThreatCard.from_dict(threat).trigger_text() + "\n" + str(threat.text)})
		"weak":
			for member: Dictionary in actor.members:
				all.append({"key": "weak%d" % all.size(), "path": str(member.weak_art), "title": str(member.id).capitalize(), "text": str(member.bam)})
		"board":
			all.append({"key": "board", "path": str(actor.dashboard), "title": "", "text": "", "wide": true})
			if actor.get("mode") == "days_of_future_past":
				# Punched out of a photo (flat_board()).
				all[0].cut_out = true
		"setup":
			all.append({"key": "back", "path": str(actor.dashboard_back), "title": "", "text": "", "wide": true})
			for i in actor.get("plan_tokens", []).size():
				all.append({"key": "token%d" % i, "path": str(actor.plan_tokens[i]), "title": "Plan %d" % i if i > 0 else "Rückseite", "text": "", "small": true})
			if actor.has("doombot_supply"):
				all.append({"key": "doombot", "path": "res://assets/textures/tokens/doombot.svg", "title": "Doombot", "text": DOOMBOTS, "small": true})
		"equipment":
			for card: Dictionary in actor.equipment:
				all.append({"key": "equipment%d" % all.size(), "path": str(card.art), "title": str(card.name), "text": "%s\n\n%s" % [card.text, card.back_text]})
		"team":
			all.append({"key": "team", "path": "res://assets/textures/teams/%s.png" % actor.team_card, "title": "", "text": "", "wide": true})
	return all


static func _card(card: HeroCard, number: int) -> Dictionary:
	var thing := {"key": "card%d" % number, "path": card.art, "title": card.name, "text": card.special_text, "symbols": card.symbols}
	if not ResourceLoader.exists(card.art):
		# The player may have pictures of his own (TableStyle.hero_texture()).
		thing.maker = ActionArt.front.bind(card)
	return thing


## Four different drawings for the page of the comic, as keys and paths.
static func drawings(actor: Dictionary) -> Array[Dictionary]:
	var arts := []
	for card: HeroCard in HeroState.from_dict(actor, 0).deck.cards:
		if not card.has_special() and card.art not in arts and ResourceLoader.exists(card.art):
			arts.append(card.art)
	if arts.size() > 7:
		arts = [arts[0], arts[3], arts[5], arts[7]]
	var all: Array[Dictionary] = []
	for art: String in arts.slice(0, 4):
		all.append({"key": "drawing%d" % all.size(), "path": art})
	return all


## Heading, text and what stands at the foot of the page to read; empty where there is none.
static func words(actor: Dictionary, page: String, hero: bool) -> Dictionary:
	var about := profile(str(actor.id))
	match page:
		"biography":
			var names: Array = actor.get("aliases", [])
			return {"head": str(names[0] if hero and not names.is_empty() else actor.name), "text": str(about.biography), "foot": facts(actor, hero)}
		"strategy":
			return {"head": Breakdown.ROLES[Breakdown.new(actor).role] if hero else "SO GEWINNT IHR", "text": str(about.strategy), "foot": ""}
		"equipment":
			var first: Dictionary = actor.equipment[0]
			return {"head": "AUSRÜSTUNG", "text": GEAR + "\n\n[b]%s[/b]  %s" % [str(first.name).to_upper(), first.back_text], "foot": ""}
		"team":
			return {"head": "TEAMWORK", "text": TEAMWORK, "foot": ""}
		"board":
			var parts := [str(actor.get("description", "")), "[b]BAM![/b]  " + str(actor.get("bam", {}).get("text", ""))]
			if actor.has("setup_text") and not actor.has("dashboard_back"):
				parts.append("[b]AUFBAU[/b]  " + str(actor.setup_text))
			return {"head": "SONDERREGELN", "text": "\n\n".join(parts), "foot": ""}
		"setup":
			var parts := [str(actor.get("setup_text", actor.get("description", "")))]
			if actor.has("doombot_supply"):
				parts.append("[b]%d DOOMBOTS[/b]  %s" % [int(actor.doombot_supply), DOOMBOTS])
				parts.append(SUPER)
			return {"head": "AUFBAU", "text": "\n\n".join(parts), "foot": ""}
	return {}


## Team, set and season in one line.
static func facts(actor: Dictionary, hero: bool) -> String:
	var all: Array = (RosterCatalog.teams(actor).slice(0, 2) if hero else []) + [RosterCatalog.expansion(actor), RosterCatalog.season(actor)]
	all = all.filter(func(fact: String) -> bool: return fact != "Nicht zugeordnet")
	var once := []
	for fact: String in all:
		if fact not in once:
			once.append(fact)
	return "   ·   ".join(once).to_upper()


## What an opponent has to lose against two, three and four heroes; who cannot be hurt runs out of
## plans instead (`by_plans`). "" where it is about something else.
static func lives(actor: Dictionary) -> String:
	if actor.get("mode") == "survival" or actor.get("missions_win", false):
		return ""
	if actor.get("mode") == "prelude":
		return "%d × 2 · 3 · 3" % actor.riders.size()
	if actor.has("members"):
		return "%d × 2 · 3 · 4" % actor.members.size()
	if by_plans(actor):
		return "10 · 11 · 12"
	return "%d · %d · %d" % [int(actor.health["2"]), int(actor.health["3"]), int(actor.health["4"])]


static func by_plans(actor: Dictionary) -> bool:
	return actor.get("invulnerable", false) or not actor.has("health")


## The board of the Sentinels is punched out of this photo.
static func flat_board(photo: Texture2D, host: Node) -> SubViewport:
	var board := Sentinels.flat_dashboard(photo)
	var box := Rect2(board.polygon[0], Vector2.ZERO)
	for point in board.polygon:
		box = box.expand(point)
	var view := WallPages.sheet(host, box.size)
	view.add_child(board)
	board.position = -box.position
	return view
