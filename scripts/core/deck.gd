class_name Deck
extends RefCounted
## Generischer Kartenstapel. Index 0 = oberste Karte.

var cards: Array = []


func _init(p_cards: Array = []) -> void:
	cards = p_cards.duplicate()


func shuffle(rng: RandomNumberGenerator) -> void:
	# Fisher-Yates mit dem Spiel-RNG (reproduzierbar ueber Seed).
	for i in range(cards.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = cards[i]
		cards[i] = cards[j]
		cards[j] = tmp


func draw() -> Variant:
	if cards.is_empty():
		return null
	return cards.pop_front()


func put_bottom(card: Variant) -> void:
	cards.push_back(card)


func size() -> int:
	return cards.size()


func is_empty() -> bool:
	return cards.is_empty()
