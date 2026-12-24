shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Dark mist around the figure of an enemy, with embers in it. On the table it creeps out from
// under the foot, behind the figure it licks up along the outline of the frame.
uniform sampler2D smoke : filter_linear_mipmap, repeat_enable;
uniform vec3 ember : source_color = vec3(1.0, 0.08, 0.10);
uniform vec3 soot : source_color = vec3(0.13, 0.0, 0.035);
uniform float strength = 1.0;
// 0: on the table, 1: behind the figure, 2: thin wisps in front of its foot.
uniform int part = 0;
// The outline the standing mist clings to: half the width and the top of the frame, and the head.
uniform vec2 frame = vec2(0.74, 1.62);
uniform vec3 head = vec3(0.0, 1.58, 0.47);
uniform float foot = 0.80;
varying vec3 place;

void vertex() {
	place = VERTEX;
}

// Two sizes of smoke that pull each other along, 0 to 1.
float cloud(vec2 at, vec2 drift) {
	vec2 bend = texture(smoke, at * 0.6 + drift * 0.5).rg - 0.5;
	float large = texture(smoke, at + drift + bend * 0.30).r;
	float small = texture(smoke, at * 2.3 + drift * 1.8 + bend * 0.45).g;
	return large * 0.66 + small * 0.34;
}

void fragment() {
	float away;
	float puff;
	float share = 1.0;
	if (part == 1) {
		vec2 gap = max(vec2(abs(place.x) - frame.x, place.y - frame.y) + 0.20, vec2(0.0));
		away = min(length(gap) - 0.20, length(place.xy - head.xy) - head.z);
		puff = cloud(place.xy * vec2(0.62, 0.42) + 0.3, vec2(0.02, 0.17) * TIME);
		// Tongues lick out where the smoke is thick, long ones only low down.
		// Nothing before the picture, from whichever side it is seen; and no wall seen from the side.
		share = smoothstep(-0.10, -0.03, away) * smoothstep(0.10, 0.40, abs(dot(normalize(NORMAL), normalize(VIEW))));
		away = max(away, 0.0) / ((0.07 + 0.33 * puff) * mix(1.15, 0.72, clamp(place.y / 1.8, 0.0, 1.0)));
	} else if (part == 2) {
		puff = cloud(vec2(place.x * 0.50, place.y * 0.62) + 0.7, vec2(0.035, 0.09) * TIME);
		// Thicker towards the sides, so that the picture stays clear.
		float side = smoothstep(0.20, 0.72, abs(place.x));
		float high = mix(0.16, 0.62, side) * (0.45 + 0.9 * puff);
		away = max(place.y / high, smoothstep(0.62, 0.98, abs(place.x)));
		share = 0.60 * smoothstep(0.0, 0.22, place.y) * mix(0.25, 1.0, side)
				* smoothstep(0.10, 0.40, abs(dot(normalize(NORMAL), normalize(VIEW))));
	} else {
		float r = length(place.xz);
		float turn = atan(place.x, place.z) / TAU;
		puff = cloud(vec2(turn * 3.0, r * 0.55), vec2(0.018, -0.07) * TIME);
		away = max(r - foot, 0.0) / (0.10 + 0.38 * puff);
	}
	float near = clamp(1.0 - away, 0.0, 1.0);
	float thick = smoothstep(0.0, 0.55, near * (0.45 + 0.9 * puff));
	// Embers glow in the thin places close to the figure.
	float hot = near * near * smoothstep(0.42, 0.80, puff);
	float vein = near * smoothstep(0.10, 0.0, abs(puff - 0.52));
	ALBEDO = mix(soot, ember * 0.62, clamp(0.16 * near + 0.85 * hot, 0.0, 1.0)) + ember * (0.30 * vein * near + 0.35 * hot * hot);
	ALPHA = clamp(thick * 0.94 * strength, 0.0, 1.0) * share;
}
