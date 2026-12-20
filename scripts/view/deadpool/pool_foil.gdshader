shader_type canvas_item;
render_mode unshaded;

// A one-shot ink highlight. The material lives on this instance only.
// Progress comes from the hit/reveal tween, so nothing loops when idle.
uniform float phase : hint_range(0.0, 1.0) = 1.0;
uniform bool mask = false;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 uv = UV;
	if (mask && uv.x > .58 && uv.x < .80 && uv.y > .38 && uv.y < .57) {
		float blink = smoothstep(.02, .13, phase) * (1.0 - smoothstep(.20, .34, phase));
		float axis = .50 - (uv.x - .66) * .28;
		uv.y = clamp(axis + (uv.y-axis) / (1.0-.85*blink), .377, .576);
	}
	vec4 art = texture(TEXTURE, uv);
	float dist = UV.x + UV.y*.38 + .25 - phase*1.95;
	float gloss = .26*(1.0-smoothstep(.02,.13,abs(dist))) + .36*(1.0-smoothstep(.0,.012,abs(dist-.16)));
	float dots = 1.0 - smoothstep(.22,.38,length(fract(UV*vec2(34.,42.))-.5));
	art.rgb += vec3(1.,.84,.63) * gloss * (.70+.30*dots);
	COLOR = art * tint;
}
