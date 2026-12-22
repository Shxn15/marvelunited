shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec2 half_size;
uniform float falloff;
uniform float corner;
uniform float width;
uniform vec4 tint : source_color;
// A round edge of the width half_size.x instead of the cut corners.
uniform bool disc = false;

void fragment() {
	vec2 p = abs((UV-0.5) * 2.0) * (half_size + falloff);
	float edge = max(max(p.x-half_size.x, p.y-half_size.y),
		(p.x+p.y-half_size.x-half_size.y+corner)*0.707107);
	if (disc) edge = length(p) - half_size.x;
	float aa = max(fwidth(edge)*0.55,0.001);
	float rim = 1.0 - smoothstep(width-aa, width+aa, abs(edge));
	float glow = 1.0 - smoothstep(0.0, falloff, abs(edge));
	float pulse = 0.69 + 0.16 * sin(TIME * 4.1);
	ALBEDO = mix(tint.rgb, vec3(1.0), rim * 0.43);
	ALPHA = max(rim, glow * glow * pulse);
}
