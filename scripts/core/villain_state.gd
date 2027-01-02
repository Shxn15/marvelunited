class_name VillainState
extends RefCounted
## Laufzeitzustand des Schurken inkl. Schurken-Tableau (Dashboard).

const DEFAULT_KO_TEXT := "Ein K.O. löst BAM! aus."

var id := ""
var name := ""
var color := Color("#e03b3b")
var model := ""
var texture := ""
var dashboard := ""
var overflow_clockwise := false
## Overflow effect once per missing slot instead of once per location and plan:
## "always", "civilian" (only for civilians) or "with_civilians" (location still holds one).
var overflow_per_token := ""
## Only this token type triggers the overflow effect (empty = every token).
var overflow_only := ""
var full_board_loss := false
## Cannot take damage; the heroes win by surviving the last normal master plan.
var invulnerable := false
## With `invulnerable`: the heroes win with their third mission instead, not with the last plan.
var missions_win := false
## BAM! threats resolve clockwise from the first location instead of the villain's.
var bam_threats_from_board_start := false
## Append the dashboard description to the HUD summary and tooltips.
var show_description := true
## Presentation of the BAM! burst: "thugs", "fear", "crisis" or empty.
var bam_visual := ""
## "hero_starts" threats ambush before the hero draws instead of after.
var threats_before_draw := false
## How a hero with crisis tokens plays: "random" card (one crisis is removed),
## "random_all" (random card, then all of the hero's crises are removed) or
## "face_down" (all of the hero's crises are removed); empty = normally.
var hero_crisis_play := ""
## Cleared threats return to the threat deck: "shuffle_back" or "return_to_bottom".
var cleared_threats := ""
## The heroes lose when every location shows an active threat.
var all_threatened_loss := false
## While off the board the villain waits on the dashboard (shown there).
var absent_on_dashboard := false
## Portrait id of the villain's own pawn ("pawn.art"), when it differs from the villain id.
var pawn_art := ""
## Villain-specific rules that need code (scripts/core/villains/<id>.gd).
var behaviour := VillainBehaviour.new()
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
var plot_health := false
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
## What a hero's K.O. causes, for warnings (data: ko_text; default: BAM!).
var ko_text := DEFAULT_KO_TEXT
var setup_text := ""
var first_card := ""
var protected_plan_deck := false
var crisis_action := ""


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
	v.ko_text = str(d.get("ko_text", DEFAULT_KO_TEXT))
	var hp: Dictionary = d.get("health", {})
	v.max_health = int(hp.get(str(hero_count), hp.get("default", 10)))
	v.health = v.max_health
	var bam: Dictionary = d.get("bam", {})
	v.bam_text = str(bam.get("text", ""))
	v.bam_effects = bam.get("effects", []).duplicate(true)
	v.bam_threats_from_board_start = bam.get("threats_from_board_start", false)
	v.bam_visual = str(bam.get("visual", ""))
	var overflow: Dictionary = d.get("overflow", {})
	v.overflow_clockwise = overflow.get("clockwise", false)
	v.overflow_text = str(overflow.get("text", ""))
	v.overflow_effects = overflow.get("effects", []).duplicate(true)
	v.overflow_per_token = str(overflow.get("per_token", ""))
	v.overflow_only = str(overflow.get("only", ""))
	v.invulnerable = d.get("invulnerable", false)
	v.missions_win = d.get("missions_win", false)
	v.show_description = d.get("show_description", true)
	v.threats_before_draw = d.get("threats_before_draw", false)
	v.hero_crisis_play = str(d.get("hero_crisis_play", ""))
	v.cleared_threats = str(d.get("cleared_threats", ""))
	v.all_threatened_loss = d.get("all_threatened_loss", false)
	v.absent_on_dashboard = d.get("absent_on_dashboard", false)
	# A pair names its pawn on the board (e.g. Quicksilver); the selection keeps both names.
	var pawn: Dictionary = d.get("pawn", {})
	v.pawn_art = str(pawn.get("art", ""))
	v.name = str(pawn.get("name", v.name))
	v.behaviour = VillainBehaviour.for_villain(v.id)
	var plot: Dictionary = d.get("plot", {})
	v.plot_health = plot.get("health", false)
	v.plot_name = str(plot.get("name", ""))
	v.plot_text = str(plot.get("text", ""))
	# One number, or one for each size of the team.
	var most: Variant = plot.get("max", 0)
	v.plot_max = int(most.get(str(clampi(hero_count, 2, 4)), 0)) if most is Dictionary else int(most)
	v.plot_track = plot.get("track", {})
	v.protected_by_location_crises = d.get("protected_by_location_crises", false)
	var cards: Array = []
	for entry in d.get("master_plan", []):
		for i in int(entry.get("count", 1)):
			cards.append(MasterPlanCard.from_dict(entry))
	v.deck = Deck.new(cards)
	v.setup_text = str(d.get("setup_text", ""))
	v.first_card = str(d.get("first_card", ""))
	v.protected_plan_deck = d.get("protected_plan_deck", false)
	v.crisis_action = str(d.get("crisis_action", ""))
	v.crisis_limit = _per_team(d.get("crisis_limit", {}), hero_count)
	v.ko_limit = _per_team(d.get("ko_limit", {}), hero_count)
	return v


## {"base": b, "per_hero": p} -> b + p * hero count; a missing entry means no limit (0).
static func _per_team(rule: Dictionary, hero_count: int) -> int:
	return int(rule.get("base", 0)) + int(rule.get("per_hero", 0)) * hero_count


## Whether an overflow at `loc` resolves once for this token rather than once per location.
func overflow_counts_each_token(token: String, loc: LocationState) -> bool:
	match overflow_per_token:
		"always":
			return true
		"civilian":
			return token == Sym.CIVILIAN
		"with_civilians":
			return loc.count(Sym.CIVILIAN) > 0
	return false
