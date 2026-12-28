class_name VillainChoice
extends RefCounted
## What only the player of the villain may see, in the same words for the PC (villain_desk.gd) and
## for a phone (tv/scheme_page.gd): his plans, his Super Villain cards and what he may do with them.

var title := ""
var words := ""
## What the golden key says.
var go := "AUSSPIELEN"
## {"art", "name", "text"}; the cards also "id".
var plans: Array = []
var cards: Array = []
## Whether a plan has to be chosen before anything can be played.
var wants_plan := true
## way(plan, card) -> index of the option.
var _ways := {}
## Option that plays nothing, -1 without one, and what it is called.
var skip := -1
var skip_words := ""
## Plans left in the deck.
var left := 0


## His cards as they are now, whether he is asked or not.
static func look(g: GameController) -> VillainChoice:
	var choice := VillainChoice.new()
	var s := g.super_villain
	choice.title = "DEINE KARTEN"
	choice.left = g.villain.deck.size()
	for plan: MasterPlanCard in s.hand:
		choice.plans.append({"art":plan.art, "name":plan.name, "text":plan.describe()})
	for id: String in s.cards:
		var card := SuperVillain.card(id)
		choice.cards.append({"id":id, "art":str(card.art), "name":str(card.name), "text":"%s %s" % [card.trigger, card.text]})
	return choice


## The question asked now; null if it is not one of the secret ones.
static func read(g: GameController) -> VillainChoice:
	if g.super_villain == null or not SuperVillain.secret(g.pending):
		return null
	var choice := look(g)
	var many := choice.plans.size()
	match str(g.pending.kind):
		SuperVillain.KIND:
			choice.title = "%s IST DRAN" % g.villain.name.to_upper()
			choice.words = "SPIELE DEINEN MASTERPLAN" if many == 1 else "SPIELE 1 VON %d MASTERPLÄNEN" % many
		SuperVillain.BLIND:
			var parts := str(g.pending.prompt).split(" · ")
			choice.title = parts[0].to_upper() if parts.size() > 1 else "VERDECKTER PLAN"
			choice.words = "WÄHLE 1 MASTERPLAN FÜR UNTER DAS DECK" if parts.size() > 1 else "WÄHLE 1 MASTERPLAN"
			choice.go = "UNTERS DECK" if parts.size() > 1 else "ANLEGEN"
			choice.cards = []
		SuperVillain.CARD:
			choice.title = "ZUGENDE DER HELDEN"
			choice.words = "SPIELST DU 1 KARTE?"
			choice.plans = []
			choice.wants_plan = false
	if g.pending.kind == SuperVillain.KIND and many > 1 and g.pending.options.all(func(o: Dictionary) -> bool: return o.value.plan == g.pending.options[0].value.plan):
		choice.words = "DER ERSTE MASTERPLAN STEHT FEST"
	for i: int in g.pending.options.size():
		var option: Dictionary = g.pending.options[i]
		var value: Variant = option.value
		if value is Dictionary:
			choice._ways[[int(value.plan), str(value.card)]] = i
		elif value is int and value >= 0:
			choice._ways[[value, ""]] = i
		elif value is String and not value.is_empty():
			choice._ways[[-1, value]] = i
		else:
			choice.skip = i
			choice.skip_words = str(option.label).to_upper()
	return choice


## The option that plays this plan with this card, -1 if that does not go. `plan` -1: none.
func way(plan: int, card := "") -> int:
	return int(_ways.get([plan, card], -1))


## Whether a plan may be played at all, and whether a card fits this one.
func open(plan: int, card := "") -> bool:
	return way(plan if wants_plan else -1, card) >= 0
