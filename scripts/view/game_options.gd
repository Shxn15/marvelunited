extends RefCounted
## Entry point for the settings from the main menu, the selection and the match.
## The screen itself lives in scripts/view/settings/.

const Screen := preload("res://scripts/view/settings/settings_screen.gd")


## Opens the settings over `parent`. In a match pass the HUD so table and camera
## changes apply to the board at once.
static func show_settings(parent: Node, hud: Node = null, tab := 0) -> Control:
	return Screen.open(parent, hud, tab)
