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
## "token": 1 action token turns it face up again; empty: once used it leaves the game.
var recharge := ""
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
	card.art = str(d.get("art", ""))
	card.back = str(d.get("back", ""))
	return card
