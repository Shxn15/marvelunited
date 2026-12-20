class_name VillainCompanion
extends RefCounted
## A second villain figure on the board beside the villain's own pawn (e.g. Scarlet
## Witch next to Quicksilver): own location and health. The villain's rule file lists
## them (VillainBehaviour.companions) and owns their damage (damage_companion).

var id := ""
var name := ""
var color := Color.WHITE
## Actor id for the pawn's portrait stand (TableStyle.portrait: assets/textures/<art>/back.*).
var art := ""
var location := 0
var health := 0
var max_health := 0
## Skips its next move (e.g. Iceman's Freeze!); the rule file that moves it clears this.
var held := false


static func make(p_id: String, p_name: String, p_color: Color, p_art: String, p_location: int, p_health: int) -> VillainCompanion:
	var c := VillainCompanion.new()
	c.id = p_id
	c.name = p_name
	c.color = p_color
	c.art = p_art
	c.location = p_location
	c.health = p_health
	c.max_health = p_health
	return c
