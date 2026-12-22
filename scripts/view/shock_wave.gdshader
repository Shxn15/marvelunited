shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The wave of a BAM! on the table: a bright, thin front in the villain's colour with a
// soft trail behind it. Lies flat above cards and tokens, below the figures.
uniform vec4 tint : source_color;
uniform float reach;
uniform float front;
uniform float width = 0.5;
uniform float strength = 1.0;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0 * reach;
	float r = length(p);
	float behind = front - r;
	// Four broken arcs instead of a perfect circle, like the ink of the other impacts.
	float a = atan(p.y, p.x);
	float broken = 0.82 + 0.18 * sin(a * 5.0 + front * 1.3) * sin(a * 3.0 - front * 0.9);
	float edge = smoothstep(-0.09, 0.02, behind) * (1.0 - smoothstep(width * 0.45, width * broken, behind));
	float trail = smoothstep(0.0, 0.1, behind) * (1.0 - smoothstep(0.0, width * 4.2, behind)) * 0.42;
	float core = smoothstep(-0.02, 0.05, behind) * (1.0 - smoothstep(width * 0.12, width * 0.42, behind));
	float fade = 1.0 - smoothstep(reach * 0.72, reach, r);
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.98, 0.86), core * 0.8);
	ALPHA = clamp(max(edge, trail), 0.0, 1.0) * fade * strength;
}
