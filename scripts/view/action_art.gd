class_name ActionArt
extends RefCounted
## Die Originalkarte ist die einzige Texturquelle für Hand und Storyline.
## AtlasTexture vermeidet zusätzliche Kopien für die schmalen Ausschnitte.

const ICONS := {
	Sym.MOVE: preload("res://assets/textures/actions/move.svg"),
	Sym.ATTACK: preload("res://assets/textures/actions/attack.svg"),
	Sym.HEROIC: preload("res://assets/textures/actions/heroic.svg"),
	Sym.WILD: preload("res://assets/textures/actions/wild.svg"),
	"special": preload("res://assets/textures/actions/special.svg")
}
const COLORS := {
	Sym.MOVE: Color("#a5eb68"), Sym.ATTACK: Color("#ff6860"),
	Sym.HEROIC: Color("#ffcb48"), Sym.WILD: Color("#89d7ff"),
	"special": Color("#bf9bff")
}


static func front(card) -> Texture2D:
	if card.art.begins_with("res://assets/heroes/"):
		var path: String = card.art.trim_prefix("res://assets/heroes/")
		var parts := path.split("/", true, 1)
		if parts.size() == 2:
			return TableStyle.hero_texture(parts[0], parts[1])
	if card.art.begins_with("res://assets/textures/"):
		return TableStyle.hero_art(card.art.trim_prefix("res://assets/textures/"))
	if not card.art.is_empty() and ResourceLoader.exists(card.art):
		return load(card.art)
	return null


static func crop(texture: Texture2D, top: float, height: float) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	var s := texture.get_size()
	atlas.region = Rect2(0, roundf(top*s.y), s.x, roundf(height*s.y))
	atlas.filter_clip = true
	return atlas


static func strip(card) -> Texture2D:
	var texture := front(card)
	return crop(texture, 0.79, 0.21) if texture else null

## Storyline cards need only the printed action bar. Generated previews avoid
## keeping full-resolution fronts alive for every card played this match.
## The original atlas remains the fallback for local/custom art and editor runs.
static func story_strip(card) -> Texture2D:
	var prefix := "res://assets/heroes/"
	if card.art.begins_with(prefix):
		var relative: String = card.art.trim_prefix(prefix).get_basename()
		var path := "res://assets/previews/strips/" + relative + ".webp"
		if ResourceLoader.exists(path):
			var texture := load(path) as Texture2D
			if texture != null:
				return texture
	return strip(card)


static func action_symbol(action: Dictionary) -> String:
	match action.kind:
		"move": return Sym.MOVE
		"attack_thug", "attack_villain": return Sym.ATTACK
		"rescue": return Sym.HEROIC
		"threat", "clear_crisis": return action.symbol
		"special": return "special"
	return ""
