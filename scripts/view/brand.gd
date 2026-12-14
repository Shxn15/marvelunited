extends Control
## Skalierbare zweizeilige Wortmarke für Auswahl und Spielleiste.

var _brand_art: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brand_art = preload("res://assets/gui/brand_logo.png")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()


func _draw() -> void:
	if _brand_art != null:
		var dimensions := _brand_art.get_size()
		var ratio := minf(size.x/dimensions.x,size.y/dimensions.y)
		var fitted := dimensions * ratio
		draw_texture_rect(_brand_art,Rect2((size-fitted)*0.5,fitted),false)
		return
	var k := minf(size.x / 160.0, size.y / 104.0)
	var pos := (size - Vector2(160,104)*k) * 0.5
	draw_set_transform(pos, 0, Vector2.ONE*k)
	draw_rect(Rect2(36,4,91,41),TableStyle.INK)
	draw_rect(Rect2(35,2,90,40),Color("#ee2939"))
	var tag := TableStyle.name_font
	var w := tag.get_string_size("MARVEL",HORIZONTAL_ALIGNMENT_LEFT,-1,42).x
	draw_set_transform(pos+Vector2(38,0)*k,0,Vector2(84.0/w,1)*k)
	draw_string(tag,Vector2(0,37),"MARVEL",HORIZONTAL_ALIGNMENT_LEFT,-1,42)
	var f := TableStyle.display_font
	var width := f.get_string_size("UNITED",HORIZONTAL_ALIGNMENT_LEFT,-1,55).x
	draw_set_transform(pos+Vector2(0,4)*k,-0.047,Vector2(150.0/width,1.10)*k)
	draw_string_outline(f,Vector2(2,89),"UNITED",HORIZONTAL_ALIGNMENT_LEFT,-1,55,7,TableStyle.INK)
	draw_string_outline(f,Vector2(0,85),"UNITED",HORIZONTAL_ALIGNMENT_LEFT,-1,55,4,TableStyle.NAVY)
	draw_string(f,Vector2(0,85),"UNITED",HORIZONTAL_ALIGNMENT_LEFT,-1,55,Color("#86cde9"))
	draw_string(f,Vector2(0,83),"UNITED",HORIZONTAL_ALIGNMENT_LEFT,-1,55,Color("#eafaff"))
