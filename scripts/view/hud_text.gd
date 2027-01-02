extends RefCounted

const VULNERABLE := "Verwundbar"

## Read-only presentation strings; no widgets, animations or rule mutations.

## Whether and when the villain can be attacked, in one sentence.
static func villain_state(game: GameController) -> String:
	var v := game.villain
	if v.invulnerable:
		return "Besiegt durch alle drei Missionen." if v.missions_win else "Übersteht den letzten Masterplan."
	if not v.in_play:
		return "Auf dem Dashboard" if v.absent_on_dashboard else "Außerhalb des Spiels"
	if v.hostages:
		return "Entführte schützen Green Goblin · %d" % v.hostages
	if not game.score.is_empty():
		return "Bei 0 Leben regeneriert er sich. Ihr gewinnt eine Heldenkarte Zeit."
	if game.can_damage_villain():
		return VULNERABLE
	if game.villain_damageable:
		return "Durch Ortskrisen geschützt" if v.protected_by_location_crises else "Durch eine Bedrohung geschützt"
	return str(game.db.villains[v.id].get("attack_hint", "Nach zwei Missionen angreifbar"))


static func villain_summary(game: GameController) -> Dictionary:
	var v := game.villain
	var life := "%d/%d" % [v.health,v.max_health]
	# Count played masterplans as well; works with any deck schema.
	var played := game.storyline.filter(func(e): return e.type == "villain").size()
	var master_count := "%d/%d" % [v.deck.size(),v.deck.size()+played]
	var plot := ""
	if v.plot_max > 0:
		plot = "%s  %d/%d" % [v.plot_name.to_upper(),v.plot_value,v.plot_max]
	elif v.protected_by_location_crises:
		var crises := 0
		for loc in game.locations:
			crises += int(game.crisis_tokens.get(loc,0))
		plot = "KRISEN  ×%d" % crises
	elif v.ko_limit > 0:
		plot = "K.O.  %d/%d" % [v.ko_count,v.ko_limit]
	else:
		plot = v.behaviour.hud_counter(game)
		if plot.is_empty() and not v.in_play:
			plot = "ABWESEND"
	var hp_label := "LEBEN   %d / %d" % [v.health, v.max_health]
	var s := ""
	if v.invulnerable:
		life = "∞"
		hp_label = "UNVERWUNDBAR"
	s = villain_state(game)
	if s == VULNERABLE:
		s = "[color=#81e6a3]%s[/color]" % s
	if v.plot_max > 0:
		s += "\n[color=#ff8d8a]%s  %d / %d[/color]      Masterplan  %d Karten" % [v.plot_name, v.plot_value, v.plot_max, v.deck.size()]
	else:
		s += "\nMasterplan   %d Karten" % v.deck.size()
		if v.full_board_loss:
			s += "\nAlle Orte voll = Niederlage"
	s += "\nNächster Schurkenzug   %d / %d Heldenkarten" % [game.hero_cards_since_villain, game.effective_villain_interval()]
	s += "\n\n[color=#ffd269][b]BAM![/b][/color]   %s\n[color=#ff9584][b]ÜBERLAUF[/b][/color]   %s" % [v.bam_text,v.overflow_text]
	var tooltip := "%s\n%s" % [v.bam_text,v.overflow_text]
	if v.protected_by_location_crises:
		s += "\n[color=#82d6ff][b]KRISEN[/b][/color]   " + v.description
	if not game.score.is_empty():
		tooltip += "\n%d Rettungen · %d Handlanger · %d Bedrohungen · %d ausgeschieden" % [game.rescued_total, game.defeated_total, game.score.clears, game.score.eliminated]
		tooltip += "\n%d Punkte · %s" % [game.points(), game.score_rank()]
	var overview := "%s\nMasterplan: %d Karten\nNächster Schurkenzug: %d / %d\nBAM!: %s\nÜberlauf: %s" % [v.name, v.deck.size(), game.hero_cards_since_villain, game.effective_villain_interval(), v.bam_text, v.overflow_text]
	if v.show_description:
		s += "\n" + v.description
		overview += "\n" + plot + "\n" + v.description
		tooltip += "\n" + v.description
	if game.six:
		plot = ""
		hp_label = "VERBLEIBENDE SCHURKEN   %d / 6" % v.health
		s = v.description + "\n" + v.setup_text + "\nK.O. oder Überlauf legt einen Masterplan verdeckt ab."
		tooltip = s
		overview = s
	if game.sentinels and not game.sentinels.challenge:
		plot = "AKT.  %d/%d" % [v.plot_value,v.plot_max]
		if game.hunting():
			life = str(game.sentinels.living().size()) + "/" + str(game.sentinels.units.size())
			master_count = "–"
			s = v.description + "\n" + v.ko_text
		else:
			s = "Nimrod ist unter Druck. Sinkt sein Leben auf 4 oder weniger, wechselt er am Zugende zum gegenüberliegenden Ort.\n" + v.ko_text + "\n" + v.bam_text
		overview = s + "\n" + v.overflow_text + " Bei 15 verliert ihr."
		tooltip = overview
	var revealed := game.revealed_top_plan()
	if revealed != null:
		var plan_text := "\nORB OF AGAMOTTO · " + revealed.describe()
		s += plan_text
		overview += plan_text
		tooltip += plan_text
	for hero in game.heroes:
		if hero.eliminated:
			overview += "\n%s · ausgeschieden" % hero.name
			continue
		overview += "\n%s · %s · Hand %d · Deck %d%s%s" % [hero.name, game.locations[hero.location].name, hero.hand.size(), hero.deck.size(), " · K.O." if hero.knocked_out() else " · nicht im Spiel" if hero.away else "", " · geschützt" if hero.invulnerable else ""]
		if hero.ko_tokens > 0:
			overview += " · K.O.-Marker ×%d" % hero.ko_tokens
		if hero.total_tokens() > 0:
			overview += " · " + Sym.dict_text(hero.tokens)
		for card: EquipmentCard in hero.equipment:
			overview += " · %s%s" % [card.name, "" if card.faceup else " (verbraucht)"]
	for target in game.crisis_tokens:
		overview += "\nKrise bei %s: %d" % [target.name, game.crisis_tokens[target]]
	for mission in game.missions:
		overview += "\n%s: %d/%d" % [mission.name,mission.progress,mission.slots]
	if game.riders:
		life = str(game.riders.survival)
		hp_label = "ÜBERLEBEN   " + life
		plot = "APOK.  %d/16" % v.plot_value
		s = "%s · Apokalypse %d/16\n" % [hp_label,v.plot_value] + v.description
		overview += "\n" + hp_label
		for id in game.riders.pawns:
			overview += "\n%s · %d LP · %s" % [game.riders.cards[id].name,game.riders.cards[id].remaining_health(),game.locations[game.riders.pawns[id]].name]
	elif game.prelude:
		master_count = "%d/%d" % [v.deck.size(),2 if game.heroes.size() == 2 else 3]
		plot = "%d / 4" % (game.prelude.current+1)
		s = game.prelude.goal() + "\n" + v.description
	return {"life": life, "master_count": master_count, "plot": plot, "hp_label": hp_label, "info": s, "tooltip": tooltip, "overview": overview}


