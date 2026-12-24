shader_type canvas_item;
// A slanted comic plate, painted with the strokes of the turn banner: red for the villain's
// victory, blue for the heroes'.
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform bool villain = false;
uniform vec2 dim;
uniform float slant = 0.2;
uniform float lit = 0.0;
uniform float seed = 0.0;
// The strokes creep along and a light runs over the plate from time to time.
uniform float age = 0.0;

void fragment() {
	vec2 p = UV * dim;
	float x = p.x - (dim.y - p.y) * slant;
	float w = dim.x - dim.y * slant;
	float rough = (sin(p.y * 0.9 + seed * 40.0) + sin(p.y * 2.3 + seed * 9.0) * 0.6) * 1.6;
	float inside = smoothstep(-1.0, 1.0, x) * smoothstep(-1.0, 1.0, w - x + rough);
	float u = clamp(x / w, 0.0, 1.0);
	float row = 0.30 + 0.40 * fract(UV.y * 0.98 + 0.01);
	vec3 stroke = texture(paint, vec2(0.10 + 0.42 * (1.0 - u) + seed * 0.07 + 0.05 * sin(age * 0.35 + seed * 9.0), 0.5 * row + (villain ? 0.5 : 0.0))).rgb;
	float l = dot(stroke, vec3(0.35, 0.45, 0.2));
	vec3 deep = villain ? mix(vec3(0.075, 0.012, 0.030), vec3(0.20, 0.022, 0.055), 1.0 - u)
		: mix(vec3(0.010, 0.030, 0.085), vec3(0.012, 0.085, 0.19), 1.0 - u);
	vec3 glow = villain ? vec3(0.55, 0.05, 0.06) : vec3(0.02, 0.42, 0.72);
	vec3 c = deep * (0.55 + 1.1 * l) + glow * lit * l * (1.0 - 0.55 * UV.y);
	float beam = (u + UV.y * 0.12 - fract(age * 0.17 - seed * 0.35) * 5.0 + 0.4) / 0.10;
	c += glow * exp(-beam * beam) * (0.10 + 0.55 * l);
	vec2 g = p / 7.0;
	g.x += floor(g.y) * 0.5;
	float dots = 1.0 - smoothstep(0.0, 0.08, length(fract(g) - 0.5) - 0.42 * smoothstep(0.25, 1.0, u) * smoothstep(1.0, 0.0, UV.y * 0.6));
	c = mix(c, c * (villain ? 0.45 : 0.38), dots * (villain ? 0.8 : 0.9));
	c = mix(c, villain ? vec3(1.0, 0.36, 0.20) : vec3(1.0, 0.80, 0.28), smoothstep(5.0, 3.5, x));
	float under = smoothstep(dim.y - 2.6, dim.y - 1.4, p.y) * smoothstep(1.0, 0.1, u);
	c = mix(c, villain ? vec3(0.95, 0.20, 0.16) : vec3(0.10, 0.80, 1.0), under);
	COLOR = vec4(c, inside * 0.96);
}
