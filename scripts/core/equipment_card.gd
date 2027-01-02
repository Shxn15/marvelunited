class_name EquipmentCard
extends RefCounted
## A piece of equipment in front of its hero (data: "equipment" of the hero). It is no hero card:
## nothing that looks for hero cards finds it. Face down it cannot be used.

var id := ""
var name := ""
## What it does, as Equipment.USES knows it.
var use := ""
var text := ""
var back_text := ""
## What turns it face up again: "token" (the price below, at the start of a turn), "ko" (its hero was
## knocked out), "two_thugs" or "plain_card" (at the end of a turn with 2 defeated thugs or a card
## without a special effect); empty: once used it leaves the game.
var recharge := ""
## The price of "token": how many action tokens, of which kinds (empty: any), and how many hand cards.
var pay_tokens := 1
var pay_kinds: Array = []
var pay_cards := 0
var art := ""
var back := ""
var faceup := true


static func from_dict(d: Dictionary) -> EquipmentCard:
	var card := EquipmentCard.new()
	card.id = str(d.id)
	card.name = str(d.name)
	card.use = str(d.use)
	card.text = str(d.text)
	card.back_text = str(d.get("back_text", ""))
	card.recharge = str(d.get("recharge", ""))
	var pay: Dictionary = d.get("pay", {})
	card.pay_tokens = int(pay.get("tokens", 1))
	card.pay_kinds = pay.get("kinds", [])
	card.pay_cards = int(pay.get("cards", 0))
	card.art = str(d.get("art", ""))
	card.back = str(d.get("back", ""))
	return card
