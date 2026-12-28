extends RefCounted
## Super Villain on the phones (web/tv/scheme.js): the secret cards of the villain for whoever leads
## him, the Super Hero cards for each hero, and the choice of three cards before the match.

const Media := preload("res://scripts/tv/media.gd")


static func _shown(media: Media, cards: Array) -> Array:
	return cards.map(func(card: Dictionary) -> Dictionary:
		var one := {"pic": media.art(str(card.art)), "name": card.name, "text": card.text}
		if card.has("id"):
			one.id = card.id
		return one)


static func _page(media: Media, choice: VillainChoice) -> Dictionary:
	return {"n": 0, "title": choice.title, "words": choice.words, "plans": _shown(media, choice.plans), "cards": _shown(media, choice.cards), "left": choice.left}


## What the villain has, to look at whenever he likes.
static func plot(g: GameController, media: Media) -> Dictionary:
	var page := _page(media, VillainChoice.look(g))
	page.words = "NUR DU SIEHST SIE"
	page.free = true
	return page


## The question of the villain. `offer`: func(name, option).
static func asked(g: GameController, media: Media, number: int, offer: Callable) -> Dictionary:
	var choice := VillainChoice.read(g)
	var page := _page(media, choice)
	page.merge({"n": number, "go": choice.go, "wants": choice.wants_plan, "ways": {}, "skip": ""}, true)
	for plan: int in range(choice.plans.size()) if choice.wants_plan else [-1]:
		for card: String in [""] + choice.cards.map(func(one: Dictionary) -> String: return one.id):
			var option := choice.way(plan, card)
			if option >= 0:
				var k := "q%d/%d" % [number, option]
				page.ways["%d|%s" % [plan, card]] = k
				offer.call(k, option)
	if choice.skip >= 0:
		page.skip = "q%d/%d" % [number, choice.skip]
		page.skip_word = choice.skip_words
		offer.call(page.skip, choice.skip)
	return page


## The Super Hero cards of these heroes.
static func aid(g: GameController, own: Array, media: Media) -> Dictionary:
	var cards := []
	for index: int in own:
		for id: String in g.super_villain.hero_cards.get(index, []):
			var card := SuperVillain.card(id)
			cards.append({"id":id, "art":card.art, "name":"%s · %s" % [g.heroes[index].name, card.name] if own.size() > 1 else card.name, "text":"%s %s" % [card.trigger, card.text]})
	return {"n": "aid", "title": "HELDENKARTE" if cards.size() == 1 else "HELDENKARTEN", "words": "DER SCHURKE KENNT SIE NICHT", "plans": [], "cards": _shown(media, cards), "free": true}


## Three of these four go into the match.
static func dealt(deal: VillainDeal, media: Media, next: String) -> Dictionary:
	var cards := deal.dealt.map(func(id: String) -> Dictionary:
		var card := SuperVillain.card(id)
		return {"id":id, "art":card.art, "name":card.name, "text":"%s %s" % [card.trigger, card.text]})
	var page := {"n": "deal", "head": true, "title": "DEINE SCHURKENKARTEN", "words": "GEWÄHLT · DIE HELDEN BEREITEN SICH VOR" if deal.ready() and next.is_empty() else "BEHALTE %d VON %d" % [SuperVillain.KEPT, SuperVillain.DEALT],
		"plans": [], "cards": _shown(media, cards), "kept": deal.kept, "most": SuperVillain.KEPT, "next": next}
	for card: Dictionary in page.cards:
		card.k = "keep/" + str(card.id)
	return page
