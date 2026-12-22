class_name BoardMesh
extends RefCounted
## Brettteile in X/Z. Druck und Kante haben getrennte UVs und Materialien.


static var studio_profile := preload("res://design/studio.tres")

## The wide shadows on the holo table; HoloTable shows and hides them.
const SHADES := "table_shades"


static func ink(color: Color, texture: Texture2D = null) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.albedo_texture = texture
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


## The edge of a card, tile or token.
static func cardboard(color: Color) -> StandardMaterial3D:
	var edge := StandardMaterial3D.new()
	edge.albedo_color = color.darkened(0.23)
	edge.metallic = 0.32
	return edge


static func plate_border(size: Vector3, cut: float) -> PackedVector3Array:
	var w := size.x * 0.5
	var d := size.z * 0.5
	var h := size.y * 0.5
	return PackedVector3Array([
		Vector3(-w + cut,h,-d), Vector3(w - cut,h,-d),
		Vector3(w,h,-d + cut), Vector3(w,h,d - cut),
		Vector3(w - cut,h,d), Vector3(-w + cut,h,d),
		Vector3(-w,h,d - cut), Vector3(-w,h,-d + cut)
	])


## Abgeschrägte Ecken statt Quader. Die Druckfläche wird ohne Bildkopien
## direkt aus dem gewünschten Ausschnitt der Kartentextur abgetastet.
static func plate(parent: Node3D, size: Vector3, pos: Vector3, cut: float, color: Color,
		texture: Texture2D = null, uv_rect := Rect2(0, 0, 1, 1)) -> MeshInstance3D:
	var border := plate_border(size,cut)
	var h := size.y * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		for v: Vector3 in [Vector3(0,h,0), border[i], border[(i+1)%8]]:
			surface.set_normal(Vector3.UP)
			surface.set_uv(uv_rect.position + Vector2(v.x / size.x + 0.5, v.z / size.z + 0.5) * uv_rect.size)
			surface.add_vertex(v)
	var mesh := surface.commit()
	if size.y >= 0.008:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var dy := Vector3.DOWN * size.y
		for i in 8:
			var a := border[i]
			var b := border[(i+1)%8]
			var normal := (b - a).cross(Vector3.UP).normalized()
			for v: Vector3 in [b, a, a + dy, a + dy, b + dy, b]:
				surface.set_normal(normal)
				surface.add_vertex(v)
		surface.commit(mesh)
		mesh.surface_set_material(1, cardboard(color))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.set_surface_override_material(0, ink(color, texture))
	node.position = pos
	parent.add_child(node)
	return node


static func disc(parent: Node3D, radius: float, height: float, y: float, color: Color) -> MeshInstance3D:
	var disc_mesh := CylinderMesh.new()
	disc_mesh.radial_segments = 96
	disc_mesh.top_radius = radius
	disc_mesh.bottom_radius = radius + height * 0.12
	disc_mesh.height = height
	var node := MeshInstance3D.new()
	node.mesh = disc_mesh
	node.material_override = ink(color)
	node.position.y = y
	parent.add_child(node)
	return node


static func label(parent: Node3D, title: String, pos: Vector3, height: float, width: float, tint: Color) -> Label3D:
	var l := Label3D.new()
	l.font = TableStyle.display_font
	l.text = title
	l.font_size = 82
	var longest := 1.0
	for line in title.split("\n"):
		longest = maxf(longest,TableStyle.display_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,82).x)
	l.pixel_size = minf(height / 82, width / longest)
	l.rotation_degrees.x = -90
	l.scale.y = 1.15
	l.position = pos
	l.modulate = tint
	l.outline_size = 0
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(l)
	return l


static func decal(parent: Node3D, size: Vector2, pos: Vector3, texture: Texture2D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	m.mesh = plane
	var mat := ink(Color.WHITE, texture)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material_override = mat
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


## Kurze Kontaktschatten bleiben auch auf den unbeleuchteten Druckflächen sichtbar.
static func contact(parent: Node3D, size: Vector2, pos: Vector3, corner: float, falloff: float, opacity: float) -> MeshInstance3D:
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size + Vector2.ONE * falloff * 2
	shadow.mesh = plane
	shadow.position = pos
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view/contact.gdshader")
	material.set_shader_parameter("half_size",size * 0.5)
	material.set_shader_parameter("corner",corner)
	material.set_shader_parameter("falloff",falloff)
	material.set_shader_parameter("strength",opacity)
	shadow.material_override = material
	parent.add_child(shadow)
	return shadow


## The wide, soft shadow of a large piece on the holo table, thrown towards the viewer.
## It lies below the contact shadow, and the table set-up moves it like that one.
static func shade(parent: Node3D, size: Vector2, at := Vector2.ZERO) -> void:
	var mesh := contact(parent, size - Vector2.ONE * 0.5, Vector3(at.x + 0.16,-0.2525,at.y + 0.62),
		0.4, 1.7, studio_profile.tisch_schatten)
	mesh.material_override.render_priority = -1
	mesh.visible = false
	mesh.add_to_group(SHADES)


## Weltgebundener Leuchtrand. Funktioniert auch ohne Postprocessing auf OpenGL.
static func glow(parent: Node3D, size: Vector2, pos: Vector3, cut: float, thickness: float, radius: float) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = size + Vector2.ONE * radius * 2
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.position = pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view/glow.gdshader")
	material.set_shader_parameter("half_size",size*0.5)
	material.set_shader_parameter("corner",cut)
	material.set_shader_parameter("width",thickness)
	material.set_shader_parameter("falloff",radius)
	mesh.material_override = material
	mesh.visible = false
	parent.add_child(mesh)
	return mesh


static func hex_face(parent: Node3D, ratio: float, width: float, y: float, tint: Color, art: Texture2D = null) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,5):
		for n: int in [0,i,i+1]:
			var p := Vector2.RIGHT.rotated(n * TAU / 6) * 0.496
			surface.set_normal(Vector3.UP)
			surface.set_uv(Vector2(p.x,p.y / ratio) + Vector2.ONE * 0.5)
			surface.add_vertex(Vector3(p.x * width, 0, p.y * width))
	var piece := MeshInstance3D.new()
	piece.mesh = surface.commit()
	piece.position = Vector3(0,y,0)
	piece.set_surface_override_material(0, ink(tint,art))
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece
