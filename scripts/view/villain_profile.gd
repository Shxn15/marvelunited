extends "res://scripts/view/draft_profile.gd"
## Previewing an opponent never changes the confirmed opponent or the TV state.
var actor_id := ""
var _heroes := 0
var counts: Array[int] = [0,0,0,0]


func build() -> void:
	_build_profile(true)
	_byline.hide()
	_description.size.y = 90
	_description.add_theme_font_size_override("font_size",14)
	_description.add_theme_constant_override("line_spacing",-3)
	_description.max_lines_visible = 5
	_description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_description.mouse_filter = Control.MOUSE_FILTER_PASS
	_role.add_theme_stylebox_override("normal",Draft.panel(Color("#89182b"),Color("#ff8475"),6))
	_special_label.text = "SCHURKENEFFEKTE"


static func health_text(actor: Dictionary, team_size: int) -> String:
	if actor.get("mode") == "prelude":
		return "4 REITER  /  JE %d PLÄNE" % (2 if team_size == 2 else 3)
	if actor.get("mode") == "survival":
		return "ÜBERLEBEN  /  %d HELDEN" % team_size
	if actor.has("members"):
		return "%d GEGNER  /  JE %d LP" % [actor.members.size(),team_size]
	if actor.get("invulnerable",false):
		return "%d MASTERPLÄNE" % (8+team_size)
	return "%d LP  /  %d HELDEN" % [actor.health[str(team_size)],team_size]


func present(actor: Dictionary, team_size: int, preview: Texture2D, selected: bool, starred: bool) -> void:
	if actor_id != actor.id or _heroes != team_size:
		actor_id = str(actor.id)
		_heroes = team_size
		_populate(actor)
	var tint := Draft.SCARLET.lerp(Color(str(actor.get("color","#ff493c"))),0.28)
	piece.present(actor_id,tint,preview,"GEWÄHLT" if selected else "",true)
	action.text = "GEWÄHLT" if selected else "AUSWÄHLEN"
	action.tooltip_text = "Für diese Partie ausgewählt" if selected else "Als Gegner auswählen"
	# Only standalone opponents belong to the favorites list.
	favorite.visible = not actor.get("campaign_only",false)
	_star(starred)


func _populate(actor: Dictionary) -> void:
	var pack := RosterCatalog.expansion(actor)
	var origin := "SCHURKE" if pack == "Nicht zugeordnet" else pack.to_upper()
	var group := actor.has("members")
	_heading(origin,str(actor.name).to_upper())
	var v := VillainState.from_dict(actor,_heroes)
	Draft.fit(_role, "UNVERWUNDBAR" if v.invulnerable else ("JE %d LP" % _heroes if group else "%d LP" % v.max_health),16)
	_deck.text = "%d HELDEN" % _heroes
	_features.text = "%d GEGNER" % actor.members.size() if group else "%d GEFAHREN" % actor.threats.size()
	_description.text = v.description
	_description.tooltip_text = (v.description + "\n" + v.setup_text).strip_edges()

	# Compare the printed deck (including duplicates), before any setup removals.
	var total := v.deck.cards.size()
	_total.text = "%d GEDRUCKT" % total if v.invulnerable else "%d KARTEN" % total
	counts.fill(0)
	for card: MasterPlanCard in v.deck.cards:
		counts[0] += int(card.bam)
		counts[1] += int(card.move != 0 or not card.movement.is_empty())
		counts[2] += int(not card.spawn.is_empty())
		counts[3] += int(not card.special_text.is_empty() or not card.special_effects.is_empty())
	for i in counts.size():
		_rows[i].show_cards(counts[i],total)
	var bam := str(actor.get("bam", {}).get("summary", v.bam_text))
	var effects: Array[String] = [bam, v.overflow_text, v.ko_text]
	var headings := ["BAM!","ÜBERFÜLLUNG","K.O. EINES HELDEN"]
	# Equal panels for short rules. Longer effects borrow space from shorter
	# neighbors, with two fixed 10 px gutters inside the 708 px stage.
	var weights: Array[int] = []
	var sum := 0
	for effect in effects:
		var weight := maxi(100,effect.length())
		weights.append(weight)
		sum += weight
	var x := 0
	for i in _specials.size():
		var width := roundi(688.0*weights[i]/sum) if i < 2 else 708-x
		_specials[i].position = Vector2(x,592)
		_specials[i].display({"title":headings[i],"text":effects[i],"copies":1},width)
		if i == 0 and bam != v.bam_text:
			_specials[i].tooltip_text = headings[i] + "\n" + v.bam_text
		x += width + 10
	_animate()
