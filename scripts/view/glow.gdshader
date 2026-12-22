shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://scripts/view/outline.gdshaderinc"
uniform vec2 half_size;
uniform float falloff;
uniform float corner;
uniform float width;
uniform vec4 tint : source_color;
// A round edge of the width half_size.x instead of the cut corners.
uniform bool disc = false;
// Overlapping shapes: the one this far to the left lies on top of this one (0: none).
uniform float covered_by = 0.0;
uniform float strength = 1.0;
uniform float whiteness = 0.43;
// A picture on the shape, this opaque: what would go there.
uniform float preview = 0.0;
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, hint_default_transparent;
uniform vec2 art_size = vec2(1.0);

void fragment() {
	vec2 at = (UV-0.5) * 2.0 * (half_size + falloff);
	vec2 p = abs(at);
	float edge = max(max(p.x-half_size.x, p.y-half_size.y),
		(p.x+p.y-half_size.x-half_size.y+corner)*0.707107);
	if (disc) edge = length(p) - half_size.x;
	if (corners > 0) edge = outline_edge(at);
	float aa = max(fwidth(edge)*0.55,0.001);
	float rim = 1.0 - smoothstep(width-aa, width+aa, abs(edge));
	float glow = 1.0 - smoothstep(0.0, falloff, abs(edge));
	float pulse = 0.69 + 0.16 * sin(TIME * 4.1);
	ALBEDO = mix(tint.rgb, vec3(1.0), rim * whiteness);
	ALPHA = min(1.0, max(rim, glow * glow * pulse) * strength);
	if (preview > 0.0 && edge < 0.0) {
		vec4 ink = texture(art, at / art_size + 0.5);
		float shown = ink.a * preview;
		float all = shown + ALPHA * (1.0 - shown);
		ALBEDO = mix(ALBEDO, ink.rgb, shown / max(all, 0.001));
		ALPHA = all;
	}
	if (covered_by > 0.0) ALPHA *= smoothstep(0.0, aa * 2.0, outline_edge(at + vec2(covered_by, 0.0)));
}
