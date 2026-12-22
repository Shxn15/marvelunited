@tool
extends Resource
## Shared presentation settings for the game and the F6 previews.
@export_group("Hauptmenü")
@export_range(0, 25, 1) var hover_versatz: float = 14.0
@export_range(0.05, 0.6, 0.01, "suffix:s") var hover_dauer: float = 0.14
@export_range(0.1, 1.0, 0.01, "suffix:s") var einflug_dauer: float = 0.42
@export_range(0, 100, 1) var einflug_weg: float = 40.0
@export_group("Figurenauswahl")
@export_range(-25, 15, 1, "degrees") var portraet_neigung: float = -12.0
@export_range(0, 12, 0.5) var schweben: float = 4.5
@export_range(0.5, 10, 0.1) var einblendtempo: float = 4.4
@export_group("Kamera und Licht")
@export_range(18, 38, 1, "degrees") var sichtfeld: float = 25.0
@export var umgebungsfarbe := Color("#dce8ff")
@export_range(0, 2, 0.01) var umgebungslicht: float = 0.54
@export var hauptfarbe := Color("#fff3e4")
@export_range(0, 3, 0.01) var hauptlicht: float = 1.03
@export var gegenfarbe := Color("#a5eaff")
@export_range(0, 3, 0.01) var gegenlicht: float = 1.25
@export_group("Karten und Effekte")
## Multiplies normal and fast flight time, including the symbol hand-off.
@export_range(0.4, 2.0, 0.05) var flugzeit_faktor: float = 1.0
@export_range(0, 150, 1) var flugbogen: float = 46.0
@export_range(0.4, 2.0, 0.05) var effekt_radius: float = 1.0
@export_range(0.4, 2.0, 0.05) var effekt_dauer: float = 1.0
@export_group("Heldenwechsel")
## From the banner's first move outwards until the new hand lies still.
@export_range(0.2, 1.5, 0.02, "suffix:s") var swoosh_dauer: float = 0.5
## How far the cards smear sideways at full speed.
@export_range(0, 240, 2, "suffix:px") var swoosh_unschaerfe: float = 90.0
## How much smaller the hands are while they fly.
@export_range(0, 0.4, 0.01) var swoosh_zoom: float = 0.12
## Strength of the flash in the new hero's colour, on the cards only.
@export_range(0, 1, 0.02) var swoosh_farbe: float = 0.85
