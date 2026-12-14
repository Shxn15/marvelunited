class_name VillainState
extends RefCounted
## Laufzeitzustand des Schurken inkl. Schurken-Tableau (Dashboard).

var id := ""
var name := ""
var color := Color("#e03b3b")
var model := ""
var texture := ""
var dashboard := ""
var overflow_clockwise := false
var full_board_loss := false
var description := ""
var location := 0
var health := 10
var max_health := 10
var deck: Deck
var bam_text := ""
var bam_effects: Array = []
var overflow_text := ""
var overflow_effects: Array = []
## Optionale Schurkenplan-Leiste ("Villainous Plot"). plot_max <= 0 = keine Leiste.
var plot_name := ""
var plot_text := ""
var plot_value := 0
var plot_max := 0
var plot_track: Dictionary = {}
var protected_by_location_crises := false
var in_play := true
var hero_start := 0
var steps_moved := 0
var resolving := false
var extra_plans := 0
var threat_deck: Array = []
var plans: Array = []
var hostages := 0
var crisis_limit := 0
var ko_limit := 0
var ko_count := 0
var setup_text := ""
var first_card := ""


static func from_dict(d: Dictionary, hero_count: int) -> VillainState:
	var v := VillainState.new()
	v.dashboard = d.get("dashboard","")
	v.full_board_loss = d.get("full_board_loss",false)
	v.id = str(d.get("id", ""))
	v.name = str(d.get("name", v.id))
	v.color = Color(str(d.get("color", "#e03b3b")))
	v.model = str(d.get("model", ""))
	v.texture = str(d.get("texture", ""))
	v.description = str(d.get("description", ""))
	var hp: Dictionary = d.get("health", {})
	v.max_health = int(hp.get(str(hero_count), hp.get("default", 10)))
	v.health = v.max_health
	var bam: Dictionary = d.get("bam", {})
	v.bam_text = str(bam.get("text", ""))
	v.bam_effects = bam.get("effects", []).duplicate(true)
	var overflow: Dictionary = d.get("overflow", {})
	v.overflow_clockwise = overflow.get("clockwise", false)
	v.overflow_text = str(overflow.get("text", ""))
	v.overflow_effects = overflow.get("effects", []).duplicate(true)
	var plot: Dictionary = d.get("plot", {})
	v.plot_name = str(plot.get("name", ""))
	v.plot_text = str(plot.get("text", ""))
	v.plot_max = int(plot.get("max", 0))
	v.plot_track = plot.get("track", {})
	v.protected_by_location_crises = d.get("protected_by_location_crises", false)
	var cards: Array = []
	for entry in d.get("master_plan", []):
		for i in int(entry.get("count", 1)):
			cards.append(MasterPlanCard.from_dict(entry))
	v.deck = Deck.new(cards)
	v.setup_text = str(d.get("setup_text", ""))
	v.first_card = str(d.get("first_card", ""))
	match v.id:
		"venom": v.crisis_limit = 12 - 2 * hero_count
		"ronan": v.ko_limit = 4
		"bullseye", "corvus_glaive": v.ko_limit = hero_count
	return v
