extends Control
## Kontur der Skyline im Menü. Der Spieltisch behält sein eigenes Material.

func setup(light := false) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var paper := ColorRect.new()
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://scripts/view/halftone.gdshader")
	shader.set_shader_parameter("gallery",light)
	paper.material = shader
	paper.show_behind_parent = true
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	resized.connect(queue_redraw)


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 89
	for layer in 2:
		var x := 0.0
		var tint := Color("#090e3b2c") if layer == 0 else Color("#140e35a8")
		while x < size.x:
			var width := rng.randf_range(14,48)
			var height := rng.randf_range(28,85) * (1.0 if layer == 0 else 0.74)
			var roof := size.y - height
			draw_rect(Rect2(x,roof,width,height),tint)
			if rng.randf() > 0.67:
				draw_rect(Rect2(x+width*0.15,roof-7,width*0.70,7),tint)
				draw_rect(Rect2(x+width*0.29,roof-14,width*0.42,7),tint)
				draw_rect(Rect2(x+width*0.48,roof-32,2,18),tint)
			for i in range(4,int(width)-4,6):
				for j in range(5,int(height)-5,8):
					if rng.randf() > 0.72:
						draw_rect(Rect2(x+i,roof+j,2,3),Color(1,0.83,0.74,0.24))
			x += width
