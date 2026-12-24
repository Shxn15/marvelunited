shader_type canvas_item;
// The villain's round picture from the turn banner, whole or as one of its pieces: UV is the place
// in the ring. Dust and bright edges come with UV.x above 1.5 and are plain colour.
uniform sampler2D pic : source_color, filter_linear_mipmap;
// Middle of the face, and half of what the ring shows, as parts of the picture.
uniform vec2 crop_at = vec2(0.5, 0.36);
uniform vec2 crop = vec2(0.49, 0.345);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	if (UV.x > 1.5) {
		COLOR = tint;
	} else {
		vec2 p = (UV - 0.5) * 2.0;
		float r = length(p);
		float aa = max(fwidth(r) * 0.7, 0.003);
		vec3 c = textureLod(pic, crop_at + p * crop, 0.0).rgb;
		vec3 rim = mix(vec3(0.05, 0.01, 0.03), vec3(1.0, 0.94, 0.82), 1.0 - smoothstep(0.016 - aa, 0.016 + aa, abs(r - 0.915)));
		rim = mix(rim, vec3(1.0, 0.20, 0.11), 1.0 - smoothstep(0.013 - aa, 0.013 + aa, abs(r - 0.958)));
		c = mix(c, rim, smoothstep(0.868 - aa, 0.868 + aa, r));
		COLOR = vec4(c * tint.rgb, tint.a * (1.0 - smoothstep(1.0 - 2.0 * aa, 1.0, r)));
	}
}
