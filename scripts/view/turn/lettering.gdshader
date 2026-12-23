shader_type canvas_item;
render_mode unshaded;

// A single slanted glint in screen space, continuous over every glyph
// even when the name is condensed to fit or right-aligned.
uniform vec4 sweep;
uniform vec3 reflection : source_color;

void fragment() {
	vec2 at = FRAGCOORD.xy*SCREEN_PIXEL_SIZE;
	float d = dot(at-sweep.xy,sweep.zw);
	float main_band = 1.0-smoothstep(0.0,56.0,abs(d));
	float hairline = 1.0-smoothstep(0.0,8.0,abs(d+43.0));
	COLOR.rgb += reflection*(0.34*main_band + 0.19*hairline);
}
