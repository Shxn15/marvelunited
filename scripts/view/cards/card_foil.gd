class_name CardFoil
extends RefCounted
## The kinds of shimmer on a raised card. A new kind is one small shader that defines
## foil() and includes card_paper.gdshaderinc, plus one entry here; nothing else changes.
## chosen() is the only place that decides which one is used: today the central profile,
## later whatever a player has unlocked.

const SILK := "seidenglanz"
const HOLO := "hologramm"
const KINDS := {
	SILK: {"label": "Seidenglanz", "shader": preload("res://scripts/view/cards/foil_silk.gdshader")},
	HOLO: {"label": "Hologramm", "shader": preload("res://scripts/view/cards/foil_holo.gdshader")},
}

static var studio_profile := preload("res://design/studio.tres")


static func chosen() -> String:
	var kind: String = studio_profile.karten_schimmer_art
	return kind if KINDS.has(kind) else SILK


static func shader(kind := chosen()) -> Shader:
	return KINDS.get(kind, KINDS[SILK]).shader
