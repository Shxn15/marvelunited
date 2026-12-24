// The light of the stand on the picture and the figure in it. `up` is the height above the
// slot they stand in, in table units.
uniform vec3 lamp : source_color = vec3(0.4, 0.8, 1.0);
// 0: dark, 1: on, more: the hero whose turn it is.
uniform float power = 1.0;
// A knocked-out figure darkens (0 to 1), a lit one brightens in `ray`.
uniform float dark = 0.0;
uniform vec3 ray : source_color = vec3(1.0);
uniform float ray_strength = 0.0;

vec3 from_below(vec3 color, float up, float reach) {
	float near = exp(-max(up, 0.0) / reach);
	// Fine lines of a projection, only where the light is strong and they are wide enough.
	float line = 0.5 + 0.5 * sin(up * 190.0);
	float seen = 1.0 - smoothstep(0.004, 0.014, fwidth(up));
	vec3 ray_in = lamp * near * near * power * (0.42 + 0.20 * line * seen);
	// White clothes take the colour of the light instead of burning out.
	vec3 lit = color * mix(vec3(1.0), 0.45 + 0.75 * lamp, near * 0.85) + ray_in * (1.0 - 0.6 * color);
	return mix(color * (1.0 - 0.45 * near), lit, clamp(power, 0.0, 1.0));
}

vec3 state_of(vec3 color, float share) {
	return color * (1.0 - dark) + ray * ray_strength * share;
}