static func end_text(loc: LocationState) -> String:
	if loc.occupied:
		return "Schurken blockieren den Zugende-Effekt."
	if loc.hidden_threat:
		return "Verdeckte Gefahr · Gib hier 1 beliebige Aktion aus, um sie aufzudecken."
	if loc.end_blocked:
		return "Eine Krise sperrt den Zugende-Effekt."
	return loc.end_of_turn_text


static func location_text(game: GameController, i: int) -> String:
	var loc: LocationState = game.locations[i]
	var s := "[b]%s[/b]  (%d/%d Plätze)\n" % [loc.name, loc.tokens.size() + loc.blocked_slots, loc.slots]
	s += "[color=#84dfff]Zivilisten  %d[/color]    [color=#ff968a]Handlanger  %d[/color]\n" % [loc.count(Sym.CIVILIAN), loc.count(Sym.THUG)]
	if loc.plan_number > 0:
		s += "[color=#cbf354]Kingpins Plan %d[/color]\n" % loc.plan_number
	if not loc.marked_slots.is_empty():
		s += loc.marked_text() + "\n"
	if game.crisis_tokens.has(loc):
		s += "[color=#ffcf52]Krisen  ×%d[/color]\n" % game.crisis_tokens[loc]
		if game.villain.protected_by_location_crises:
			s += "Erst alle Personen entfernen. Dann 1 Krise mit Angriff oder Heldentat entfernen.\n"
	for token: Dictionary in PlaceTokens.at(game, loc):
		s += "[color=#ff7cc4]%s · %s[/color]\n" % [token.name, token.text]
	for marker: Dictionary in PlaceTokens.on_enemies(game, loc):
		s += "[color=#ffcf52]%s[/color]\n" % marker.text
	var here: PackedStringArray = []
	for h in game.heroes:
		if h.location == i and not h.eliminated and not h.away:
			here.append(h.name)
	if game.villain.in_play and game.villain.location == i:
		here.append(game.villain.name)
	if game.six:
		for m in game.six.at(i):
			here.append("%s (%d LP)" % [m.name, m.health])
	if not here.is_empty():
		s += "Anwesend: %s\n" % ", ".join(here)
	if loc.has_active_threat():
		var t := loc.threat
		s += "[color=#ffab40][b]%s: %s[/b][/color] (%s)\n" % ["Scherge" if t.henchman else "Bedrohung", t.name, t.progress_text()]
		s += "%s: %s\n" % [t.trigger_text(), t.text]
		s += "[color=#b2c4d8]Nach Beseitigung der Bedrohung zum Zugende: %s[/color]" % loc.end_of_turn_text
	elif loc.end_of_turn_available():
		s += "[color=#81c784]Zugende-Effekt: %s[/color]" % end_text(loc)
	else:
		s += end_text(loc)
	return s


## WIP danger forecast: who at this location would take damage, and why.
static func danger_text(game: GameController, index: int) -> String:
	if not WipSettings.enabled(WipSettings.DANGER):
		return ""
	var risks := DangerForecast.at_risk(game)
	var lines := PackedStringArray()
	for hero: HeroState in risks:
		if hero.location == index:
			for risk in risks[hero]:
				lines.append("%s −%d · %s" % [hero.name, int(risk.amount), risk.reason])
	if lines.is_empty():
		return ""
	return "\n[color=#ffb36b][b]GEFAHR[/b][/color]\n" + "\n".join(lines)
