class_name Passives
extends RefCounted
## Every passive a threat card can carry (data: "passives"), with the rule it stands
## for and the script that applies it. Rule code asks LocationState.has_passive(id) or
## GameState.has_threat_rule(id) where the rule takes effect; content_check_test makes
## sure the data and the code use only the ids listed here. A new passive gets a line
## here first. source() finds the card for texts, so rule code names no card.

const RULES := {
	"data_analyzer": "K.O. erhöht die Aktivierung um 1 zusätzlich (villains/nimrod).",
	"sentinel_production": "Joker heilt 1 Leben des aktiven Sentinels (sentinel_protocol).",
	"blank_specials": "Wer hier den Zug beginnt, spielt seine Karte ohne Spezialeffekt (hero_turn, game_state).",
	"blank_specials_lasting": "Wer hier den Zug beginnt, hat bis zum nächsten eigenen Zug leere Spezialeffekte (hero_turn, game_state).",
	"blank_specials_turn": "Wer hier den Zug beginnt, hat in diesem Zug leere Spezialeffekte, auch in der Storyline (hero_turn, game_state).",
	"block_civilian": "Gerettete Zivilisten zählen nicht für die Mission (mission_rules).",
	"block_thug": "Besiegte Handlanger zählen nicht für die Mission (mission_rules).",
	"broken_illusion": "Erst mit dieser Bedrohung kann Mysterio Schaden erleiden (villains/mysterio.gd).",
	"chain_hammer": "Nachbarorte erleiden Schaden (villains/black_dwarf.gd).",
	"chitauri": "Handlanger hier kosten 3 Angriffe (action_rules).",
	"cant_escape": "Überlauf hier ohne Held: 1 Schaden an 1 Helden irgendwo (villains/spot.gd).",
	"civilian_shield": "Solange hier Zivilisten sind, ist der Schurke geschützt (villain_plan).",
	"corrupt": "Zivilisten hier werden als Handlanger gelegt (location_state).",
	"crisis_on_hit": "Wer hier Schaden erleidet und noch Karten hat, erhält eine Krise (hero_damage).",
	"decoys": "Schaden am Schurken hier −1 (mission_rules).",
	"elite_thugs": "Handlanger hier kosten 2 Angriffe (action_rules).",
	"end_crisis": "Zugende hier: 1 Krise (villain_rules).",
	"end_damage": "Zugende hier: 1 Schaden (villain_rules, danger_forecast).",
	"entangling_trap": "Bewegung von hier weg kostet 2 (action_rules, hero_actions).",
	"explosive_trap": "Zivilisten hier kosten 2 Heldentaten (action_rules).",
	"extra_damage": "Schaden an Helden hier +1 (hero_damage, danger_forecast).",
	"extra_damage_humans": "Schaden an Helden hier +1, wenn sie keine Mutanten sind (hero_damage).",
	"extra_damage_mutants": "Schaden an Mutanten hier +1 (hero_damage).",
	"face_down": "Karten werden hier verdeckt gespielt (hero_turn, play_preview, villains/modok.gd).",
	"fenris": "Fenris Wolf: Ziel von Helas Überlauf und Wiederbelebung (villains/hela.gd).",
	"ignore_symbol": "Ein Symbol der gespielten Karte entfällt (hero_turn, play_preview).",
	"hiding_in_plain_sight": "Schaden am Schurken trifft den nächsten Schergen im Uhrzeigersinn (villains/mystique.gd).",
	"ignores_first_hit": "Dieser Scherge ignoriert in jedem Heldenzug den ersten Treffer (mission_rules).",
	"illusion": "Ziel der Masterplan-Bewegung \"illusion\" von Loki (villain_rules).",
	"local_shield": "Steht der Schurke hier, ist er geschützt (villain_plan).",
	"masterful_fighter": "Der erste Treffer pro Zug entfällt (mission_rules).",
	"nearby_shield": "Steht der Schurke hier oder nebenan, ist er geschützt (villain_plan).",
	"necroswords": "Merkmal für Helas Überlauf (villains/hela.gd).",
	"no_attack_actions": "Wer hier den Zug beginnt, kann keine Angriffsaktionen ausführen (hero_turn, hero_actions).",
	"no_draw_here": "Wer hier den Zug beginnt, zieht keine Karte (hero_turn).",
	"no_last_mission_token": "Der letzte Marker einer Mission kann nicht gelegt werden (mission_rules).",
	"no_heroic_actions": "Wer hier den Zug beginnt, kann keine Heldentat-Aktionen ausführen (hero_turn, hero_actions).",
	"no_move_actions": "Wer hier den Zug beginnt, kann keine Bewegungsaktionen ausführen (hero_turn, hero_actions).",
	"no_sharing": "Symbole der vorigen Karte werden nicht geteilt (hero_turn).",
	"no_villain_tokens": "Der Schurke kann keine Marker erhalten: Krise, Ziel, Betäubt (villain_rules, hero_shared_ops, heroes/spider_man_noir).",
	"no_villain_turn_moves": "Helden können sich im Schurkenzug nicht bewegen (hero_actions, hero_spider_ops).",
	"no_wild_actions": "Wer hier den Zug beginnt, kann keine Joker-Aktionen ausführen (hero_turn, hero_actions).",
	"no_win": "Der Schurke kann nicht besiegt werden (game_controller, mission_rules).",
	"protect_henchmen": "Schergen können nicht angegriffen werden (game_state).",
	"random_play": "Wer hier den Zug beginnt, spielt eine zufällige Karte (hero_turn).",
	"sandstorm": "Sandman kann je nach Storyline keinen Schaden erleiden (villains/sandman.gd).",
	"super_tough": "Der erste Treffer pro Zug entfällt (mission_rules).",
	"time_army": "Zugende an einem Ort mit Handlangern: 1 Schaden (villain_rules).",
	"time_paradox": "Kehrt der Schurke zurück, hat er volles Leben (villain_rules).",
	"traps": "Schaden an Helden hier +1, solange der Ort leer ist (hero_damage, danger_forecast).",
	"trickster": "Treffer am Schurken: Schaden an Helden hier (mission_rules).",
	"underwater": "Mit Krisenmarkern hier: der Schurke ist hier geschützt, Schaden an Helden hier +1 (hero_damage, villains/namor_phoenix.gd).",
	"unpreventable": "Schaden an Helden im Schurkenzug lässt sich nicht verhindern (hero_damage).",
	"villain_invulnerable": "Der Schurke ist unverwundbar (villain_plan).",
	"wings": "Treffer am Schurken: höchstens 1, dann flieht er (mission_rules).",
}


static func known(id: String) -> bool:
	return RULES.has(id)


## The active threat that carries `id`, or null.
static func source(g: GameState, id: String) -> ThreatCard:
	for loc: LocationState in g.locations:
		if loc.has_passive(id):
			return loc.threat
	return null


## The name of the card behind `id` for texts, or `fallback`.
static func card_name(g: GameState, id: String, fallback := "") -> String:
	var card := source(g, id)
	return card.name if card != null else fallback
